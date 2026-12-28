-- lune run tools/ui-preview/dump <out.json> [plain|loading|x] [font set]     (from the game folder)
-- Builds the real client screens on the test engine and writes them down for render.mjs.
-- "plain" leaves the frame art out, as before its images are uploaded. "loading" shows what stands in
-- for each picture while it is on its way. ONLY=shop,live in the environment draws just the windows whose names start so.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local out, plain, loading = process.args[1], process.args[2] == "plain", process.args[2] == "loading"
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

local images = write.images(load, not plain)
local playerGui = Mock.Instance.new("PlayerGui", player)
if loading then
	images = {}
	Mock.pictures.seconds = 1e6
	screen("Preload").start({})
end

-- a player some way into the game
local Economy, Rules, Tools = load("Economy"), load("Rules"), load("Tools")
local data = Rules.newData()
data.coins, data.tier = 4250, 3
data.upgrades = { bag = 5, buyer = 6, magnet = 2, core = 4, frenzy = 0 }
data.toolLevels = { hammer = 13, nunchucks = 6, bat = 9, saw = 4 }
for i, kind in { "sweeper", "basher", "boxer", "ninja", "wizard", "cashier", "king" } do
	Mock.require(shared:FindFirstChild("Workers")).add(data, { kind = kind, name = ({ "Dot", "Bo", "Jinx", "Echo", "Juno", "Sol", "Rex" })[i], level = i, stars = (i - 1) % 5 + 1, look = i,
		trait = ({ [2] = "fiery", [4] = "ghostly", [7] = "cosmic" })[i] })
end
data.tools = { nunchucks = true, bat = true, saw = true }
local toys, tiers = {}, {}
for _, module in shared:FindFirstChild("Toys"):GetChildren() do
	table.insert(toys, Mock.require(module))
end
table.sort(toys, function(a, b)
	return a.name < b.name
end)
local count = 0
for i, info in Economy.ToyTiers do
	local list = {}
	for _, toy in toys do
		if toy.rarity == info.rarity then
			count += 1
			local won = if (i <= 2 and count % 3 ~= 0) or (i == 3 and count % 4 == 1) then 1 + count % 2 else 0
			data.won[toy.id] = if won > 0 then won else nil
			table.insert(list, { id = toy.id, name = toy.name, won = won, bonus = Economy.ToyBonus[toy.rarity] })
		end
	end
	tiers[i] = { rarity = info.rarity, value = info.value, playCost = info.playCost, toys = list }
