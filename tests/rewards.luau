-- lune run tests/rewards
-- The REWARDS window: the timed row and its day, what is paid and once only, invites, friends on the server,
-- and the window opening a chest. The pictures are in tools/ui-preview.
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local check = Arcade.check
local function shared(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name))
end
local Economy, Rewards, Rules, Store = shared("Economy"), shared("Rewards"), shared("Rules"), shared("Store")

-- the row ---------------------------------------------------------------------------------------------
local minutes, income = {}, 0
for i, stage in Rewards.Stages do
	minutes[i] = stage.minutes
	check(stage.contents.income > income, stage.name .. " pays more than the one before")
	income = stage.contents.income
	for _, boost in stage.contents.boosts or {} do
		check(Store.Boosts[boost.id], stage.name .. " holds a boost that exists")
	end
end
check(table.concat(minutes, " ") == "5 10 15 20 25 30 40 50 60 70 80", "the times Nate asked for")
local models = Mock.require(Arcade.shared:FindFirstChild("Models"):FindFirstChild("RewardModels"))
for _, stage in Rewards.Stages do
	check(#models.get(stage.id).parts > 8, stage.name .. " has a model")
end

local data = Rules.newData()
data.rewardClock = 299
check(Rewards.claim(data, "change") == nil, "not before 5 minutes")
data.rewardClock = 300
local before = data.earned
local rows = Rewards.claim(data, "change")
check(rows and data.coins == Economy.Start.coins + rows[1].amount, "its coins are paid")
check(data.earned == before and data.run == 0, "and are no earnings, so waiting never finishes a rebirth goal")
check(Rewards.claim(data, "change") == nil, "once")
check(Rewards.claim(data, "nothing") == nil and Rewards.claim(data, nil) == nil and Rewards.claim(data, {}) == nil, "nonsense pays nothing")
data.rewardClock = Rewards.Last
local tickets = data.tickets
Rewards.claim(data, "divine")
check(data.tickets == tickets + 3 and data.boosts.double == 900 and data.boosts.power == 900, "the last one's tickets and boosts")
data.tier = 4
check(Rewards.rows(Rewards.Stages[1].contents, 4)[1].amount > Rewards.rows(Rewards.Stages[1].contents, 1)[1].amount, "a later machine gets more")

-- the day
data = Rules.newData()
check(Rewards.turn(data, 10, true) and data.rewardDay == 10, "a first day")
data.rewardClock = 200
check(not Rewards.turn(data, 10, true) and not Rewards.turn(data, 11, false), "midnight does not cut off a player halfway")
check(Rewards.turn(data, 11, true) and data.rewardClock == 0, "coming back on another day starts again")
data.rewardClock = 400
check(not Rewards.turn(data, 12, true), "but never while one waits to be opened")
Rewards.claim(data, "change")
check(Rewards.turn(data, 12, true) and next(data.rewardClaimed) == nil, "once it is opened it does")

-- saves
local bad = Rules.load({ version = Rules.VERSION, playSeconds = -5, rewardClock = 0 / 0, rewardClaimed = "x", friendsBrought = "many", rewardDay = {} }, Economy)
check(bad.playSeconds == 0 and bad.rewardClock == 0 and next(bad.rewardClaimed) == nil and bad.friendsBrought == 0 and bad.rewardDay == 0, "a broken save is mended")
check(Rewards.friendBonus(0) == 0 and math.abs(Rewards.friendBonus(9) - 0.3) < 1e-9, "friends count up to three")

-- in the game -----------------------------------------------------------------------------------------
Mock.joinData[Arcade.USER] = { ReferredByPlayerId = 7 }
local game = Arcade.start()
game.enter()
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
local me = Sessions.all[game.player]
check(me.data.invitedBy == 7 and not me.data.inviteGift, "who invited a new player is known, and nothing is paid yet")
check(me.data.playSeconds > 0 and game.last.state.rewards, "time played is counted")

local function said(text: string): boolean
	return string.find(game.texts(), text, 1, true) ~= nil
end
local function named(name: string): any
	for _, d in game.gui:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end

Hud.open("rewards")
Mock.step(1)
check(said("Timed Rewards") and said("Premium Rewards") and said("Friend Rewards"), "it opens on the home page")
check(said("KEEP PLAYING") and said("Loose Change") and said("Not yet"), "which says what is next, and no membership")
game.click("InviteHome")
Mock.step(0.5)
check(Mock.invites == 1, "INVITE opens Roblox's window")

local coins = me.data.coins
me.data.playSeconds, me.data.rewardClock = Rewards.Friends.after, 300
Mock.step(2)
check(me.data.inviteGift and me.data.coins > coins and me.data.tickets >= 3, "after five minutes the invited friend has the gift")
check(game.last.state.rewards.ready == 1 and said("OPEN IT!"), "and the first reward waits")
coins = me.data.coins
Mock.step(3)
check(me.data.coins == coins, "the gift comes once")

-- opening one
game.click("OpenNext")
Mock.step(1)
check(named("Opening") and me.data.coins == coins, "the scene opens and nothing is paid yet")
game.click("Dark")
game.click("Dark")
Mock.step(0.3)
check(me.data.rewardClaimed.change and me.data.coins == coins + Rewards.rows(Rewards.Stages[1].contents, 1)[1].amount, "pressing it pays, once for two presses")
Mock.step(3)
check(named("Prize_coins"), "what was inside is shown")
game.click("TakeReward")
Mock.step(1)
check(not named("Opening") and said("KEEP PLAYING"), "and the page shows the next one")

-- closing the window in the middle of it loses nothing
me.data.rewardClock = 600
Mock.step(2)
game.click("SeeTimed")
Mock.step(0.5)
game.click("Timed_epic")
Mock.step(0.5)
check(not named("Opening"), "one that is not ready does not open")
game.click("Timed_stacks")
Mock.step(0.5)
game.click("Dark")
Hud.closePanel()
Mock.step(3)
check(me.data.rewardClaimed.stacks, "it is paid all the same")
Hud.open("rewards")
Mock.step(1)
check(said("KEEP PLAYING"), "and the window opens again")

-- a member
rawget(game.player, "_props").HasRobloxSubscription = true
game.click("SeePremium")
me.dirty = true
Mock.step(2)
check(said("You're a member. Thank you!") and said("COMING SOON"), "a Roblox Plus member is told so")
check(Store.Open and not said("WHEN THE SHOP OPENS"), "and the lower prices count, since the shop is open")

-- the friend who sent the invite joins
local plain = Mock.require(Arcade.server:FindFirstChild("Friends")).bonus(game.player)
check(plain == 0, "alone, sales pay as usual")
Mock.friends = function()
	return true
end
saves.put(7, { Data = { version = Rules.VERSION, coins = 0, starter = true, tier = 1, grabs = 5, playSeconds = 900 },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local host = Mock.Instance.new("Player")
rawget(host, "_props").UserId = 7
host.Name, host.DisplayName = "Mia", "Mia"
Mock.Instance.new("PlayerGui", host)
Mock.Instance.new("Backpack", host)
host.Parent = game.players
game.players.PlayerAdded:Fire(host)
Mock.step(4)
local mia = Sessions.all[host]
check(mia and mia.data.friendsBrought == 1 and mia.data.coins > 0, "whoever invited them is paid too")
check(mia.data.invitedBy == 0, "a player who had played before was not brought by anyone")
coins = mia.data.coins
Mock.step(4)
check(mia.data.friendsBrought == 1 and mia.data.coins == coins, "once")
check(math.abs(Mock.require(Arcade.server:FindFirstChild("Friends")).bonus(game.player) - 0.1) < 1e-9, "a friend here adds 10% to sales")
game.click("Page_friends")
Mock.step(1)
check(said("Mia") and said("+10%"), "and the friends page shows them")

Arcade.done("rewards")
