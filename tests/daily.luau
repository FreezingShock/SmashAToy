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
check(not data.dailyToy, "no toy before the seventh")
local tickets = data.tickets
check(Daily.claim(data, 134) == 7 and data.dailyToy and data.tickets == tickets + 5 and data.boosts.double == 1800, "the seventh has everything, and owes a toy")
check(Daily.opened(data, 134) == 7 and Daily.opened(data, 135) == 0, "the full row shows until the day after")
check(Daily.claim(data, 135) == 1, "then it starts again")

local bad = Rules.load({ version = Rules.VERSION, dailyDay = "x", dailyStep = 99, dailyToy = 3 }, Economy)
check(bad.dailyDay == 0 and bad.dailyStep == 7 and bad.dailyToy == false, "a broken save is mended")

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
Mock.step(3)
check(me.data.dailyStep == 1 and me.data.coins == coins + Rewards.rows(Daily.Days[1].contents, me.data.tier)[1].amount, "one press opens and pays")
game.toServer:FireServer("openDaily")
Mock.step(2)
check(me.data.dailyStep == 1, "asking again pays nothing")
check(named("TakeReward"), "what was inside is shown")
game.click("TakeReward")
Mock.step(1)
check(Hud.isPanelOpen() and named("BackToGame"), "then the page, with the day ticked off")
Mock.step(3)
check(not Hud.isPanelOpen(), "which shuts by itself")

-- the seventh, with its own show, and a press that cuts the build-up short
me.data.dailyDay, me.data.dailyStep = me.data.dailyDay - 1, 6
me.dirty = true
Mock.step(1)
local before = #me.data.stash + (if me.data.pad then 1 else 0)
Hud.open("daily")
Mock.step(1)
game.click("OpenDaily")
Mock.step(1.4)
check(named("SevenGems") and DailyWindow.opening(), "the seven gems gather")
game.click("Dark")
Mock.step(0.2)
check(named("Fan") and not named("SevenGems"), "a press opens it at once")
Mock.step(6)
check(named("Prize_toy") and named("Prize_double"), "with the toy among what was inside")
check(not me.data.dailyToy and #me.data.stash + (if me.data.pad then 1 else 0) == before + 1, "the toy is in the line")
local newest = me.data.stash[#me.data.stash] or me.data.pad
check(Traits.get(newest.trait) ~= nil, "and has a trait")
game.click("TakeReward")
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
check(me.data.dailyStep == 7 and me.data.dailyToy, "a full line: the toy is owed")
table.remove(line)
table.remove(line)
Mock.step(1)
check(not me.data.dailyToy, "and given once there is a place")

game.players.PlayerRemoving:Fire(game.player)
Mock.step(1)
check(saves.record(Arcade.USER).Data.dailyStep == 7, "it is saved")
Arcade.done("daily chest")
