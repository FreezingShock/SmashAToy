-- lune run tools/ui-preview/popdeals <out folder>     (from the game folder)
-- Add `plus` after the folder to see the prices as a Roblox Plus member does.
-- The deals that pop up while playing. screens.json is for render.mjs: the small card and the whole screen for
-- several deals. film.json and film-phone.json are for popups.mjs: the card slides in, stays and opens.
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
if process.args[2] == "plus" then -- Roblox works out the real numbers
	screen("Prices").of = function(item)
		return math.floor(item.price * 0.9)
	end
	screen("Prices").before = function(item)
		return item.price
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
local toy = Mock.require(shared:FindFirstChild("Toys"):FindFirstChild("burger_frog"))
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
	keepers = {}, instant = { on = false }, offered = { sell_instantly = true }, store = { boosts = {}, full = {}, charges = {}, passes = {}, purchases = {}, member = false, restricted = false, testing = false, tier = 1 },
}
local actions = { send = function() end, equip = function() end, held = function()
	return "hammer"
end, play = function() end, close = function() end, menu = function() end, open = function() end }
local screens = {}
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
local Deals, DealPopup = screen("Deals"), screen("DealPopup")
local PopupDeals = load("PopupDeals")
local stepTweens = require("./tweens")(Mock)
screen("Fx").play = function() end
local camera, input = Mock.workspace.CurrentCamera, Mock.game:GetService("UserInputService")
local nothing = { buy = function() end, more = function() end, no = function() end }
local offers = {
	short = { id = "loose_change", title = "NOT ENOUGH COINS", line = "You need 60 more. This gives 120.",
		free = "Or earn them free: smash toys and sell the parts." },
	kit = { id = "first_smash", title = "NICE FIRST SALE!", line = "A head start, once per player." },
	nuke = { id = "mini_nuke", title = "THAT'S A BIG ONE!", line = "Blow up the whole toy and keep the parts." },
	pass = { id = "double_coins", title = "YOU SELL A LOT!", line = "That's 10 sales this visit already." },
	bang = { id = "big_bang", title = "BIG ONE!", line = "Everything at once." },
	vip = { id = "vip", title = "LOOKING GOOD!", line = "Be a VIP Smasher." },
	anywhere = { id = "roll_anywhere", title = "ROLL FROM ANYWHERE", line = "No walking back: press PLAY wherever you are and it starts.",
		free = "Or walk there for free: just follow the arrow.", note = "Yours forever. Each play still costs what it did.",
		works = { { icon = "claw_common", name = "CLAW" }, { icon = "capsule", name = "TOY DROP" }, { icon = "fuse", name = "TOY CANNON" },
			{ icon = "worker_ticket", name = "WORKER CHUTE" } } },
}
local FPS = 30
local function run(seconds: number, frame: (() -> ())?)
	for _ = 1, math.floor(seconds * FPS + 0.5) do
		stepTweens()
		if frame then
			frame()
		end
		Mock.step(1 / FPS, 1 / FPS)
	end
end
Deals.init(function() end)
for _, one in { { "", 1280, 720, false }, { "-phone", 844, 390, true } } do
	rawget(input, "_props").TouchEnabled = one[4]
	camera.ViewportSize = if one[4] then roblox.Vector2.new(1280, 720) else roblox.Vector2.new(844, 390)
	Hud.resize()
	camera.ViewportSize = roblox.Vector2.new(one[2], one[3])
	Hud.resize()
	Hud.setState(state)
	run(3)
	local root = gui:FindFirstChild("Root")
	for name, offer in offers do
		local parent, compact, slot = Hud.dealSlot()
		Hud.dealing(true)
		local card = DealPopup.small(parent, compact, slot, state, 0, offer, nothing)
		card.time(0.7)
		run(1)
		screens["small-" .. name .. one[1]] = write.gui(root)
		card.root:Destroy()
		Hud.dealing(false)
		Hud.cover(function() end)
		local full = DealPopup.new(root, compact, state, 0, offer, nothing)
		run(1.2)
		screens["full-" .. name .. one[1]] = write.gui(root)
		full:Destroy()
		Hud.cover(nil)
		run(1)
	end
	-- the real thing: a first sale, then the game's own timing
	Deals.init(function() end)
	Deals.setState(state)
	Deals.sold(true)
	local frames = {}
	local function frame()
		Deals.update(1 / FPS)
		table.insert(frames, write.gui(root))
	end
	run(5.5, frame)
	for _, d in root:GetDescendants() do
		if d.Name == "OpenDeal" then
			d.Activated:Fire()
			break
		end
	end
	run(3, frame)
	fs.writeFile(`{process.args[1]}/film{one[1]}.json`, serde.encode("json", { images = images, frames = frames, size = { one[2], one[3] }, fps = FPS }))
	for _, d in root:GetDescendants() do
		if d.Name == "NoThanks" then
			d.Activated:Fire()
			break
		end
	end
	run(1)
end
fs.writeFile(process.args[1] .. "/screens.json", serde.encode("json", { images = images, screens = screens }))
