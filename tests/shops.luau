-- The walk-in shops: what a stand offers, what BUY MAX takes, and that the server buys exactly that.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, load = Arcade.check, Arcade.load

local ShopBuy = load("ShopBuy")
local Economy = load("Economy")
local Tools = load("Tools")

-- pure ---------------------------------------------------------------------------------
do
	local function save(coins: number): any
		return { coins = coins, tools = {}, toolLevels = {}, upgrades = { bag = 0 }, bag = 0, tree = {} }
	end
	local weapons = ShopBuy.weapons()
	for i = 2, #weapons do
		check(weapons[i - 1].cost <= weapons[i].cost, "weapons are cheapest first")
	end

	local list, total = ShopBuy.maxWeapons(save(20000))
	check(#list == 2 and total == 15000, `BUY MAX takes nunchucks and bat (the hammer is free) with 20,000, not {#list} for {total}`)
	check(ShopBuy.station(save(20000), "tool").buy.text == "BUY 2 WEAPONS", "and says so")
	check(ShopBuy.station(save(0), "tool").buy.count == 0 and ShopBuy.station(save(0), "tool").price == 3000, "with no coins it shows the next price")

	local poor = ShopBuy.item(save(10), "tool", "bat")
	check(poor.price == 12000 and poor.buy.act == "buy" and poor.note == "NOT ENOUGH YET", "a weapon too dear keeps its price")
	local rich = ShopBuy.item(save(100000), "tool", "bat")
	check(rich.max.count > 0 and rich.max.price <= 100000 and rich.max.price > 1200, "MAX buys it and its levels")
	local owned = save(1e12)
	owned.tools.bat, owned.toolLevels.bat = true, #Economy.Weapon.cost
	check(ShopBuy.item(owned, "tool", "bat").status == "MAXED", "a finished weapon says so")

	local third = ShopBuy.item(save(1e9), "bag", "schoolbag")
	check(third.buy.count == 2 and third.price == Economy.Upgrades.bag.cost[1] + Economy.Upgrades.bag.cost[2], "a later bag counts the ones before it")
	local none = ShopBuy.station(save(0), "bag")
	check(none.price == Economy.Upgrades.bag.cost[1] and none.buy.count == 0, "with no coins the station shows the next price")
	local some = ShopBuy.station(save(Economy.Upgrades.bag.cost[1] + Economy.Upgrades.bag.cost[2]), "bag")
	check(some.buy.count == 2, "the station counts the bags the coins pay for")
	check(ShopBuy.item(save(0), "bag", "vip").status == "VIP PASS", "a pass bag says where it comes from")
check(ShopBuy.item(save(0), "bag", "vip").buy.act == "shop" and ShopBuy.item(save(0), "bag", "vip").max == nil, "and opens the SHOP, with no max")
do -- one button when both would do the same
	local tool = Tools.get("rocket")
	check(ShopBuy.item(save(tool.cost), "tool", "rocket").max == nil, "coins for the weapon and no level: one button")
	check(ShopBuy.item(save(0), "tool", "rocket").max == nil, "none: one button")
end
end

-- in the game --------------------------------------------------------------------------
local game = Arcade.start()
game.enter()
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[game.player]
local data = session.data
local hall = Mock.workspace.Factories.Hall
local tools, bags = hall["shop-tools"], hall["shop-bags"]
local function press(prompt: any)
	prompt.Triggered:Fire(game.player)
	Mock.step(0.1)
end

data.coins = 20000
press(tools.MaxStation.ShopMaxAllPoint.ShopMaxAll)
check(data.tools.nunchucks and data.tools.bat and not data.tools.drill and data.coins == 5000, `BUY MAX bought two, {data.coins} left`)
press(tools.Stand_drill.ShopItemPoint.ShopBuy)
check(not data.tools.drill and data.coins == 5000, "too few coins buys nothing")

data.coins = 1000000
press(tools.Stand_drill.ShopItemPoint.ShopBuy)
check(data.tools.drill and data.coins == 970000, "E on a stand buys it")
local before = data.toolLevels.drill or 0
press(tools.Stand_drill.ShopItemPoint.ShopBuy)
check(data.toolLevels.drill == before + 1, "E on an owned weapon upgrades it once")
press(tools.Stand_drill.ShopItemPoint.ShopMax)
check(data.toolLevels.drill > before + 1, "F upgrades it as far as the coins go")
data.coins = 1e9
press(tools.Stand_saw.ShopItemPoint.ShopMax)
check(data.tools.saw and data.toolLevels.saw > data.toolLevels.drill and data.coins < 1e9 - 60000, "F on a new weapon buys and levels it")

-- bags: the bench for bags has to be built first
data.built = data.built or {}
data.built.bags = nil
data.coins = 1000000
press(bags.Stand_lunchbox.ShopItemPoint.ShopBuy)
check(data.upgrades.bag == 0 and data.coins == 1000000, "no bags before the Bags stand is built")
data.built.bags = true
press(bags.Stand_schoolbag.ShopItemPoint.ShopBuy)
check(data.upgrades.bag == 2, `a later bag brings the ones before it, owns {data.upgrades.bag}`)
local paid = Economy.Upgrades.bag.cost[1] + Economy.Upgrades.bag.cost[2]
check(data.coins == 1000000 - paid, "for their prices together")
press(bags.Stand_lunchbox.ShopItemPoint.ShopBuy)
check(data.bag == 2 and data.coins == 1000000 - paid, "an owned bag is worn for free")
data.coins = 1e12
press(bags.MaxStation.ShopMaxAllPoint.ShopMaxAll)
check(data.upgrades.bag == #Economy.Upgrades.bag.cost, "BUY MAX takes every bag")
press(bags.Stand_blackhole.ShopItemPoint.ShopBuy)
check(data.coins < 1e12 and data.upgrades.bag == #Economy.Upgrades.bag.cost, "a pass bag is never sold for coins")
check(not bags.Stand_blackhole.ShopItemPoint:FindFirstChild("ShopMax"), "and offers no max buying")

-- the card and price board as the player sees them
Mock.game:GetService("ReplicatedStorage").ToServer:FireServer("sync")
Mock.step(1)
check(tools.Stand_bat.ShopItemPoint.ShopBuy.ActionText == "UPGRADE", "an owned weapon's card offers an upgrade")
check(tools.Stand_rocket.ShopItemPoint.ShopBuy:GetAttribute("ShopBig") == 12000000, "an unowned one shows its price")
check(bags.Stand_blackhole.ShopItemPoint.ShopBuy.ActionText == "OPEN SHOP", "the pass bag's button shows the pass in the SHOP")

-- nothing of a side wall comes through the backs of the stands against it
for _, shop in { tools, bags } do
	local middle = shop.ShopFloor.Position.X
	-- how far a part reaches from the shop's middle, nearest and farthest
	local function span(part: any): (number, number)
		local frame = part.CFrame
		local half = (math.abs(frame.XVector.X) * part.Size.X + math.abs(frame.YVector.X) * part.Size.Y + math.abs(frame.ZVector.X) * part.Size.Z) / 2
		local off = math.abs(part.Position.X - middle)
		return off - half, off + half
	end
	local back = 0
	for _, stand in shop:GetChildren() do
		local panel = stand:FindFirstChild("BayBack")
		if panel and math.abs(panel.CFrame.ZVector.X) > 0.9 then
			local _, far = span(panel)
			back = math.max(back, far)
		end
	end
	check(back > 0, "stands stand against the side walls")
	for _, part in shop:GetDescendants() do
		if part.Name == "LowWall" or part.Name == "LowWallCap" or string.find(part.Name, "^Rail[BT]") then
			local near, far = span(part)
			-- the rails on the back wall run across the shop, and the ones outside are past the wall
			if far - near < 2 then
				check(near >= back - 0.001, `{part.Name} stays behind the stands`)
			end
		end
	end
end

-- a pass bag's card says what the pass costs, as the SHOP has it, and the pass's name under it
do
	local Store = load("Store")
	for stand, pass in { blackhole = "unlimited_bag", vip = "vip" } do
		local buy = bags["Stand_" .. stand].ShopItemPoint.ShopBuy
		local price = Store.get(pass).price
		check(buy:GetAttribute("ShopStatus") == Store.Robux .. tostring(price), `{stand}'s card shows the Robux price, got {buy:GetAttribute("ShopStatus")}`)
		check(string.find(buy:GetAttribute("ShopNote"), "PASS") ~= nil, "and which pass it is")
	end
	check(not bags.Stand_prism.ShopItemPoint.ShopBuy:GetAttribute("ShopRobux"), "the members' bag has no price")
end

-- the hall's path ends in each shop's own floor (Models/Props/Gates), so the two must agree
local Gates = Mock.require(Arcade.shared:FindFirstChild("Models"):FindFirstChild("Props"):FindFirstChild("Gates"))
for side, shop in { [1] = tools, [-1] = bags } do
	for part, name in { ShopFloor = "tile", FloorCheck = "check", Runner = "accent" } do
		local c, want = shop[part].Color, Gates.FLOORS[side][name]
		check(math.abs(c.R * 255 - want[1]) < 1 and math.abs(c.G * 255 - want[2]) < 1 and math.abs(c.B * 255 - want[3]) < 1,
			`the path to {shop.Name} has the {name} colour of its floor`)
	end
end

-- a pass bag's button opens the SHOP at that very pass
do
	bags.Stand_blackhole.ShopItemPoint.ShopBuy.Triggered:Fire(game.player)
	Mock.step(0.05)
	local screen = game.player:FindFirstChildOfClass("PlayerGui")
	local title = screen:FindFirstChild("Row_title_passes", true)
	check(title ~= nil, "the SHOP opens")
	local page = title.Parent
	-- a real window has no size in its first frame, so the jump made then can come to nothing
	page.CanvasPosition = roblox.Vector2.new(0, 0)
	Mock.step(2)
	local row = screen:FindFirstChild("Deal_unlimited_bag", true)
	check(row ~= nil, "the pass is in it")
	page = screen:FindFirstChild("Page", true) -- the window may have been laid out anew meanwhile
	while row.Parent ~= page do
		row = row.Parent
	end
	local down = row.Position.Y.Offset - page.CanvasPosition.Y
	check(down >= 0 and down < 10, `at the pass itself, {down} from the top`)
end

Arcade.done("shop")
