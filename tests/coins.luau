-- lune run tests/coins          (from the game folder)
-- The coins that fly to the counter after a sale: how they are counted and split, where they
-- fly, and that the counter ends on the real total however sales overlap.
local process = require("@lune/process")
local fs = require("@lune/fs")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

math.randomseed(3)
local _, client, shared = Mock.loadProject(root)
local CoinFlight = Mock.require(shared:FindFirstChild("CoinFlight"))

-- the math ----------------------------------------------------------------------
check(CoinFlight.count(0, 40) == 0, "nothing sold throws nothing")
check(CoinFlight.count(3, 40) == 3, "never more coins than were earned")
check(CoinFlight.count(50, 40) < CoinFlight.count(5000, 40), "a bigger sale throws more")
check(CoinFlight.count(1e12, 40) == 40, "and never more than the limit")
for _, amount in { 1, 7, 99, 4366, 123456789 } do
	local plan = CoinFlight.plan(amount, 40, 640, 360, 1100, 46, 300, math.random)
	local worth, last = 0, 0
	for _, coin in plan do
		worth += coin.share
		last = math.max(last, coin.arrives)
		local x, y = CoinFlight.at(coin, 0)
		check(x == 640 and y == 360, "a coin starts in the middle")
		x, y = CoinFlight.at(coin, coin.arrives)
		check(math.abs(x - 1100) < 0.01 and math.abs(y - 46) < 0.01, "a coin ends on the counter")
	end
	check(worth == amount, `the coins of {amount} add up to it`)
	check(last <= 1.6, "they have all landed by 1.6 s")
end
do -- all round, not one way
	local sides = {}
	for _, coin in CoinFlight.plan(4366, 40, 0, 0, 500, -300, 300, math.random) do
		sides[`{coin.x1 > 0}{coin.y1 > 0}`] = true
	end
	local quarters = 0
	for _ in sides do
		quarters += 1
	end
	check(quarters == 4, "the burst goes every way")
end

-- on the screen --------------------------------------------------------------------
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local playerGui = Mock.Instance.new("PlayerGui")
playerGui.Name = "PlayerGui"
playerGui.Parent = player

local Hud = Mock.require(client:FindFirstChild("Hud"))
local CoinFly = Mock.require(client:FindFirstChild("CoinFly"))
local Settings = Mock.require(client:FindFirstChild("Settings"))
local Ui = Mock.require(client:FindFirstChild("Ui"))
local nothing = function() end
Hud.init(nothing, nothing)

local upgrades = {}
for _, key in { "claw", "bag", "buyer", "magnet", "core", "frenzy" } do
	upgrades[key] = { level = 1, max = 5, cost = 100 }
end
upgrades.room = { level = 0, max = 2, cost = 100 }
local function state(coins: number): any
	return { coins = coins, toolLevels = {}, bagValue = 0, toyBonus = 0, bagVoxels = 0, capacity = 100, tier = 1, upgrades = upgrades,
		stats = {}, tiers = {}, bag = 1, bags = 1, stash = {}, stashMax = 6, tools = {}, settings = {}, won = {}, seen = {},
		claimed = {}, grabs = 0, workers = {}, loose = 0, playing = false, resting = {},
		store = { boosts = {}, passes = {}, purchases = {}, member = false, restricted = false, testing = false } }
end

local gui = playerGui:FindFirstChild("FactoryHud")
local function find(name: string): any
	for _, d in gui:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local function amount(): string
	return find("Amount").Text
end
local function leaveTitle()
	for _, d in gui:GetDescendants() do
		if d.ClassName == "TextLabel" and d.Text == "PLAY" then
			local button = d
			while button and button.ClassName ~= "TextButton" do
				button = button.Parent
			end
			button.Activated:Fire()
			return
		end
	end
	Hud.closePanel()
end

Hud.setState(state(100))
leaveTitle()
Mock.step(1)

-- one sale: the counter holds, ticks up as coins land and ends exact
Hud.sale(5000, 5100)
Hud.setState(state(5100))
local thrown = CoinFly.flying()
check(thrown > 10, "coins fly")
check(amount() == Ui.number(100), "the counter waits for the coins")
Mock.step(1)
local mid = amount()
check(mid ~= Ui.number(100) and mid ~= Ui.number(5100), "it ticks up as they land: " .. mid)
Mock.step(1)
check(CoinFly.flying() == 0 and amount() == Ui.number(5100), "and ends on the real total: " .. amount())

-- a second sale mid-flight, and coins spent while they fly
Hud.sale(900, 6000)
Hud.setState(state(6000))
Mock.step(0.9)
Hud.sale(1000, 7000)
check(CoinFly.flying() <= CoinFlight.MAX, "two sales share one limit")
Hud.setState(state(6400))
Mock.step(2)
check(CoinFly.flying() == 0 and amount() == Ui.number(6400), "ends on what the server said: " .. amount())

-- the coin pictures are used again
local layer = find("Coinflight")
local made = #layer:GetChildren()
Hud.sale(100, 6500)
Hud.setState(state(6500))
Mock.step(2)
check(#layer:GetChildren() == made, "no new pictures for a smaller sale")

-- opening a window drops the coins and shows the total
Hud.sale(500, 7000)
Hud.setState(state(7000))
Hud.open("settings")
check(CoinFly.flying() == 0 and amount() == Ui.number(7000), "a window ends the shower")
local touch = Mock.game:GetService("GuiService")
check(touch.TouchControlsEnabled == false, "a window hides the thumbstick and jump button")
Hud.closePanel()
check(touch.TouchControlsEnabled == true, "closing it brings them back")

-- a conversation keeps the counter up while they land, over its black bars
Hud.setTalking(true)
local corner = find("Corner")
check(not corner.Visible, "no counter during a chat")
Hud.sale(500, 7500)
Hud.setState(state(7500))
check(corner.Visible and gui.DisplayOrder > 5, "but it shows for a sale")
Mock.step(2)
check(not corner.Visible, "and goes again")
check(gui.DisplayOrder > 5, "pop-ups stay over the black bars for the whole chat")
Hud.setTalking(false)
check(gui.DisplayOrder == 0, "and back under the dialogue after it")

-- particles off: no coins, the counter just rolls up
Settings.set("particles", 0)
Hud.sale(500, 8000)
Hud.setState(state(8000))
check(CoinFly.flying() == 0, "no coins with particles off")
Mock.step(1)
check(amount() == Ui.number(8000), "still counts up")

print(`coins: {passed} checks passed`)
process.exit(0)
