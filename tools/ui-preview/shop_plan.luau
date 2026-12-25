-- lune run tools/ui-preview/shop_plan <out.json>     (from the game folder)
-- The shop plan as a player would see it: the shop's sections, item pages and the
-- play screen with bought charges. Then render.mjs; the "act-" screens want a picture of the game behind them.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local _, client, shared = Mock.loadProject(".")
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local function screen(name: string)
	return Mock.require(client:FindFirstChild(name))
end
local Store, StoreIds, Rules, Economy, Tools = load("Store"), load("StoreIds"), load("Rules"), load("Economy"), load("Tools")
for i, id in StoreIds.sheets do
	StoreIds.sheets[i] = if id == 0 then 700000 + i else id
end
local images = write.images(load, true)
local playerGui = Mock.Instance.new("PlayerGui", player)
screen("Prices").load = function() end
if process.args[3] == "plus" then -- as a player with Roblox Plus sees it; Roblox works out the real numbers
	screen("Prices").of = function(item)
		return math.floor(item.price * 0.9)
	end
	screen("Prices").before = function(item)
		return item.price
	end
	screen("Prices").lower = function()
		return true
	end
end
Store.Open = true
for _, group in { StoreIds.passes, StoreIds.products, StoreIds.gifts } do
	for id in group do
		group[id] = 1
	end
end

