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
local TOTAL, LIVE = CoinFlight.Desktop.total, CoinFlight.Desktop.live
check(CoinFlight.count(0, 1, TOTAL) == 0, "nothing sold throws nothing")
check(CoinFlight.count(3, 1, TOTAL) == 3, "never more coins than were earned")
check(CoinFlight.count(1e12, 1, TOTAL) == TOTAL, "and never more than the limit")
check(CoinFlight.size(500, 0.1) < 0.1 and CoinFlight.size(500, 1) > 0.6, "a full bag is the event, a few parts are not")
check(CoinFlight.size(50000, 1) > CoinFlight.size(500, 1), "and a bigger payout is a bigger show")
check(CoinFlight.size(1e15, 1) <= 1 and CoinFlight.size(1e15) <= 1 and CoinFlight.size(0, 1) == 0, "size stays 0 to 1")

for _, case in { { 1, 0 }, { 7, 0.05 }, { 99, 0.1 }, { 4366, 0.5 }, { 123456789, 1 } } do
	local amount, size = case[1], case[2]
	local count = CoinFlight.count(amount, size, TOTAL)
	local plan = CoinFlight.plan(amount, size, count, LIVE, 1280, 720, 1100, 46, math.random)
	check(#plan == count, "as many coins as asked for")
	local worth, last, before = 0, 0, 0
	for _, coin in plan do
		worth += coin.share
		last = math.max(last, coin.born + coin.arrives)
		check(coin.born >= before - 1e-9 or not coin.rain, "in the order they appear")
		before = if coin.rain then coin.born else 0
		local x, y = CoinFlight.at(coin, 0)
		check(if coin.rain then y < 0 and x >= 0 and x <= 1280 else x == 640 and y == 360, "bursts from the middle, rains from the top")
		local px, py = x, y
		for t = 0, coin.arrives, 1 / 240 do -- no jumps on the way
			local nx, ny = CoinFlight.at(coin, t)
			check(math.abs(nx - px) < 45 and math.abs(ny - py) < 45, "it moves smoothly")
			px, py = nx, ny
		end
		x, y = CoinFlight.at(coin, coin.arrives)
		check(math.abs(x - 1100) < 0.01 and math.abs(y - 46) < 0.01, "a coin ends on the counter")
	end
	check(worth == amount, `the coins of {amount} add up to it`)
	check(last <= (if size <= 0.1 then 2.4 else 4.6), `quick when small, never endless: {last}`)
end
do -- all round, and rain across the whole screen
	local sides, columns = {}, {}
	for _, coin in CoinFlight.plan(4366, 1, 300, LIVE, 1000, 600, 900, 30, math.random) do
		if coin.rain then
			columns[math.floor(coin.x0 / 100)] = true
		else
			sides[`{coin.x1 > 500}{coin.y1 > 300}`] = true
		end
	end
	local quarters, wide = 0, 0
	for _ in sides do
		quarters += 1
	end
	for _ in columns do
		wide += 1
	end
	check(quarters == 4, "the burst goes every way")
	check(wide == 10, "the rain covers the whole width")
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
	return { coins = coins, diceKind = 1, diceWorn = 1, diceCount = 3, toolLevels = {}, bagValue = 0, toyBonus = 0, bagVoxels = 0, capacity = 100, tier = 1, upgrades = upgrades,
		stats = {}, tiers = {}, bag = 1, bags = 1, stash = {}, stashMax = 6, tools = {}, settings = {}, won = {}, seen = {},
		claimed = {}, grabs = 0, workers = {}, crew = {}, workerRoom = 0, keepers = {}, keeperOut = "", keeperClock = 0, workerTickets = 0, loose = 0, playing = false,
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

-- the tag on the counter's edge says what it moved by (the counter shows once something has been sold)
local function met(coins: number): any
	local s = state(coins)
	s.sold = true
	return s
end
Hud.setState(met(100))
Hud.sale(5000, 5100)
Hud.setState(met(5100))
local tagged = find("Change")
check(tagged.Visible and find("Delta").Text == "+5,000", "a sale does not say what it paid")
Mock.step(5)
check(not tagged.Visible, "the tag stays up")
Hud.setState(met(4900))
check(tagged.Visible and find("Delta").Text == "-200", "spending does not say what it took: " .. find("Delta").Text)
local over = met(100)
over.bagVoxels = 120
Hud.setState(over)
local count = find("BagMeter"):FindFirstChild("Count", true).Text
check(string.find(count, "^100<") ~= nil, "a bag past its size reads over it: " .. count)
Hud.setState(state(100))
Mock.step(5)

-- one sale: the counter holds, ticks up as coins land and ends exact
Hud.sale(5000, 5100)
Hud.setState(state(5100))
local thrown = CoinFly.flying()
check(thrown > 10, "coins fly")
check(amount() == Ui.number(100), "the counter waits for the coins")
Mock.step(1.2)
local mid = amount()
check(mid ~= Ui.number(100) and mid ~= Ui.number(5100), "it ticks up as they land: " .. mid)
Mock.step(3.5)
check(CoinFly.flying() == 0 and amount() == Ui.number(5100), "and ends on the real total: " .. amount())

-- a second sale mid-flight, and coins spent while they fly
Hud.sale(900, 6000)
Hud.setState(state(6000))
Mock.step(0.9)
Hud.sale(1000, 7000)
Mock.step(0.5)
check(CoinFly.visible() <= LIVE, "two sales share one limit")
Hud.setState(state(6400))
Mock.step(5)
check(CoinFly.flying() == 0 and amount() == Ui.number(6400), "ends on what the server said: " .. amount())

-- the away pay (WELCOME BACK's COLLECT): the server's total holds it already, or arrives later. Counted once.
local toServer = Mock.Instance.new("RemoteEvent")
toServer.Name = "ToServer"
toServer.Parent = Mock.game:GetService("ReplicatedStorage")
local AwayMessage = Mock.require(client:FindFirstChild("Messages"):FindFirstChild("Away"))
local AwayWindow = Mock.require(client:FindFirstChild("AwayWindow"))
local Arrivals = Mock.require(client:FindFirstChild("Arrivals"))
for _, late in { 0, 1.5 } do
	Hud.setState(met(100))
	Mock.step(5)
	local report = { card = true, coins = 5000, seconds = 36000, workers = {}, since = "" }
	AwayMessage.away(report)
	Arrivals.drop("welcome")
	AwayWindow.onCollect(report)
	Mock.step(late)
	Hud.setState(met(5100))
	Mock.step(0.05)
	check(amount() == Ui.number(100), `the pay waits for its coins ({late}s late): {amount()}`)
	Mock.step(0.3)
	check(amount() == Ui.number(100), `and does not roll in first: {amount()}`)
	Mock.step(1.15)
	check(CoinFly.flying() > 0, "the away pay's coins fly")
	Mock.step(5)
	check(amount() == Ui.number(5100), `the away pay is counted once ({late}s late): {amount()}`)
	check(find("Delta").Text == "+5,000", `and nothing is taken back: {find("Delta").Text}`)
	Hud.setState(met(5100))
	check(amount() == Ui.number(5100), "the next state changes nothing")
end
-- already paid before the card shut (it waited too long): nothing is thrown and the number never moves
do
	local report = { card = true, coins = 5000, seconds = 36000, workers = {}, since = "" }
	AwayMessage.away(report)
	Arrivals.drop("welcome")
	AwayWindow.onCollect(report)
	Mock.step(6)
	check(CoinFly.flying() == 0 and amount() == Ui.number(5100), `paid already: {amount()}`)
end
Hud.setState(state(100))
Mock.step(5)

-- the coin pictures are used again
local layer = find("Coinflight")
local made = #layer:GetChildren()
Hud.sale(100, 6500)
Hud.setState(state(6500))
Mock.step(4)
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
Mock.step(4)
check(not corner.Visible, "and goes again")
check(gui.DisplayOrder > 5, "pop-ups stay over the black bars for the whole chat")
Hud.setTalking(false)
check(gui.DisplayOrder == 0, "and back under the dialogue after it")

-- a huge sale on a slow device shows fewer coins at once, and the total is still exact
local function most(dt: number, amountSold: number, total: number): number
	Hud.sale(amountSold, total, 1, 0.25)
	Hud.setState(state(total))
	local top = 0
	for _ = 1, math.ceil(6 / dt) do
		Mock.step(dt, dt)
		top = math.max(top, CoinFly.visible())
	end
	check(CoinFly.flying() == 0 and amount() == Ui.number(total), "exact at any frame rate: " .. amount())
	return top
end
local smooth = most(1 / 60, 100000, 107500)
check(smooth > 100 and smooth <= LIVE, `a huge sale fills the screen: {smooth}`)
local slow = most(1 / 20, 100000, 207500)
check(slow < smooth * 0.65, `and thins out when frames are slow: {slow}`)
Mock.step(3)
Hud.setState(state(7500))

-- the show in the world: parts to the counter, coins back, nothing left behind
local SaleShow = Mock.require(client:FindFirstChild("SaleShow"))
local V = require("@lune/roblox").Vector3
check(SaleShow.play(V.new(0, 3, 0), 1) == 0, "no body yet, no show")
local body = Mock.Instance.new("Model", Mock.workspace)
local root = Mock.Instance.new("Part", body)
root.Name, root.Position = "HumanoidRootPart", V.new(0, 3, 10)
player.Character = body
SaleShow.saw(require("@lune/roblox").Color3.new(1, 0, 0))
local wait = SaleShow.play(V.new(0, 3, 0), 0.05)
local few = SaleShow.flying()
check(wait > 0 and few > 5, "parts fly, and the coins on screen wait for them")
Mock.step(4)
check(SaleShow.flying() == 0, "all landed")
SaleShow.play(V.new(0, 3, 0), 1)
check(SaleShow.flying() > few * 2, "a full bag throws more")
for _ = 1, 10 do
	SaleShow.play(V.new(0, 3, 0), 1)
end
check(SaleShow.flying() <= 66, "selling again and again keeps to the limit")
Mock.step(6)
check(SaleShow.flying() == 0 and #Mock.workspace:FindFirstChild("SaleShow"):GetChildren() == 0, "nothing is left in the world")
check(SaleShow.play(V.new(0, 3, 900), 1) == 0 and SaleShow.flying() == 0, "a counter far away throws nothing")

-- particles off: no coins, the counter just rolls up
Settings.set("particles", 0)
Hud.sale(500, 8000)
Hud.setState(state(8000))
check(CoinFly.flying() == 0, "no coins with particles off")
Mock.step(1)
check(amount() == Ui.number(8000), "still counts up")
check(SaleShow.play(V.new(0, 3, 0), 1) == 0 and SaleShow.flying() == 0, "and nothing flies in the world")

print(`coins: {passed} checks passed`)
process.exit(0)
