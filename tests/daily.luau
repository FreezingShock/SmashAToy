-- lune run tests/daily
-- The seven daily chests: one a day in order, no streak to lose, what each pays, the seventh's toy, the save, and
-- the window coming up on joining, opening a chest and getting out of the way.
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local check = Arcade.check
local function shared(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name))
end
local Daily, Economy, Rewards, Rules, Store, Traits = shared("Daily"), shared("Economy"), shared("Rewards"), shared("Rules"), shared("Store"), shared("Traits")

-- the row ---------------------------------------------------------------------------------------------
local models = Mock.require(Arcade.shared:FindFirstChild("Models"):FindFirstChild("RewardModels"))
check(#Daily.Days == 7, "seven days")
local income = 0
for i, day in Daily.Days do
	check(day.contents.income > income, `day {i} pays more than the one before`)
	income = day.contents.income
	check(models.get(day.model).hinge ~= nil, `day {i} has a chest that opens`)
	for _, boost in day.contents.boosts or {} do
		check(Store.Boosts[boost.id], `day {i} holds a boost that exists`)
	end
end

local data = Rules.newData()
check(Daily.ready(data, 100) and Daily.opened(data, 100) == 0, "a new player has the first one waiting")
local coins, earned = data.coins, data.earned
local at, rows = Daily.claim(data, 100)
check(at == 1 and data.coins == coins + rows[1].amount and data.earned == earned, "it pays, and is no earnings")
check(Daily.claim(data, 100) == nil and Daily.claim(data, 99) == nil, "once a day, also when the clock goes back")
check(Daily.claim(data, 101) == 2, "the next day the next one")
check(Daily.claim(data, 130) == 3, "a missed month loses nothing")
for day = 131, 133 do
	Daily.claim(data, day)
end
local tickets = data.tickets
check(Daily.claim(data, 134) == 7 and data.tickets == tickets + 8 and data.boosts.double == 1800, "the seventh has everything")
check(Daily.opened(data, 134) == 7 and Daily.opened(data, 135) == 0, "the full row shows until the day after")

-- the toys: a sure rarity, known before the chest is opened, the same all through a row and others in the next
local pools = {}
for tier = 1, 7 do
	pools[tier] = {}
	for i = 1, 9 do
		pools[tier][i] = `{tier}_{i}`
	end
end
local function ids(who: any, today: number, user: number): string
	local out = {}
	for i, toy in Daily.toys(who, today, user, pools) do
		out[i] = if toy then `{toy.id}{if toy.trait then "+" else ""}` else "-"
	end
	return table.concat(out, " ")
end
local row = ids(data, 134, 5)
check(string.match(row, "^%- %- 4_%d %- %- 5_%d 7_%d%+$") ~= nil, "Epic on day 3, Legendary on day 6, Divine with a trait on day 7")
local coming = ids(data, 135, 5)
check(coming ~= row, "the next row has others")
check(Daily.claim(data, 135) == 1, "then it starts again")
check(ids(data, 135, 5) == coming and ids(data, 136, 5) == coming, "and they stay what was shown")
local different = {}
for user = 1, 60 do
	different[string.match(ids(data, 136, user), "7_%d")] = true
end
local kinds = 0
for _ in different do
	kinds += 1
end
check(kinds == 9, "every toy of the rarity can come")

local bad = Rules.load({ version = Rules.VERSION, dailyDay = "x", dailyStep = 99, dailyRow = -2, dailyToys = { 3, { id = 5 }, { id = "a", trait = 6 }, { id = "b", trait = "golden" } } }, Economy)
check(bad.dailyDay == 0 and bad.dailyStep == 7 and bad.dailyRow == 0 and #bad.dailyToys == 2 and bad.dailyToys[1].trait == nil and bad.dailyToys[2].trait == "golden", "a broken save is mended")

-- in the game -----------------------------------------------------------------------------------------
local game = Arcade.start()
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
local Arrivals = Mock.require(Arcade.client:FindFirstChild("Arrivals"))
local DailyWindow = Mock.require(Arcade.client:FindFirstChild("DailyWindow"))
local me = Sessions.all[game.player]
local function named(name: string): any
	for _, d in game.gui:GetDescendants() do
		if d.Name == name and d.Interactable ~= false then
			return d
		end
	end
	return nil
end
game.enter()
Mock.step(3)
check(not named("Daily"), "somebody who never sold a toy is left alone")
check(game.last.state.rewards.daily.ready and game.last.state.rewards.ready == 1, "but the badge on REWARDS counts it")

-- two things that open on joining come one after the other
local order = {}
Arrivals.put("daily", 2, function()
	table.insert(order, "daily")
	Hud.open("daily")
end)
Arrivals.put("welcome", 1, function()
	table.insert(order, "welcome")
	Hud.open("settings")
end)
Arrivals.after(function()
	table.insert(order, "after")
end)
Mock.step(2)
check(table.concat(order, " ") == "welcome", "the lower number first, and alone")
Hud.closePanel()
Mock.step(1)
check(table.concat(order, " ") == "welcome daily" and named("Daily"), "the next one follows when it is shut")
for day = 1, 7 do
	check(named("Day_" .. day), `day {day} is on the page`)
end

-- skipping it
game.click("Later")
Mock.step(1)
check(not Hud.isPanelOpen() and order[3] == "after" and me.data.dailyStep == 0, "LATER shuts it, and nothing is lost")

-- from REWARDS
Hud.open("rewards")
Mock.step(0.5)
game.click("Page_daily")
Mock.step(1)
check(named("OpenDaily"), "7 DAYS in REWARDS opens it")
coins = me.data.coins
game.click("OpenDaily")
Mock.step(0.8)
check(me.data.dailyStep == 1 and me.data.coins == coins + Rewards.rows(Daily.Days[1].contents, me.data.tier)[1].amount, "one press opens and pays")
game.toServer:FireServer("openDaily")
Mock.step(0.2)
check(me.data.dailyStep == 1, "asking again pays nothing")
check(named("TakeReward"), "what was inside is shown")
for _ = 1, 40 do
	if DailyWindow.opening() then
		Mock.step(0.1)
	end
end
Mock.step(0.3)
check(Hud.isPanelOpen() and named("BackToGame"), "it goes by itself, back to the page with the day ticked off")
Mock.step(2)
check(not Hud.isPanelOpen(), "which shuts by itself")

-- the seventh, with its own show, and a press that cuts the build-up short
me.data.dailyDay, me.data.dailyStep = me.data.dailyDay - 1, 6
me.dirty = true
Mock.step(1)
local before = #me.data.stash + (if me.data.pad then 1 else 0)
Hud.open("daily")
Mock.step(1)
local promised = me.data and game.last.state.rewards.daily.toys[7]
game.click("OpenDaily")
Mock.step(0.85)
check(named("SevenGems") and DailyWindow.opening(), "the seven gems gather")
game.click("Dark")
Mock.step(0.2)
check(named("Fan") and not named("SevenGems"), "a press opens it at once")
Mock.step(0.35)
check(named("Star") and not named("Prize_double"), "the toy comes out first")
Mock.step(1.2)
check(named("Prize_double") and not named("Prize_toy"), "then the rest")
check(#me.data.dailyToys == 0 and #me.data.stash + (if me.data.pad then 1 else 0) == before + 1, "the toy is in the line")
local newest = me.data.stash[#me.data.stash] or me.data.pad
check(newest.id == promised.id and newest.trait == promised.trait and Traits.get(newest.trait) ~= nil, "the very one the page showed, with its trait")
Mock.step(4)

-- no place for the toy: it is owed, and comes when there is one
me.data.dailyDay, me.data.dailyStep = me.data.dailyDay - 1, 6
local line = me.data.stash
local spare = table.clone(newest)
while #line < Rules.StashMax do
	table.insert(line, table.clone(spare))
end
me.dirty = true
Mock.step(0.3)
game.toServer:FireServer("openDaily")
Mock.step(0.3)
check(me.data.dailyStep == 7 and #me.data.dailyToys == 1, "a full line: the toy is owed")
table.remove(line)
table.remove(line)
Mock.step(1)
check(#me.data.dailyToys == 0, "and given once there is a place")

game.players.PlayerRemoving:Fire(game.player)
Mock.step(1)
check(saves.record(Arcade.USER).Data.dailyStep == 7, "it is saved")
Arcade.done("daily chest")