local data = Rules.newData()
data.coins, data.tier = 640, 1
data.tools = { nunchucks = true }
local toy = Mock.require(shared:FindFirstChild("Toys"):FindFirstChild(process.args[2] or "burger_frog"))
local costs, stats = {}, {}
for key, level in data.upgrades do
	stats[key] = Rules.stat(data, Economy, key)
	costs[key] = { level = level, max = #Economy.Upgrades[key].cost, cost = Rules.nextCost(data, Economy, key) }
end
local tiers = {}
for i, info in Economy.ToyTiers do
	tiers[i] = { rarity = info.rarity, value = info.value, playCost = info.playCost, toys = {} }
end
local power = load("Breaking").power(toy, table.find(load("Rarity").Order, toy.rarity))
local state = {
	coins = data.coins, bagValue = 18, toyBonus = 0.02, bagVoxels = 60, capsules = 0, capsuleToys = 0, fuses = 0, cannonTier = 0, cannonStage = 0, dropTier = 0, dropStage = 0,
	drops = 0, tickets = 1, ticketLeft = 80, ticketEvery = 180, bagCores = {}, capacity = stats.bag, tier = 1, clawStage = 1, upgrades = costs, stats = stats, tiers = tiers,
	bag = 1, bags = 1, stash = {}, stashMax = Rules.StashMax, tools = data.tools, diceKind = 1, diceWorn = 1, diceCount = 3, toolLevels = data.toolLevels, settings = {}, won = { [toy.id] = 1 }, seen = { claw = true }, claimed = {},
	grabs = 3, plot = 1, expansion = 0, workers = {}, crew = {}, workerRoom = 0, workerTickets = 0, workerSince = 0, workerRolls = 0, loose = 0, playing = false, sold = 3,
	toy = { id = toy.id, name = toy.name, number = 1, power = power, mult = 1, rarity = toy.rarity, left = 820, total = 1000 },
	keepers = {}, keeperClock = {}, charms = {}, stars = 0, tree = {},
	store = { boosts = {}, full = {}, charges = {}, passes = {}, purchases = {}, member = false, restricted = false, testing = false, earned = 900, scale = 1 },
}
local actions = { send = function() end, equip = function() end, held = function()
	return "hammer"
end, play = function() end, close = function() end, menu = function() end, open = function() end }
local screens = {}
local function press(root: any, name: string)
	for _, d in root:GetDescendants() do
		if d.Name == name then
			d.Activated:Fire()
			Mock.step(0.5)
			return
		end
	end
	error("nothing called " .. name)
end
local Cart = screen("ShopCart")
local function shop(name: string, section: string?, item: string?, down: number?, cart: boolean?)
	for _, compact in { false, true } do
		local root = Mock.Instance.new("Frame")
		root.BackgroundTransparency = 1
		local panel = screen("Shop").panel(root, compact, actions, section)
		panel.draw(state)
		Mock.step(1.5)
		if down then
			for _, d in root:GetDescendants() do
				if d.ClassName == "ScrollingFrame" and d.Name == "Page" then
					d.CanvasPosition += roblox.Vector2.new(0, down)
				end
			end
			Mock.step(1)
		end
		if item then
			press(root, "Deal_" .. item)
			if cart then -- in the cart, with two more things
				Mock.step(0.5)
				press(root, "PageCart")
				Cart.add("vip")
				Cart.add("mini_nuke")
				Mock.step(0.5)
				press(root, "CartButton")
				Mock.step(1)
			end
		end
		screens[name .. (if compact then "-phone" else "")] = write.gui(root)
	end
end
for _, section in { "quick", "first", "passes", "boosts", "coins" } do
	shop("shop-" .. section, section)
end
shop("shop-quick2", "quick", nil, 220)
shop("shop-passes2", "passes", nil, 300)
shop("item-luck", "boosts", "boost_luck")
shop("item-mogul", "bundles", "big_bang")
shop("shop-bundles", "bundles")
shop("shop-deals", "deals")
shop("item-nuke", "quick", "mini_nuke")
shop("item-frenzy", "quick", "frenzy_now")
shop("item-snack", "quick", "smash_snack") -- a saving and Roblox Plus together: two price lines
state.store.passes = {}
shop("item-pass", "passes", "rainbow_claw")
shop("item-vip", "passes", "vip")
shop("item-kit", "first", "first_smash")
shop("shop-cart", "first", "first_smash", nil, true) -- last: the cart keeps what is in it

local Hud = screen("Hud")
Hud.init(function() end, function() end)
Hud.setTool(Tools.List[2])
local gui = playerGui:FindFirstChild("FactoryHud")
Hud.setState(state)
Mock.step(0.5)
for _, d in gui:GetDescendants() do
	if d.Name == "Title_play" then
		d.Activated:Fire()
	end
end
Mock.step(4)
local function snap(name: string)
	screens[name] = write.gui(gui:FindFirstChild("Root"))
end
local camera, input = Mock.workspace.CurrentCamera, Mock.game:GetService("UserInputService")
for _, one in { { "", 1280, 720, false }, { "-phone", 844, 390, true } } do
	rawget(input, "_props").TouchEnabled = one[4]
	camera.ViewportSize = if one[4] then roblox.Vector2.new(1280, 720) else roblox.Vector2.new(844, 390)
	Hud.resize()
	camera.ViewportSize = roblox.Vector2.new(one[2], one[3])
	Hud.resize()
	state.store.charges = { nuke = 1, frenzy = 2 }
	state.toy.left = 820
	Hud.setState(state)
	Hud.meter(0.3)
	Mock.step(3)
	snap("act-ready" .. one[1])
	-- the bomb is on its way
	state.store.charges = { frenzy = 2 }
	Hud.setState(state)
	Mock.step(1)
	snap("act-fall" .. one[1])
	state.toy.left = 0
	Hud.setState(state)
	Hud.meter(0.3)
	Mock.step(0.5)
	Hud.banner({ kind = "smashed", toy = toy.id, rarity = toy.rarity, sub = `{toy.name}: grab the Core` })
	Mock.step(1)
	snap("act-boom" .. one[1])
	Mock.step(6)
	-- a frenzy, bought
	state.toy.left = 560
	state.store.charges = { frenzy = 1 }
	Hud.setState(state)
	Hud.meter(0.87, 13)
	Hud.banner({ kind = "frenzy", sub = "Smash faster!" })
	Mock.step(1)
	snap("act-frenzy" .. one[1])
	Mock.step(6)
end
fs.writeFile(process.args[1], serde.encode("json", { images = images, screens = screens }))