end
local costs, stats = {}, {}
for key, level in data.upgrades do
	stats[key] = Rules.stat(data, Economy, key)
	costs[key] = { level = level, max = #Economy.Upgrades[key].cost, cost = Rules.nextCost(data, Economy, key) }
end
local Breaking = load("Breaking")
local function record(slot: number, id: string, left: number, trait: string?, size: string?)
	for _, toy in toys do
		if toy.id == id then
			return { slot = slot, number = slot + 1, power = Breaking.power(toy, table.find(load("Rarity").Order, toy.rarity), trait, size), total = 1000, id = id, name = toy.name, rarity = toy.rarity, mult = 1, trait = trait, size = size, left = left }
		end
	end
	error("no toy " .. id)
end
if Economy.RoomExpansions.open then
	costs.room = { level = 1, max = #Economy.RoomExpansions.cost, cost = Economy.RoomExpansions.cost[2] }
end
local byRarity = {}
for _, toy in toys do
	byRarity[toy.rarity] = byRarity[toy.rarity] or {}
	table.insert(byRarity[toy.rarity], toy.id)
end
local onPad = record(0, byRarity.Common[1], 0.6)
local state = {
	coins = data.coins, bagValue = 312, toyBonus = 0.12, bagVoxels = 410,
	clawStage = 2, rebirths = 0, run = 8240000, capsules = 2, capsuleToys = 1, fuses = 4, cannonTier = 0, cannonStage = 0, dropTier = 3, dropStage = 2, drops = 7,
	tickets = 3, ticketLeft = 134, ticketEvery = 180, bagCores = { Legendary = 1, Rare = 2 }, capacity = Economy.Upgrades.bag.capacity[3], tier = data.tier,
	upgrades = costs, stats = stats, tiers = tiers, bag = 3, bags = 3,
	special = { vip = { owned = true, room = 1125 }, prism = { owned = false, room = 1035 }, blackhole = { owned = true, room = 1e9 } }, load = 900,
	stash = { record(1, byRarity.Rare[2], 1, "golden", nil), record(2, byRarity.Uncommon[3], 1, nil, "huge"),
		record(3, byRarity.Common[4], 0.35, nil, nil), record(4, byRarity.Rare[5], 1, "galaxy", "tiny") },
	stashMax = Rules.StashMax, tools = data.tools, toolLevels = data.toolLevels, settings = {}, won = data.won, finds = data.finds, seen = { claw = true }, claimed = {},
	diceKind = 4, diceWorn = 3, diceCount = 5, grabs = 12, plot = 1, expansion = 0, workers = data.workers, toy = { id = onPad.id, name = onPad.name, number = 1, power = onPad.power, mult = 1.1, rarity = "Common", left = 600, total = 1000 }, loose = 0, playing = false,
	keepers = { pinata_pal = true, bop_bear = true }, keeperOut = "pinata_pal", keeperClock = 0,
	crew = data.crew, workerRoom = 0, workerTickets = 2, workerSince = 3, workerRolls = 4, store = { boosts = {}, passes = {}, purchases = {}, member = false, restricted = false, testing = false, tier = 2 },
}

state.tiers[state.tier].ticket, state.tiers[state.tier].playCost = true, 0 -- the newest machine takes a ticket

-- BIG=1: a late player with the longest names and the largest numbers, to see what outgrows its box
if process.env.BIG then
	table.sort(toys, function(a, b)
		return #a.name > #b.name
	end)
	local long = toys[1]
	state.coins, state.run, state.bagValue, state.bagVoxels, state.capacity, state.load = 987654321987, 9.8e14, 88888888888, 8888, 9999, 8888
	state.tickets, state.capsules, state.fuses, state.drops, state.grabs, state.rebirths = 188, 188, 188, 1888, 28888, 28
	state.bagCores = { Common = 88, Uncommon = 88, Rare = 88, Epic = 88, Legendary = 88, Mythic = 88, Divine = 88 }
	for i = 1, #state.stash do
		state.stash[i] = record(i, toys[i].id, 1, "galaxy", "colossal")
	end
	state.toy = { id = long.id, name = long.name, number = 1, power = 98765432, mult = 88, rarity = long.rarity, left = 987654321, total = 987654321, trait = "galaxy", size = "colossal" }
	state.store.boosts = { double = 35000, power = 3500, luck = 59 }
	state.store.charges = { nuke = 88, frenzy = 88, confetti = 88 }
end

local nothing = function() end
local actions = { send = nothing, equip = nothing, held = function()
	return "hammer"
end, play = nothing, close = nothing, menu = nothing, open = nothing }
local Panels, Theme = screen("Panels"), screen("Theme")
write.fonts(Theme, process.args[3])
local screens = {}
-- SIZE=width,height[,touch] in the environment: the play screen and every window at that one size, as the
-- game itself lays them out, for tools/ui-preview/check.mjs. WINDOWS=shop,book draws only those, and
-- COINS=988698383445 fills the counters with that many.
if process.env.SIZE then
	local parts = string.split(process.env.SIZE, ",")
	local width, height, touch = tonumber(parts[1]), tonumber(parts[2]), parts[3] == "touch"
	local Vector2 = require("@lune/roblox").Vector2
	local input = rawget(Mock.game:GetService("UserInputService"), "_props")
	input.TouchEnabled, input.KeyboardEnabled = touch, not touch
	Mock.workspace.CurrentCamera.ViewportSize = Vector2.new(width, height)
	local Hud = screen("Hud")
	data.tools = {}
	for _, tool in Tools.List do
		data.tools[tool.id] = true
	end
	state.tools = data.tools
	Hud.init(nothing, nothing)
	Hud.resize()
	Hud.setTool(Tools.List[1])
	local gui = playerGui:FindFirstChild("FactoryHud")
	for _, d in gui:GetDescendants() do
		if d.Name == "Title_play" then
			d.Activated:Fire()
		end
	end
	Mock.step(4)
	state.store = table.clone(state.store)
	state.store.boosts = { double = 14 * 3600, power = 23 * 60, quick = 41 }
	state.store.full = { double = 16 * 3600, power = 30 * 60, quick = 30 * 60 }
	Hud.setState(state)
	Mock.step(1)
	local function take(name: string)
		local node = write.gui(gui:FindFirstChild("Root"))
		node.size_ = nil
		screens[name] = node
		node.view = { width, height }
		node.touch = touch
	end
	take("play")
	local busy = table.clone(state)
	busy.toy = table.clone(state.toy)
	busy.toy.trait, busy.toy.size, busy.toy.left, busy.toy.power = "golden", "huge", 180, 1250
	busy.coins, busy.capacity, busy.bagVoxels, busy.bagValue = 901494701, 3300, 3300, 540500
	Hud.setState(busy)
	Hud.meter(0.62)
	Hud.toast("Set reward ready! Claim it in your BOOK.", "good")
	Hud.toast("Sell your parts at the counter.", "warn", { kind = "bagFull", bag = 3 })
	Mock.step(1)
	take("play-busy")
	Mock.step(6)
	for _, d in gui:GetDescendants() do
		if d.Name == "Card" and d.Parent.Name == "Next" then
			d.Activated:Fire()
			Mock.step(1)
			take("play-guide")
			d.Activated:Fire()
			Mock.step(1)
			break
		end
	end
	Hud.setState(state)
	Hud.banner({ kind = "sold", amount = 4366, sub = "coins for your parts" })
	Mock.step(0.8)
	take("play-banner")
	Mock.step(6)
	local late = table.clone(state)
	late.tier, late.cannonTier, late.cannonStage = 7, 6, 1
	late.rebirths, late.run, late.stars, late.vault = 2, 41500000, 4, 6
	local pools = {}
	for tier, name in load("Rarity").Order do
		pools[tier] = {}
		for _, toy in toys do
			if toy.rarity == name then
				table.insert(pools[tier], toy.id)
			end
		end
	end
	state.rewards = { clock = 1634, claimed = { change = true, stacks = true }, ready = 1, played = 45240, brought = 2, friends = { { id = 0, name = "Blockbeater" } },
		daily = { ready = true, opened = 2, toys = load("Daily").toys(Rules.newData(), 1, 11, pools) } }
	late.rewards = state.rewards
	local windows = { "shop", "upgrades", "clawpath", "machine", "drop", "droppath", "cannon", "cannonpath", "upgraded",
		"away", "chute", "workers", "items", "book", "rewards", "daily", "leaving", "rebirth", "settings", "howto", "progress" }
	if process.env.COINS then
		state.coins = tonumber(process.env.COINS)
		data.coins, late.coins = state.coins, state.coins
	end
	if process.env.WINDOWS then
		windows = string.split(process.env.WINDOWS, ",")
	end
	if process.env.AWAY then -- a crew's haul that big, waiting on WELCOME BACK
		local total = tonumber(process.env.AWAY)
		local shares = load("WorkerPay").away(data, 31500, 300, 1.3)
		screen("AwayWindow").set({ seconds = 31500, coins = total, workers = shares, since = "0.6.0" })
	end
	for _, name in windows do
		local ok, problem = pcall(function()
			Hud.setState(if name == "cannon" or name == "cannonpath" or name == "rebirth" then late else state)
			Hud.open(name, if name == "upgraded" then { tab = "claw", item = "3 3 4" } else nil)
			Mock.step(1.2)
			take(name)
			Hud.closePanel()
			Mock.step(2)
		end)
		if not ok then
			print(name .. " did not open: " .. tostring(problem))
		end
	end
	fs.writeFile(out, serde.encode("json", { images = images, screens = screens }))
	process.exit(0)
end
local only = process.env.ONLY
local function shoot(name: string, build: (any, boolean) -> any)
	local wanted = not only
	for _, start in string.split(only or "", ",") do
		wanted = wanted or (start ~= "" and string.sub(name, 1, #start) == start)
	end
	if not wanted then
		return
	end
	for _, compact in { false, true } do
		local root = Mock.Instance.new("Frame")
		root.BackgroundTransparency = 1
		local panel = build(root, compact)
		if panel then
			panel.draw(state)
		end
		Mock.step(0.8)
		screens[name .. (if compact then "-phone" else "")] = write.gui(root)
	end
end
-- the machines' ODDS windows: as they open, far down the list, and with a toy pressed
state.beyond = {} -- the rarities past Divine and their toys, as the server sends them
for i, info in Economy.Beyond do
	local names = {}
	for _, toy in toys do
		if toy.rarity == info.rarity then
			table.insert(names, { id = toy.id, name = toy.name, won = 0, bonus = Economy.ToyBonus[info.rarity] })
		end
	end
	state.beyond[i] = { rarity = info.rarity, value = info.value, rebirths = info.rebirths, toys = names }
end
local odds = table.clone(state)
odds.dropTier, odds.dropStage, odds.cannonTier, odds.cannonStage = state.tier, 1, 5, 2
odds.tiers = table.clone(state.tiers)
odds.tiers[state.tier] = table.clone(state.tiers[state.tier])
odds.tiers[state.tier].stage = state.clawStage
local late = table.clone(odds) -- the cannon stays behind the claw
late.tier = 7
odds.capsules, odds.capsuleToys, odds.fuses = state.capsules or 3, state.capsuleToys or 4, state.fuses or 0
-- a Divine machine, with the rarities past Divine in its list
local top = table.clone(state)
top.tier, top.rebirths = 7, 3
for part, share in { [""] = 0, ["-mid"] = 0.45, ["-end"] = 1 } do
	shoot("odds-top" .. part, function(root, compact)
		local panel = screen("ClawMenu").panel(root, compact, actions)
		panel.draw(top)
		Mock.step(1)
		for _, d in root:GetDescendants() do
			if d.ClassName == "ScrollingFrame" and d.Name == "Shelves" then
				d.CanvasPosition = require("@lune/roblox").Vector2.new(0, math.max(0, d.CanvasSize.Y.Offset - d.Size.Y.Offset) * share)
			end
		end
		Mock.step(1)
		return { draw = function() end }
	end)
end
-- the ends of the game and an empty purse: a new save, a finished machine, no ticket, too few coins
do
	local function claw(tier: number, stage: number, coins: number, tickets: number, cost: number): any
		local one = table.clone(odds)
		one.tier, one.clawStage, one.coins, one.tickets = tier, stage, coins, tickets
		one.tiers = table.clone(state.tiers)
		one.tiers[tier] = table.clone(state.tiers[tier])
		one.tiers[tier].stage, one.tiers[tier].playCost, one.tiers[tier].ticket = stage, cost, tickets > 0
		return one
	end
	local new = claw(1, 1, 0, 0, 0)
	new.diceCount, new.diceKind, new.diceWorn, new.finds, new.toyBonus, new.dry = 3, 1, 0, {}, 0, {}
	new.capsules, new.capsuleToys = 0, 0
	for i, info in new.tiers do
		local one, list = table.clone(info), {}
		for n, toy in info.toys do
			list[n] = table.clone(toy)
			list[n].won = 0
		end
		one.toys = list
		new.tiers[i] = one
	end
	local poor = claw(3, 2, 120, 0, 6000)
	poor.tiers[1] = table.clone(poor.tiers[1])
	poor.tiers[1].playCost = 0
	for name, one in { new = new, done = claw(7, 3, 9e8, 0, 1500000), poor = poor, short = claw(3, 2, 120, 0, 6000), pay = claw(3, 2, 90000, 0, 6000) } do
		shoot("odds-is-" .. name, function(root, compact)
			local panel = screen("ClawMenu").panel(root, compact, actions)
			panel.draw(one)
			Mock.step(1)
			return { draw = function() end }
		end)
	end
end
shoot("odds-lit", function(root, compact) -- a share under the pointer
	screen("ClawMenu").panel(root, compact, actions).draw(odds)
	Mock.step(1)
	root:FindFirstChild("Share_Uncommon", true).MouseEnter:Fire()
	Mock.step(1)
	return { draw = function() end }
end)
shoot("odds-toy", function(root, compact)
	screen("ClawMenu").panel(root, compact, actions).draw(odds)
	Mock.step(1)
	root:FindFirstChild("Entry_" .. state.tiers[7].toys[1].id, true).Activated:Fire()
	Mock.step(1)
	return { draw = function() end }
end)
for name, file in { odds = "ClawMenu", ["odds-drop"] = "DropMenu", ["odds-cannon"] = "CannonMenu" } do
	local function scrolled(root: any, share: number)
		for _, d in root:GetDescendants() do
			if d.ClassName == "ScrollingFrame" and d.Name == "Shelves" then
				d.CanvasPosition = require("@lune/roblox").Vector2.new(0, math.max(0, d.CanvasSize.Y.Offset - d.Size.Y.Offset) * share)
			end
		end
	end
	for part, share in { [""] = 0, ["-mid"] = 0.45, ["-low"] = 0.75, ["-end"] = 1 } do
		shoot(name .. part, function(root, compact)
			local panel = screen(file).panel(root, compact, actions)
			panel.draw(if name == "odds-cannon" then late else odds)
			Mock.step(1)
			scrolled(root, share)
			Mock.step(1)
			return { draw = function() end }
		end)
	end
	-- the other two pages, from the top and further down
	for _, page in { "traits", "dice" } do
		for part, share in { [""] = 0, ["-mid"] = 0.45, ["-end"] = 1 } do
			shoot(`{name}-{page}{part}`, function(root, compact)
				local panel = screen(file).panel(root, compact, actions)
				panel.draw(if name == "odds-cannon" then late else odds)
				root:FindFirstChild("Tab_" .. page, true).Activated:Fire()
				Mock.step(1)
				scrolled(root, share)
				Mock.step(1)
				return { draw = function() end }
			end)
		end
	end
	shoot(name .. "-toy", function(root, compact)
		local panel = screen(file).panel(root, compact, actions)
		panel.draw(if name == "odds-cannon" then late else odds)
		Mock.step(1)
		for _, d in root:GetDescendants() do
			if d.ClassName == "TextButton" and string.sub(d.Name, 1, 6) == "Entry_" then
				d.Activated:Fire()
				break
			end
		end
		Mock.step(1)
		return { draw = function() end }
	end)
end
-- the DICE window with a kind picked
for _, kind in { "inferno", "galaxy" } do
	shoot("upgrades-dice-" .. kind, function(root, compact)
		local panel = screen("Upgrades").panel(root, compact, actions, "dice")
		local rich = table.clone(state)
		rich.coins, rich.tier, rich.diceKind = 4e6, 6, 7
		panel.draw(rich)
		Mock.step(1)
		local n = table.find({ "oak", "frost", "inferno", "thunder", "midas", "brilliant", "prism", "galaxy", "celestial" }, kind) :: number + 1
		local cells = {}
		for _, d in root:GetDescendants() do
			if d.ClassName == "TextButton" and d.Parent.Name == "Cards" then
				table.insert(cells, d)
			end
		end
		if cells[n] then
			cells[n].Activated:Fire()
		end
		Mock.step(2)
		return { draw = function() end }
	end)
end
-- UPGRADES, a number being how many windows further down it is, then the shop as it is now, and as if it were open:
-- "live" for anyone, "mine" for a member who owns a few things, and the pages of an item, a gift and the cart.
local Store, StoreIds = load("Store"), load("StoreIds")
for section, pages in { tools = 1, gear = 0, dice = 0, keepers = 0 } do
	for page = 0, pages do
		shoot(`upgrades-{section}` .. (if page > 0 then tostring(page) else ""), function(root, compact)
			local panel = screen("Upgrades").panel(root, compact, actions, section)
			panel.draw(state)
			for _, d in root:GetDescendants() do
				if d.Name == "Cards" then
					d.CanvasPosition = require("@lune/roblox").Vector2.new(0, page * (if compact then 260 else 480))
				end
			end
			return { draw = function() end }
		end)
	end
end
shoot("workers", function(root, compact)
	return screen("WorkersWindow").panel(root, compact, actions, "w4")
end)
shoot("workers-none", function(root, compact)
	local none = table.clone(state)
	none.workers, none.crew, none.workerTickets = {}, {}, 4
	local panel = screen("WorkersWindow").panel(root, compact, actions)
	panel.draw(none)
	return { draw = function() end }
end)
shoot("workers-bench", function(root, compact)
	return screen("WorkersWindow").panel(root, compact, actions, "w7")
end)
shoot("away", function(root, compact)
	local AwayWindow = screen("AwayWindow")
	local shares, total = load("WorkerPay").away(data, 31500, 300, 1.3)
	total = tonumber(process.env.AWAY) or total -- AWAY=123456789012: the widest a haul gets, to see the card hold it
	AwayWindow.set({ seconds = 31500, coins = total, workers = shares, since = "0.6.0" })
	local panel = AwayWindow.panel(root, compact, actions)
	panel.draw(state)
	Mock.step(1.5)
	return panel
end)
shoot("away-nocrew", function(root, compact)
	local AwayWindow = screen("AwayWindow")
	AwayWindow.set({ seconds = 90000, coins = 0, workers = {}, since = "0.7.4" })
	local panel = AwayWindow.panel(root, compact, actions)
	panel.draw(state)
	Mock.step(1.5)
	return panel
end)
local Stay = screen("StayWindow")
for _, mode in { "", "-one" } do
	shoot("leaving" .. mode, function(root, compact)
		local toy = state.tiers[3].toys[1]
		local gifts = if mode == "-one" then { "toy" } else { "smash", "toy" }
		Stay.set({ gifts = gifts, toy = { id = toy.id, name = toy.name, rarity = "Rare" }, tier = 3, rarity = "Rare" })
		local panel = Stay.panel(root, compact, actions)
		panel.draw(state)
		Mock.step(1.2)
		return { draw = function() end }
	end)
end
shoot("chute", function(root, compact)
	return screen("ChuteMenu").panel(root, compact, actions)
end)
local function shop(name: string, start: string?, presses: { string }?, after: (() -> ())?)
	shoot(name, function(root, compact)
		for _, item in load("Store").All do
			screen("ShopCart").remove(item.id)
		end
		local panel = screen("Shop").panel(root, compact, actions, start)
		panel.draw(state)
		Mock.step(1.5)
		for _, press in presses or {} do
			for _, d in root:GetDescendants() do
				if d.Name == press then
					d.Activated:Fire()
					break
				end
			end
			Mock.step(0.3)
		end
		if after then
			after()
		end
		Mock.step(0.5)
		return { draw = function() end }
	end)
end
shop("shop")
shop("shop-item", nil, { "Deal_boom_box" })
screen("Prices").load = nothing -- the test engine's own prices are made up
Store.Open = true
for _, group in { StoreIds.passes, StoreIds.products, StoreIds.gifts } do
	for id in group do
		group[id] = 1
	end
end
for _, section in { "deals", "first", "bundles", "passes", "boosts", "coins" } do
	shop("live-" .. section, section)
end
shop("live-item", nil, { "Deal_boom_box" })
shop("live-pass", nil, { "Deal_double_coins" })
shop("live-pack", nil, { "Deal_coins_4" })
local function friends(id: string, list: { any }): () -> ()
	return function()
		for _, one in list do
			one.contents, one.swapped = Store.contents(Store.get(id), one.tools, {}, one.tier, true)
		end
		screen("Shop").friends({ id = id, list = list })
	end
end
local crowd = {
	{ id = 11, name = "blockbeater", display = "Blockbeater", can = "ok", tools = {}, tier = 3 },
	{ id = 12, name = "mina_smash", display = "Mina", can = "ok", tools = { rocket = true }, tier = 1 },
	{ id = 13, name = "robo_tim", display = "Robo Tim", can = "cannot", tools = {}, tier = 1 },
	{ id = 14, name = "clawqueen", display = "Claw Queen", can = "ok", tools = {}, tier = 5 },
}
shop("live-friend", nil, { "Deal_boom_box", "ForFriend" }, function()
	friends("boom_box", crowd)()
end)
local function gift(root: any, press: string)
	for _, d in root:GetDescendants() do
		if d.Name == press then
			d.Activated:Fire()
			return
		end
	end
end
shoot("live-gift", function(root, compact)
	local panel = screen("Shop").panel(root, compact, actions)
	panel.draw(state)
	Mock.step(1)
	gift(root, "Deal_boom_box")
	gift(root, "ForFriend")
	friends("boom_box", crowd)()
	gift(root, "Friend_12")
	Mock.step(0.5)
	return { draw = function() end }
end)
-- just bought: the pop-up in the window's header
shoot("live-bought", function(root, compact)
	local Popups = screen("Popups")
	state.coins = 1005634230
	local panel = screen("Shop").panel(root, compact, actions)
	panel.draw(state)
	Mock.step(1)
	gift(root, "Deal_boom_box")
	Mock.step(0.5)
	Popups.mount(root, load("HudLayout").get(if compact then 844 else 1280, if compact then 390 else 720, compact))
	Popups.place({ x = 0.5, inset = 0, top = 0, low = true, slot = panel.notices })
	Popups.notice({ text = "Boom Box is yours. Have fun!", tone = "good" })
	return { draw = function() end }
end)
-- news from the book over the machines' windows, clear of ODDS and PLAY
for name, open in { ["claw-notice"] = screen("ClawMenu").panel, ["cannon-notice"] = screen("CannonMenu").panel, ["clawpath-notice"] = screen("ClawPath").panel } do
	shoot(name, function(root, compact)
		local Popups = screen("Popups")
		local panel = open(root, compact, actions)
		local at = table.clone(state)
		at.tier, at.clawStage, at.cannonTier, at.cannonStage = 6, 1, 6, 1
		panel.draw(at)
		Popups.mount(root, load("HudLayout").get(if compact then 844 else 1280, if compact then 390 else 720, compact))
		Popups.place({ x = 0.5, inset = 0, top = 0, low = true, slot = panel.notices })
		Popups.notice({ text = "New in your book: Boba Axolotl", tone = "good" })
		Mock.step(0.5)
		return { draw = function() end }
	end)
end
-- the longest kind of news, while the machine's menu is open
shoot("chute-notice", function(root, compact)
	local Popups = screen("Popups")
	local panel = screen("ChuteMenu").panel(root, compact, actions)
	panel.draw(state)
	Popups.mount(root, load("HudLayout").get(if compact then 844 else 1280, if compact then 390 else 720, compact))
	Popups.place({ x = 0.5, inset = 0, top = 0, low = true, slot = panel.notices })
	Popups.notice({ text = "Sleepy Stocker won you a Celestial Lantern Koi Pagoda!", kind = "luckyWin", toy = "ramen_panda", rarity = "Rare", tone = "good" })
	Mock.step(0.5)
	return { draw = function() end }
end)
-- news at the longest name there is, over PRIZES and over the play screen
for name, window in { ["odds-crew"] = true, ["crew-win"] = false } do
	shoot(name, function(root, compact)
		local Popups = screen("Popups")
		local panel = if window then screen("ClawMenu").panel(root, compact, actions) else nil
		if panel then
			panel.draw(state)
		end
		Popups.mount(root, load("HudLayout").get(if compact then 844 else 1280, if compact then 390 else 720, compact))
		Popups.place({ x = 0.5, inset = 0, top = 60, low = window, slot = panel and panel.notices })
		Popups.notice({ text = "Popcorn Seller won you a Colossal Poisonous Kraken Treasure Galleon!", kind = "luckyWin", tone = "good" })
		Mock.step(0.5)
		return { draw = function() end }
	end)
end
-- a charm found while a window was open, once that is closed
shoot("charm-ticket", function(root, compact)
	local Popups = screen("Popups")
	Popups.mount(root, load("HudLayout").get(if compact then 844 else 1280, if compact then 390 else 720, compact))
	Popups.place({ x = 0.5, inset = 0, top = 60, low = false })
	Popups.notice({ text = "Headphones! Arcade Bits 4/4, row complete", kind = "charm", charm = "headphones", rarity = "Rare", tone = "good" })
	Mock.step(0.9)
	return { draw = function() end }
end)
-- a charm found, at the longest line there is
shoot("charm-found", function(root, compact)
	local Popups = screen("Popups")
	Popups.mount(root, load("HudLayout").get(if compact then 844 else 1280, if compact then 390 else 720, compact))
	Popups.place({ x = 0.5, inset = 0, top = 60, low = false })
	Popups.banner({ kind = "charm", charm = "headphones", rarity = "Rare", text = "Headphones", level = 3, seconds = 3.2,
		sub = "+0.5s Frenzy time and 1,500 coins! Arcade Bits 3/4" })
	Mock.step(0.9)
	return { draw = function() end }
end)
state.coins = data.coins
shop("live-empty", nil, { "CartButton" })
shop("live-cart", nil, { "Cart_boom_box", "PageCart", "PageBack", "Cart_double_coins", "PageCart", "PageBack", "Cart_boost_power", "PageCart", "PageBack",
	"Cart_coins_3", "PageCart", "PageBack", "CartButton" })
state.store.member, state.store.passes, state.store.purchases = true, { vip = true, titan_arms = true }, { first_warmup = 1, coins_1 = 1 }
shop("mine", nil)
shop("mine-passes", "passes")
Store.Open = false
local rewardsNow = { clock = 1634, claimed = { change = true, stacks = true, crate = true, truck = true }, ready = 1, played = 45240, brought = 2, daily = { ready = true, opened = 2, toys = { false, false, false, false, false, false, false } },
	friends = { { id = 0, name = "Blockbeater" }, { id = 0, name = "Mina" } } }
state.store.member = false
for _, page in { "home", "timed", "premium", "friends" } do
	shoot("rewards-" .. page, function(root, compact)
		state.rewards = rewardsNow
		return screen("RewardsWindow").panel(root, compact, actions, page)
	end)
end
shoot("rewards-member", function(root, compact)
	local at = table.clone(state)
	at.store = table.clone(state.store)
	at.store.member = true
	at.rewards = table.clone(rewardsNow)
	at.rewards.claimed = table.clone(rewardsNow.claimed)
	at.rewards.claimed.common, at.rewards.ready, at.rewards.friends = true, 0, {}
	screen("RewardsWindow").panel(root, compact, actions).draw(at)
	return { draw = function() end }
end)
shoot("rewards-perks", function(root, compact)
	local at = table.clone(state)
	at.store = table.clone(state.store)
	at.store.member, at.rewards = true, rewardsNow
	screen("RewardsWindow").panel(root, compact, actions, "premium").draw(at)
	return { draw = function() end }
end)
shoot("settings", function(root, compact)
	return Panels.settings(root, compact, actions)
end)
shoot("changelog", function(root, compact)
	return screen("Changelog").panel(root, compact, actions)
end)
shoot("howto", function(root, compact)
	return screen("TitlePages").howto(root, compact, actions)
end)
shoot("progress", function(root, compact)
	return screen("RoadWindow").panel(root, compact, actions)
end)
-- the server pays the toys' set rewards by itself
load("Codex").payToys(state, load("Codex").build(Economy, toys, load("Tools").List, {}))
shoot("book", function(root, compact)
	return screen("Book").panel(root, compact, actions)
end)
-- the book's other pages: the buttons pressed to get to each
local function bookPage(name: string, presses: { string }, change: any?)
	shoot("book-" .. name, function(root, compact)
		local panel = screen("Book").panel(root, compact, actions)
		panel.draw(state)
		for _, press in presses do
			for _, d in root:GetDescendants() do
				if d.ClassName == "TextButton" then
					local said = d.Name == press
					for _, inner in d:GetDescendants() do
						said = said or (inner.ClassName == "TextLabel" and inner.Text == press)
					end
					if said then
						d.Activated:Fire()
						break
					end
				end
			end
		end
		return { draw = function()
			if change then
				local undo = change(state)
				panel.draw(state)
				undo()
				-- the coins a claim sends flying have landed by the time the picture is taken
				Mock.step(2)
			end
		end }
	end)
end
bookPage("rare", { "Set_toys:Rare" })
-- a toy's enlarged view: with many versions won, with none, and not found
data.finds[byRarity.Common[1]] = { ["golden:huge"] = 1, ["galaxy:"] = 2, ["fiery:"] = 4, [":tiny"] = 11, ["wooden:large"] = 3 }
data.finds[byRarity.Uncommon[2]] = { ["ruby:"] = 1 }
data.won[byRarity.Common[1]], data.won[byRarity.Uncommon[2]] = 21, 3
bookPage("toy", { "Entry_" .. byRarity.Common[1] })
bookPage("toy-plain", { "Entry_" .. byRarity.Common[2] })
bookPage("toy-unfound", { "Entry_" .. byRarity.Legendary[1] })
bookPage("tools", { "TOOLS" })
bookPage("tool", { "TOOLS", "Entry_hammer" })
bookPage("tool-unfound", { "TOOLS", "Entry_nuke" })
bookPage("machines", { "MACHINES" })
bookPage("machines-drop", { "MACHINES", "Set_drop" })
bookPage("machine", { "MACHINES", "Entry_claw_common_1" })
bookPage("machine-unfound", { "MACHINES", "Entry_cannon_mythic_1" })
bookPage("traits", { "TRAITS" })
bookPage("trait", { "TRAITS", "Entry_trait_galaxy" })
-- charms: a full row to claim, one claimed, one found just now, the rest partly there
local function someCharms(s: any)
	local before, claimed = s.charms, s.claimed
	s.charms, s.claimed = {}, table.clone(claimed)
	s.claimed["charms:Common:full"] = true
	for i, row in load("Charms").Rows do
		for j, charm in row.charms do
			if i <= 2 or (i * 3 + j * 5) % 7 < 7 - i then
				s.charms[charm.id] = true
			end
		end
	end
	return function()
		s.charms, s.claimed = before, claimed
	end
end
bookPage("charms", { "CHARMS" }, someCharms)
bookPage("charms-divine", { "CHARMS", "Set_charms:Divine" }, someCharms)
bookPage("charm", { "CHARMS", "Entry_marble" }, someCharms)
bookPage("charm-row", { "CHARMS", "Entry_popcorn_tub" }, someCharms)
bookPage("charm-unfound", { "CHARMS", "Entry_ring_planet" }, someCharms)
bookPage("size", { "TRAITS", "Entry_size_huge" })
-- a rich, finished collection: a very long coin count, every reward claimed and big numbers
local function rich(s: any)
	local won, tools, seen, claimed, coins, levels = s.won, s.tools, s.seen, s.claimed, s.coins, s.toolLevels
	s.coins, s.won, s.tools, s.toolLevels = 999467778, {}, {}, {}
	for _, tier in s.tiers do
		for _, toy in tier.toys do
			s.won[toy.id] = 999467
		end
		s.claimed = table.clone(s.claimed)
	end
	for _, tool in load("Tools").List do
		s.tools[tool.id], s.toolLevels[tool.id] = true, 20
	end
	s.seen = { claw_machine = true }
	for _, rarity in load("Rarity").Order do
		s.seen[`claw_{string.lower(rarity)}_1`] = true
		s.claimed[`toys:{rarity}:half`], s.claimed[`toys:{rarity}:full`] = true, true
	end
	for _, id in { "tools", "machines" } do
		s.claimed[id .. ":half"], s.claimed[id .. ":full"] = true, true
	end
	return function()
		s.won, s.tools, s.seen, s.claimed, s.coins, s.toolLevels = won, tools, seen, claimed, coins, levels
	end
end
bookPage("rich-toys", { "Set_toys:Divine" }, rich)
bookPage("rich-tools", { "TOOLS", "Entry_nuke" }, rich)
bookPage("rich-machines", { "MACHINES" }, rich)
-- a reward waiting beside a billion coins
bookPage("claim-machines", { "MACHINES" }, function(s: any)
	local seen, coins = s.seen, s.coins
	s.coins, s.seen = 1000000000, {}
	for _, rarity in load("Rarity").Order do
		s.seen[`claw_{string.lower(rarity)}_1`] = true
	end
	return function()
		s.seen, s.coins = seen, coins
	end
end)
-- every common toy won just now, so the finds are new and the shelf is complete
bookPage("done", { "Set_toys:Common" }, function(s: any)
	local before = table.clone(s.won)
	for _, toy in s.tiers[1].toys do
		s.won[toy.id] = s.won[toy.id] or 1
	end
	return function()
		s.won = before
	end
end)
shoot("items", function(root, compact)
	return screen("Inventory").new(root, compact, actions)
end)
shoot("bags", function(root, compact)
	screen("Inventory").show("bags")
	return screen("Inventory").new(root, compact, actions)
end)
shoot("items-tools", function(root, compact)
	screen("Inventory").show("tools")
	return screen("Inventory").new(root, compact, actions)
end)
-- a weapon and a bag that are not owned, compared with the ones in use
for name, pick in { ["items-tools-pick"] = { "tools", "Card_chompers" }, ["bags-pick"] = { "bags", "Card_vacuum" },
	["bags-hole"] = { "bags", "Card_blackhole" }, ["bags-chest"] = { "bags", "Card_chest" }, ["bags-members"] = { "bags", "Card_prism" } } do
	shoot(name, function(root, compact)
		screen("Inventory").show(pick[1])
		local panel = screen("Inventory").new(root, compact, actions)
		panel.draw(state)
		for _, d in root:GetDescendants() do
			if d.Name == pick[2] then
				d.Activated:Fire()
				break
			end
		end
		Mock.step(1.5)
		return panel
	end)
end
-- a toy in the queue, chosen
shoot("items-pick", function(root, compact)
	screen("Inventory").show("toys")
	local panel = screen("Inventory").new(root, compact, actions)
	panel.draw(state)
	for _, d in root:GetDescendants() do
		if d.Name == "Card_toy5" then
			d.Activated:Fire()
			break
		end
	end
	Mock.step(1.5)
	return panel
end)
shoot("items-none", function(root, compact)
	local panel = screen("Inventory").new(root, compact, actions)
	return { draw = function(s: any)
		local none = table.clone(s)
		none.toy, none.stash = nil, {}
		panel.draw(none)
	end }
end)
shoot("menu-new", function(root, compact)
	local _, controls = screen("Menu").build(root, compact, nothing)
	controls.screen.fade.BackgroundTransparency = 1
	controls.screen.stop(5, 6, "SMASH PAD")
end)
shoot("loading", function(root, compact)
	Mock.workspace.CurrentCamera.ViewportSize = require("@lune/roblox").Vector2.new(if compact then 844 else 1280, if compact then 390 else 720)
	Mock.run(Mock.game:GetService("ReplicatedFirst"):FindFirstChild("Loading"))
	Mock.step(1.5)
	local gui = Mock.localPlayer:FindFirstChildOfClass("PlayerGui"):FindFirstChild("Loading")
	gui:FindFirstChild("Back").Parent = root
	gui:Destroy()
end)
shoot("menu", function(root, compact)
	local _, controls = screen("Menu").build(root, compact, nothing)
	local back = table.clone(state)
	back.news = true
	back.rewards = { ready = 1 }
	controls.update(back)
	local view = controls.screen
	if view then
		view.fade.BackgroundTransparency = 1
		view.stop(5, 6, "SMASH PAD")
	end
end)
-- the sound picker (Studio only), with a few sounds picked
do
	local SoundLab, camera = screen("SoundLab"), Mock.workspace.CurrentCamera
	local full = camera.ViewportSize
	SoundLab.init(nothing)
	SoundLab.load({ snd_hit_hammer = 3, snd_swing = 1, snd_pickup = 0, snd_core = 2 })
	for name, size in { sounds = { 1280, 720 }, ["sounds-phone"] = { 844, 390 } } do
		camera.ViewportSize = require("@lune/roblox").Vector2.new(size[1], size[2])
		SoundLab.toggle()
		Mock.step(0.8)
		screens[name] = write.gui(playerGui:FindFirstChild("SoundLab"):FindFirstChild("Page"))
		SoundLab.toggle()
	end
	camera.ViewportSize = full
end
-- the HUD is one screen that builds itself, so it is made twice at the two sizes
do
	local Hud = screen("Hud")
	data.tools = {}
	for _, tool in Tools.List do
		data.tools[tool.id] = true
	end
	state.tools = data.tools
	Hud.init(nothing, nothing)
	Hud.setTool(Tools.List[1])
	local gui = playerGui:FindFirstChild("FactoryHud")
	-- one long boost and two short ones, part way down their rings
	state.store = table.clone(state.store)
	state.store.boosts = { double = 14 * 3600 + 13 * 60, power = 23 * 60, luck = 41 }
	state.store.full = { double = 16 * 3600, power = 30 * 60, luck = 30 * 60 }
	state.store.charges = { nuke = 2, frenzy = 1 }
	state.cannonTier = 1
	Hud.setState(state)
	Mock.step(0.5)
	Hud.toast("Your progress is saved.", "good")
	Mock.step(0.8)
	screens["title-toast"] = write.gui(gui:FindFirstChild("Root"))
	for _, d in gui:GetDescendants() do -- only PLAY leaves the title screen
		if d.Name == "Title_play" then
			d.Activated:Fire()
		end
	end
	Mock.step(4)
	Hud.toast("Set reward ready! Claim it in your BOOK.", "good")
	Hud.toast("Set reward ready! Claim it in your BOOK.", "good")
	Hud.toast("Sell your parts at the counter.", "warn", { kind = "bagFull", bag = 3 })
	Mock.step(0.8)
	screens.hud = write.gui(gui:FindFirstChild("Root"))
	-- the tooltip of one thing, `at` being where it is drawn: x, y, width, height
	local function tip(shot: string, name: string, at: { number }, inside: string?)
		for _, d in gui:GetDescendants() do
			if d.Name == name and d:IsA("GuiObject") and (not inside or d.Parent.Name == inside) then
				local props, Vector2 = rawget(d, "_props"), require("@lune/roblox").Vector2
				props.AbsolutePosition, props.AbsoluteSize = Vector2.new(at[1], at[2]), Vector2.new(at[3], at[4])
				d.MouseEnter:Fire()
				Mock.step(1.2)
				screens[shot] = write.gui(gui:FindFirstChild("Root"))
				d.MouseLeave:Fire()
				Mock.step(0.6)
				return
			end
		end
		error("nothing on the play screen is called " .. name)
	end
	Mock.step(4)
	tip("tip-menu", "Side_book", { 118, 315, 92, 92 })
	tip("tip-coins", "Coins", { 1032, 16, 230, 60 })
	tip("tip-core", "CoreLegendary", { 1100, 151, 91, 26 })
	tip("tip-boost", "Boost_power", { 858, 250, 150, 42 })
	tip("tip-weapon", "Slot_saw", { 570, 636, 66, 66 })
	tip("tip-toy", "Ticket", { 330, 14, 625, 96 }, "ToyHealth")
	-- the guide card with its drawer open
	local function openGuide(name: string)
		for _, d in gui:GetDescendants() do
			if d.Name == "Card" and d.Parent.Name == "Next" then
				d.Activated:Fire()
				Mock.step(1)
				screens[name] = write.gui(gui:FindFirstChild("Root"))
				d.Activated:Fire()
				Mock.step(1)
			end
		end
	end
	openGuide("guide")
	-- the claw's path window, skipping two rarities
	local path = table.clone(state)
	path.tier, path.clawStage, path.coins = 2, 1, 40000
	Hud.setState(path)
	Hud.open("clawpath")
	Mock.step(0.8)
	for _, d in gui:GetDescendants() do
		if d.Name == "Step11" then
			d.Activated:Fire()
		end
	end
	Mock.step(0.8)
	screens.clawpath = write.gui(gui:FindFirstChild("Root"))
	Hud.closePanel()
	-- the upgrade card beside a machine, one step from a new rarity, and the card that follows it
	local Card = screen("UpgradeCard")
	local function upgradeCard(name: string, subject: string?, with: { [string]: any }?)
		local part = Mock.Instance.new("Part", Mock.workspace)
		local prompt = Mock.Instance.new("ProximityPrompt", part)
		prompt:SetAttribute("UpgradeCard", subject or "claw")
		prompt.Enabled = true
		-- the card picks the machine nearest the character
		local player = Mock.game:GetService("Players").LocalPlayer
		if not player.Character then
			local character = Mock.Instance.new("Model", Mock.workspace)
			Mock.Instance.new("Part", character).Name = "HumanoidRootPart"
			player.Character = character
		end
		local near = table.clone(state)
		near.tier, near.clawStage, near.coins = 3, 3, 16000
		for key, value in with or {} do
			near[key] = value
		end
		Hud.setState(near)
		Card.setState(near)
		Mock.game:GetService("ProximityPromptService").PromptShown:Fire(prompt)
		-- the card opens frame by frame in its update, so run it until it is fully open
		for _ = 1, 90 do
			Mock.step(1 / 60)
			Card.update(1 / 60)
		end
		screens[name] = write.gui(gui:FindFirstChild("Root"))
		-- on a computer it hangs in the world: laid in the middle of the screen here
		local hung = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("UpgradeCardGui")
		if hung then
			local node = write.gui(hung.UpgradeCard)
			node.children[#node.children].Position = { 0.5, 0, 0.5, 0 }
			table.insert(screens[name].children, node)
		end
		Mock.game:GetService("ProximityPromptService").PromptHidden:Fire(prompt)
		-- and shut again, or a half closed card stays on every later screen
		for _ = 1, 30 do
			Mock.step(1 / 60)
			Card.update(1 / 60)
		end
		part:Destroy()
	end
	Card.init(function() end)
	upgradeCard("upgradecard")
	upgradeCard("upgradecard-short", nil, { tier = 5, clawStage = 2, coins = 68852 })
	upgradeCard("upgradecard-top", nil, { tier = 7, clawStage = 3 })
	upgradeCard("upgradecard-gear", "gear:magnet", { coins = 3000 })
	upgradeCard("upgradecard-dice", "gear:dice", { coins = 3000 })
	upgradeCard("upgradecard-bag", "gear:bag", { coins = 10 })
	Mock.lastInput = require("@lune/roblox").Enum.UserInputType.Gamepad1
	upgradeCard("upgradecard-gamepad", "gear:magnet", { coins = 3000 })
	Mock.lastInput = nil
	Hud.open("upgraded", { tab = "claw", item = "3 3 4" })
	Mock.step(0.8)
	screens.upgraded = write.gui(gui:FindFirstChild("Root"))
	Hud.closePanel()
	-- the rebirth console: first run half way, and a later one that is ready
	local run = table.clone(state)
	run.rebirths, run.run, run.stars, run.tree, run.vault, run.tier = 0, 8240000, 0, {}, 0, 5
	Hud.setState(run)
	Hud.open("rebirth")
	Mock.step(0.8)
	screens["rebirth-first"] = write.gui(gui:FindFirstChild("Root"))
	Hud.closePanel()
	local ready = table.clone(run)
	ready.rebirths, ready.run, ready.stars, ready.vault, ready.tier = 2, 41500000, 4, 6, 7
	Hud.setState(ready)
	Hud.open("rebirth")
	Mock.step(0.8)
	screens["rebirth-ready"] = write.gui(gui:FindFirstChild("Root"))
	Hud.closePanel()
	local goal = table.clone(ready)
	goal.run = 2.4e9
	Hud.setState(goal)
	Hud.open("rebirth")
	Mock.step(0.8)
	screens["rebirth-go"] = write.gui(gui:FindFirstChild("Root"))
	Hud.closePanel()
	Hud.setState(state)
	-- Toy Drop's and the Toy Cannon's menu, odds and board's window
	local function openDrops(ending: string)
		for _, name in { "drop", "droppath", "cannon", "cannonpath" } do
			if string.find(name, "cannon") then
				local late = table.clone(state) -- the cannon needs a later claw machine
				late.tier, late.cannonTier, late.cannonStage = 7, 6, 1
				Hud.setState(late)
			end
			Hud.open(name)
			Mock.step(0.8)
			screens[name .. ending] = write.gui(gui:FindFirstChild("Root"))
			if name == "drop" or name == "cannon" then
				for _, d in gui:GetDescendants() do
					if d.ClassName == "TextLabel" and d.Text == "ODDS" and d.Parent.Parent:IsA("TextButton") then
						d.Parent.Parent.Activated:Fire()
					end
				end
				Mock.step(0.5)
				screens[name .. "-odds" .. ending] = write.gui(gui:FindFirstChild("Root"))
			end
			Hud.closePanel()
			Hud.setState(state)
		end
	end
	openDrops("")
	Hud.open("shop")
	Hud.toast("Your bag is full.", "warn")
	Mock.step(0.8)
	screens["hud-window"] = write.gui(gui:FindFirstChild("Root"))
	Hud.closePanel()
	Mock.step(4)
	-- a tablet: the same pixels, but touch
	local input = Mock.game:GetService("UserInputService")
	rawget(input, "_props").TouchEnabled = true
	local camera = Mock.workspace.CurrentCamera
	camera.ViewportSize = require("@lune/roblox").Vector2.new(1024, 768)
	-- the layout is only rebuilt by a settings change or a change of kind
	camera.ViewportSize = require("@lune/roblox").Vector2.new(844, 390)
	Hud.resize()
	camera.ViewportSize = require("@lune/roblox").Vector2.new(1024, 768)
	Hud.resize()
	Hud.setState(state)
	Hud.setTool(Tools.List[1])
	Mock.step(0.8)
	screens["hud-tablet"] = write.gui(gui:FindFirstChild("Root"))
	rawget(input, "_props").TouchEnabled = false
	Hud.banner({ kind = "sold", amount = 4366, sub = "coins for your parts" })
	Mock.step(0.8)
	screens.banner = write.gui(gui:FindFirstChild("Root"))
	Mock.step(4)
	-- the camera is a phone from here on
	rawget(input, "_props").TouchEnabled = true
	camera.ViewportSize = require("@lune/roblox").Vector2.new(844, 390)
	Hud.resize()
	Hud.setState(state)
	Hud.setTool(Tools.List[9])
	Mock.step(0.8)
	Hud.setState(path)
	Hud.open("clawpath")
	Mock.step(0.8)
	screens["clawpath-phone"] = write.gui(gui:FindFirstChild("Root"))
	Hud.closePanel()
	upgradeCard("upgradecard-phone")
	upgradeCard("upgradecard-short-phone", nil, { tier = 5, clawStage = 2, coins = 68852 })
	upgradeCard("upgradecard-top-phone", nil, { tier = 7, clawStage = 3 })
	upgradeCard("upgradecard-gear-phone", "gear:magnet", { coins = 3000 })
	upgradeCard("upgradecard-dice-phone", "gear:dice", { coins = 3000 })
	upgradeCard("upgradecard-bag-phone", "gear:bag", { coins = 10 })
	Hud.open("upgraded", { tab = "claw", item = "3 3 4" })
	Mock.step(0.8)
	screens["upgraded-phone"] = write.gui(gui:FindFirstChild("Root"))
	Hud.closePanel()
	Hud.setState(ready)
	Hud.open("rebirth")
	Mock.step(0.8)
	screens["rebirth-phone"] = write.gui(gui:FindFirstChild("Root"))
	Hud.closePanel()
	local goal = table.clone(ready)
	goal.run = 2.4e9
	Hud.setState(goal)
	Hud.open("rebirth")
	Mock.step(0.8)
	screens["rebirth-go-phone"] = write.gui(gui:FindFirstChild("Root"))
	Hud.closePanel()
	Hud.setState(state)
	openDrops("-phone")
	Mock.step(0.5)
	screens["hud-phone"] = write.gui(gui:FindFirstChild("Root"))
	openGuide("guide-phone")
	-- the health bar with everything on it: a trait, the smash meter and low health
	local Vector2 = require("@lune/roblox").Vector2
	local busy = table.clone(state)
	busy.toy = table.clone(state.toy)
	busy.toy.trait, busy.toy.size, busy.toy.left, busy.toy.power = "golden", "huge", 180, 1250
	busy.toy.core = 20
	Hud.setState(busy)
	Hud.meter(0.62)
	Mock.step(1)
	screens["hud-busy-phone"] = write.gui(gui:FindFirstChild("Root"))
	tip("tip-core-phone", "CoreLegendary", { 706, 128, 70, 20 })
	for _, view in { { "hud-busy", 1280, 720, false }, { "hud-tablet", 1024, 768, true } } do
		rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = view[4]
		-- the HUD is rebuilt going between phone and not, so go through a phone each time
		camera.ViewportSize = Vector2.new(844, 390)
		Hud.resize()
		camera.ViewportSize = Vector2.new(view[2], view[3])
		Hud.resize()
		Hud.setState(busy)
		Hud.setTool(Tools.List[1])
		Hud.meter(0.62)
		Mock.step(4)
		screens[view[1]] = write.gui(gui:FindFirstChild("Root"))
	end
	-- the two counters at their fullest: long numbers, a full bag and the change on the coins
	for _, view in { { "hud-counters-phone", 844, 390, true }, { "hud-counters", 1280, 720, false } } do
		rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = view[4]
		camera.ViewportSize = if view[4] then Vector2.new(1280, 720) else Vector2.new(844, 390)
		Hud.resize()
		camera.ViewportSize = Vector2.new(view[2], view[3])
		Hud.resize()
		local rich = table.clone(busy)
		rich.coins, rich.capacity, rich.bagVoxels, rich.bagValue = 901494701, 3300, 3300, 540500
		Hud.setState(rich)
		Mock.step(2)
		local after = table.clone(rich)
		after.coins, after.bagVoxels = rich.coins + 1250000, 3300
		Hud.setState(after)
		Mock.step(0.8)
		screens[view[1]] = write.gui(gui:FindFirstChild("Root"))
	end
	-- helping in somebody's Arcade: their toy, the team, and the end of it
	for _, view in { { "hud-coop-phone", 844, 390, true }, { "hud-coop", 1280, 720, false } } do
		rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = view[4]
		camera.ViewportSize = if view[4] then Vector2.new(1280, 720) else Vector2.new(844, 390)
		Hud.resize()
		camera.ViewportSize = Vector2.new(view[2], view[3])
		Hud.resize()
		Hud.setState(state)
		screen("Coop").set({ team = 3, host = 7, name = "MiaBuilds", allowed = true, pad = state.pad, toy = busy.toy })
		Hud.coop()
		Hud.meter(0.62)
		Mock.step(4)
		Hud.toast("Help smash MiaBuilds's toy and keep your own share of the parts!", "good", { kind = "coop" })
		Mock.step(1)
		screens[view[1]] = write.gui(gui:FindFirstChild("Root"))
		Mock.step(5)
		Hud.smashed({ sub = "Grab the Core! With MiaBuilds 38%, LeoTheGreat 12% and 2 more", core = true })
		Mock.step(1)
		screens[view[1] .. "-end"] = write.gui(gui:FindFirstChild("Root"))
		Mock.step(5)
		screen("Coop").set({ team = 0 })
	end
	-- the hotbar's second page, with a tool from it in hand
	rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = false
	camera.ViewportSize = Vector2.new(844, 390)
	Hud.resize()
	camera.ViewportSize = Vector2.new(1280, 720)
	Hud.resize()
	Hud.setState(state)
	Hud.setTool(Tools.List[12])
	Mock.step(2)
	screens["hud-page2"] = write.gui(gui:FindFirstChild("Root"))

	-- the busiest moment of a smash: the toy's bar and meter, the guide card, a find, a banner, the hit numbers
	-- over the toy, parts flying into the bag and the small deal card
	do
		local Vector2, lib = require("@lune/roblox").Vector2, require("@lune/roblox")
		local Impact, Gains, DealPopup = screen("Impact"), screen("Gains"), screen("DealPopup")
		local camera = Mock.workspace.CurrentCamera
		for _, view in { { "smash", 1280, 720 }, { "smash-phone", 844, 390 } } do
			local phone = view[3] < 500
			local input = rawget(Mock.game:GetService("UserInputService"), "_props")
			input.TouchEnabled, input.KeyboardEnabled = phone, not phone
			camera.ViewportSize = if phone then Vector2.new(1280, 720) else Vector2.new(844, 390)
			Hud.resize()
			camera.ViewportSize = Vector2.new(view[2], view[3])
			Hud.resize()
			local s = table.clone(state)
			s.toy = table.clone(state.toy)
			s.toy.rarity, s.toy.power, s.toy.left = "Divine", 1300000, 670
			Hud.closePanel()
			Hud.setState(s)
			Hud.setTool(Tools.List[1])
			Hud.meter(0)
			Mock.step(4)
			Gains.leave(190, 27900000)
			Gains.land(190, 27900000)
			local parent, compact, slot = Hud.dealSlot()
			Hud.dealing(true)
			DealPopup.small(parent, compact, slot, s, 1700000000, { id = "first_warmup", title = "WARMED UP?", line = "Double sales, once per player." },
				{ buy = function() end, no = function() end, more = function() end })
			Hud.toast("New in your book: Boba Axolotl", "good")
			Mock.step(0.9)
			Impact.hit(Tools.List[2], { position = require("@lune/roblox").Vector3.new(0, 3, 0.5), color = require("@lune/roblox").Color3.new(1, 0, 0), count = 40, share = 0.087, worth = 17900000, big = true })
			for _ = 1, 24 do
				Mock.step(1 / 60)
				Impact.update(1 / 60)
			end
			local shot = write.gui(gui:FindFirstChild("Root"))
			for _, number in Impact.shown() do
				local node = write.gui(number.body)
				node.AnchorPoint, node.Position, node.Size = { 0.5, 0.5 }, { 0.5, 30, 0.5, -10 }, { 0, 420, 0, 420 }
				local list = {}
				for _, child in shot.children do
					table.insert(list, child)
				end
				table.insert(list, node)
				shot.children = list
			end
			screens[view[1]] = shot
			Hud.dealing(false)
		local note = gui:FindFirstChild("SmallDeal", true)
		if note then
			note:Destroy()
		end
		Mock.step(8)
		Hud.banner({ kind = "sold", amount = 27900000, sub = "coins for your parts" })
		Mock.step(1.6)
		screens[if phone then "smash-banner-phone" else "smash-banner"] = write.gui(gui:FindFirstChild("Root"))
			local shown = gui:FindFirstChild("SmallDeal", true)
			if shown then
				shown:Destroy()
			end
			Mock.step(8)
		end
	end
end
assert(Theme)

fs.writeFile(out, serde.encode("json", { images = images, screens = screens }))
