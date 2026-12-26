-- The ITEMS window: what the player has, built like UPGRADES. Toys, bags and tools on the left, a
-- tile for each, the chosen one in 3D on the podium (UpgradeStage.luau), and on the right what it
-- does and the button that uses it. Looking through the tiles turns one thing's voxels into the next.
-- A toy is on the pad or in the queue, never both: every toy has one tile, kept by its number
-- (server/ToyPad), and picking another one swaps the two.
-- It only draws the server's state; buttons send requests. The state changes many times a second
-- while a worker sweeps, so everything is built once and then updated, or a press would be lost.
-- A new kind of item is one more entry in Inventory.Sections.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builds = require(Shared:WaitForChild("Builds"))
local Bags = require(Shared:WaitForChild("Bags"))
local BagPose = require(Shared:WaitForChild("Models"):WaitForChild("BagPose"))
local Economy = require(Shared:WaitForChild("Economy"))
local GearInfo = require(Shared:WaitForChild("GearInfo"))
local HitsLeft = require(Shared:WaitForChild("HitsLeft"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))
local Store = require(Shared:WaitForChild("Store"))
local Supplies = require(Shared:WaitForChild("Supplies"))
local TicketModels = require(Shared:WaitForChild("Models"):WaitForChild("TicketModels"))
local Tiers = require(Shared:WaitForChild("Tiers"))
local ToolModels = require(Shared:WaitForChild("Models"):WaitForChild("ToolModels"))
local Tools = require(Shared:WaitForChild("Tools"))
local Traits = require(Shared:WaitForChild("Traits"))
local Workspace = game:GetService("Workspace")
local UpgradeShow = require(Shared:WaitForChild("UpgradeShow"))

local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local BuyButton = require(script.Parent.BuyButton)
local DealCard = require(script.Parent.DealCard)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Particles = require(script.Parent.Particles)
local Prices = require(script.Parent.Prices)
local Rich = require(script.Parent.Rich)
local SectionWindow = require(script.Parent.SectionWindow)
local Tag = require(script.Parent.Tag)
local StatRow = require(script.Parent.StatRow)
local Theme = require(script.Parent.Theme)
local Tooltip = require(script.Parent.Tooltip)
local Tips = require(script.Parent.Tips)
local TooltipCard = require(script.Parent.TooltipCard)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local UpgradeStage = require(script.Parent.UpgradeStage)
local C = Theme.Colors

local Inventory = {}

-- `gain` is how it differs from the one in use, already written; `good` is its color. `unit` puts the
-- picture of coins, bag space or damage beside the number (Amount.luau).
type Row = { name: string, value: string, gain: string?, good: boolean?, unit: string? }
type Press = { label: string, face: string, icon: string?, act: () -> (), price: number?, afford: boolean? } -- with a price it is bought (BuyButton)
type Entry = {
	key: string, -- stays the same for as long as the player has it
	name: string,
	about: string,
	icon: string?, -- the tile's picture; a toy's tile shows the toy
	toy: { id: string, trait: string? }?,
	color: Color3, -- of its tile
	light: UpgradeStage.Light, -- of the podium
	note: string, -- under the picture on its tile
	noteUnit: string?, -- coins or bag space, when that is what the note counts
	mark: string?, -- an icon in the tile's corner
	used: boolean, -- on the pad, worn or in hand
	owned: boolean,
	status: string, -- under its name on the podium
	tags: { Tag.Spec },
	rows: { Row },
	look: string, -- changes when it looks different
	style: string, -- how its voxels fly (Shared/MorphStyles)
	parts: () -> { UpgradeShow.Part },
	word: string, -- spelled when it is put to use
	main: Press,
	extra: Press?,
	more: Press?, -- beside `extra`, when there are three things to do
}
type Section = {
	id: string,
	label: string,
	face: string,
	icon: string,
	places: ((any) -> number)?, -- how many tiles to show in all, the free ones empty
	list: (state: any, actions: Panels.Actions, redraw: () -> ()) -> { Entry },
}

local function nothing() end

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

local function rarityColor(rarity: string): Color3
	local info = Rarity.Info[rarity]
	return if info then rgb(info.trim) else C.edge
end

local function tierColor(tier: number): Color3
	return rgb(Tiers.get(tier).glow)
end

-- "1st", "2nd", "11th"
local function place(n: number): string
	local teen = n % 100 >= 11 and n % 100 <= 13
	return n .. (if teen then "th" else ({ "st", "nd", "rd" })[n % 10] or "th")
end

local function percent(share: number): string
	return `{math.floor(share * 1000 + 0.5) / 10}%`
end

local function times(value: number): string
	return `x{math.floor(value * 100 + 0.5) / 100}`
end

local function seconds(value: number): string
	return `{math.floor(value * 100 + 0.5) / 100}s`
end

local function studs(value: number): string
	return `{math.floor(value * 10 + 0.5) / 10} studs`
end

-- a value, and how it compares with the one in use; `less` when a smaller one is better
local function compare(name: string, value: number, now: number?, write: (number) -> string, unit: string?, less: boolean?): Row
	local row: Row = { name = name, value = write(value), unit = unit }
	if now then
		local gain = write(math.abs(value - now))
		if gain ~= write(0) then
			row.gain, row.good = (if value > now then "+" else "-") .. gain:gsub(" studs", ""), (value > now) ~= (less == true)
		end
	end
	return row
end

-- what everything sells for on top of its own value: the seller's upgrades, boosts and first wins
local function sellBonus(state: any): number
	return ((state.stats and state.stats.buyer) or 1) * (1 + (state.toyBonus or 0))
end

-- the three sections ---------------------------------------------------------------------

local function tierOf(toy: any): number
	return table.find(Rarity.All, toy.rarity) or 1
end

-- what a toy's Core pays at the counter: its trait and size, the grip it was won with and the bonuses
local function coreOf(state: any, toy: any): number
	local whole = Economy.toy(tierOf(toy)).value * (toy.mult or 1) * Traits.value(toy.trait, toy.size)
	local cracker = (state.stats and state.stats.core) or 1
	return whole * Economy.CoreShare * Economy.CoreBonus * cracker * sellBonus(state)
end

-- about what a toy still pays: the `share` of it that is left, and its Core, the last part to come off
local function worthOf(state: any, toy: any, share: number): number
	local whole = Economy.toy(tierOf(toy)).value * (toy.mult or 1) * Traits.value(toy.trait, toy.size)
	return math.floor(whole * (1 - Economy.CoreShare) * share * sellBonus(state) + coreOf(state, toy))
end

-- the share of a toy that is still there; the one on the pad is counted in voxels
local function shareOf(state: any, toy: any): number
	return if toy == state.toy then toy.left / toy.total else toy.left
end

-- the bag space the rest of a toy takes
local function bulkOf(toy: any, share: number): number
	return Economy.toy(tierOf(toy)).voxels * (if toy.size == "colossal" then Economy.ColossalBulk else 1) * share
end

-- a toy standing on the podium, made once for each look
local toyParts: { [string]: { UpgradeShow.Part } } = {}
local function partsOfToy(id: string, trait: string?): { UpgradeShow.Part }
	local key = `{id}:{trait or ""}`
	if not toyParts[key] then
		local model = ToyPreview.template(id, trait)
		if not model then
			return {}
		end
		toyParts[key] = UpgradeShow.fit(UpgradeShow.fromModel(model))
	end
	return toyParts[key]
end

local function toyEntries(state: any, actions: Panels.Actions): { Entry }
	if state.toy and state.toy.keeper then -- a Keeper is chosen in UPGRADES; here are the toys that were won
		state = table.clone(state)
		state.toy = nil
	end
	local out: { Entry } = {}
	local inHand = Tools.get(actions.held())
	-- hits with the weapon in hand; a queued toy is counted as if it stood on the pad
	local function hitsFor(toy: any, line: number): number?
		if line == 0 then
			return HitsLeft.count(state, inHand)
		elseif not toy.total then
			return nil
		end
		local there = table.clone(state)
		there.toy = { power = toy.power, total = toy.total, left = toy.total * toy.left, core = 0 }
		return HitsLeft.count(there, inHand)
	end
	-- `line` is its place in the queue, 0 on the pad
	local function add(toy: any, share: number, line: number)
		local special = Traits.color(toy.trait, toy.size)
		local rarity = rarityColor(toy.rarity)
		local worth = worthOf(state, toy, share)
		local used = line == 0
		local tags = { Tag.rarity(toy.rarity) }
		for _, spec in { Tag.trait(toy.trait) or false, Tag.size(toy.size) or false } :: { any } do
			if spec then
				spec.value = nil
				table.insert(tags, spec)
			end
		end
		local tier = tierOf(toy)
		local pad = if used then nil else state.toy
		local rows: { Row } = {
			compare("Worth about", worth, pad and worthOf(state, pad, shareOf(state, pad)), Ui.number, "coins"),
			compare("Its Core", math.floor(coreOf(state, toy)), pad and math.floor(coreOf(state, pad)), Ui.number, "coins"),
		}
		local hits = hitsFor(toy, line)
		if hits then
			table.insert(rows, { name = "Hits to smash", value = `about {Ui.number(hits)}` })
		end
		if toy.power then
			table.insert(rows, compare("Toughness", toy.power, pad and pad.power, Ui.number, nil, true))
		end
		table.insert(rows, { name = "Left to smash", value = if share >= 0.999 then "All of it" else `{math.max(1, math.round(share * 100))}%` })
		table.insert(rows, { name = "Bag space", value = Ui.number(math.ceil(bulkOf(toy, share))), unit = "bag" })
		for _, special in { Traits.get(toy.trait) or false, Traits.size(toy.size) or false } :: { any } do
			if special then
				table.insert(rows, { name = `{special.name} value`, value = times(special.value) })
				table.insert(rows, { name = `{special.name} odds`, value = Pool.oneIn(1 / special.oneIn) })
			end
		end
		table.insert(rows, { name = "Grip bonus", value = times(toy.mult or 1) })
		table.insert(rows, { name = "Ticket chance", value = percent(Economy.Tickets.chance[math.min(tier, #Economy.Tickets.chance)]) })
		table.insert(rows, { name = "Sell bonus", value = `+{percent((Economy.ToyBonus :: any)[toy.rarity] or 0)}` })
		table.insert(rows, { name = "Times won", value = Ui.number((state.won and state.won[toy.id]) or 0) })
		table.insert(out, {
			key = `toy{toy.number}`, name = Traits.title(toy.name, toy.trait, toy.size),
			about = if used then "This is the toy you are smashing."
				else "Put it on the pad and the toy there takes its place in line.",
			toy = { id = toy.id, trait = toy.trait }, color = if special then rgb(special) else rarity, light = if special then rgb(special) else rarity,
			note = if used then "ON PAD" else place(line), used = used, owned = true,
			status = if used then "ON THE PAD" else `{string.upper(place(line))} IN LINE`, tags = tags, rows = rows,
			look = `{toy.id}:{toy.trait or ""}`, style = "swirl", word = "ON PAD",
			parts = function()
				return partsOfToy(toy.id, toy.trait)
			end,
			main = if used then { label = "SMASH IT", face = "lime", icon = "hammer", act = actions.close }
				else { label = "PUT ON PAD", face = "cyan", icon = "up", act = function()
					actions.send("placeToy", toy.number)
				end },
		})
	end
	if state.toy then
		add(state.toy, shareOf(state, state.toy), 0)
	end
	for i, record in state.stash do
		add(record, record.left, i)
	end
	-- a trophy on the one that pays the most, once there is a choice
	local best, most = nil :: Entry?, 0
	for i, entry in out do
		local toy = if state.toy then (if i == 1 then state.toy else state.stash[i - 1]) else state.stash[i]
		local worth = worthOf(state, toy, shareOf(state, toy))
		if worth > most then
			best, most = entry, worth
		end
	end
	if best and #out > 1 then
		best.mark = "trophy"
	end
	return out
end

-- where a bag that coins do not buy comes from, and the button that leads there
local SPECIAL = {
	vip = { from = "VIP Smasher", label = "GET VIP", face = "yellow", icon = "trophy", window = "shop", tab = "passes" },
	member = { from = "Premium or Roblox Plus", label = "MEMBERS ONLY", face = "cyan", icon = "gem", window = "rewards", tab = "premium" },
	pass = { from = "Its own game pass", label = "SEE IN SHOP", face = "violet", icon = "shop", window = "shop", tab = "passes" },
}

local function bagEntries(state: any, actions: Panels.Actions): { Entry }
	local out: { Entry } = {}
	local worn = Bags.get(state.bag)
	local magnet = (state.stats and state.stats.magnet) or 1
	if state.store then
		magnet *= Store.perk("reach", state.store.passes, state.store.boosts)
	end
	-- the rarest toys this player can win, to measure a bag with
	local best = Economy.ToyTiers[state.tier or 1]
	local function holds(bag: any): number
		if bag.from then
			return state.special[bag.id].room -- the server's word: it goes by the biggest bag bought
		end
		return Rules.lifted(state, "bag", bag.capacity)
	end
	local function load(bag: any): number
		return math.floor(holds(bag) / best.voxels * best.value * sellBonus(state))
	end
	local function room(value: number): string -- also of a difference, when one of the two never fills
		return if value >= Economy.SpecialBags.endless / 2 then "No limit" else Ui.number(value)
	end
	for _, bag in Bags.All do
		local i, get = bag.index, if bag.from then SPECIAL[bag.from] else nil
		if get and not (state.special and state.special[bag.id]) then
			continue
		end
		local used, owned = i == state.bag, if get then state.special[bag.id].owned else i <= state.bags
		-- a bag whose pass is not for sale yet is not shown to anyone who lacks it
		if bag.pass and not owned then
			Prices.load("items", function() end) -- asks Roblox what is on sale, once per visit
			if DealCard.status(Store.get(bag.pass) :: any, { now = os.time(), store = state.store } :: any) ~= "ok" then
				continue
			end
		end
		local main: Press
		if used then
			main = { label = "WEARING", face = "grey", icon = "check", act = function()
				actions.warn("You are already wearing that bag.", { bag = i })
			end }
		elseif owned and holds(bag) < state.bagVoxels then
			main = { label = "SELL FIRST", face = "grey", icon = "lock", act = function()
				actions.warn("That bag is too small for what you carry. Sell first.", { kind = "bagFull", bag = i })
			end }
		elseif owned then
			main = { label = "WEAR", face = "cyan", icon = "bag", act = function()
				actions.send("equipBag", i)
			end }
		elseif get then
			main = { label = get.label, face = get.face, icon = get.icon, act = function()
				actions.open(get.window, { tab = get.tab })
			end }
		elseif i > state.bags + 1 then
			main = { label = "LOCKED", face = "grey", icon = "lock", act = function()
				actions.warn("Buy the bags before it first.", { kind = "locked" })
			end }
		else
			local can = state.coins >= bag.cost
			main = { label = "BUY BAG", face = if can then "lime" else "grey", price = bag.cost, afford = can, act = function()
				if can then
					actions.send("buy", "bag")
				else
					actions.warn("You still need", { kind = "broke", amount = math.ceil(bag.cost - state.coins) })
				end
			end }
		end
		local other = if used then nil else worn
		-- a bag without a limit cannot be counted against another
		local counted = if other and not (bag.endless or other.endless) then other else nil
		local rows = {
			compare("Holds", holds(bag), counted and holds(counted), room, "bag"),
			compare("Room left", math.max(0, holds(bag) - math.ceil(state.bagVoxels - 1e-6)),
				counted and math.max(0, holds(counted) - math.ceil(state.bagVoxels - 1e-6)), room, "bag"),
			compare("Full load", load(bag), counted and load(counted), function(value)
				return if bag.endless then "No limit" else Ui.number(value)
			end, "coins"),
			compare(`{best.rarity} toys it fits`, math.floor(holds(bag) / best.voxels * 10) / 10, counted and math.floor(holds(counted) / best.voxels * 10) / 10, function(value)
				return if bag.endless then "No limit" else tostring(math.round(value * 10) / 10)
			end),
			compare("Reach", bag.reach, other and other.reach, studs),
			compare("With magnet", bag.reach * magnet, other and other.reach * magnet, studs),
		}
		if used then
			table.insert(rows, 2, { name = "In it now", value = Ui.number(math.floor(state.bagVoxels + 1e-6)), unit = "bag" })
		elseif get and not owned then
			table.insert(rows, 1, { name = "Comes with", value = get.from })
		elseif not owned then
			table.insert(rows, 1, { name = "Price", value = Ui.number(bag.cost), unit = "coins" })
		end
		table.insert(rows, { name = "Bag", value = if get then "Special" else `{i} of {#Bags.List}` })
		local color = rgb(bag.color)
		table.insert(out, {
			key = bag.id, name = bag.name, about = bag.about, icon = Icons.bag(i), color = color, light = GearInfo.tier("bag", i - 1),
			note = if used then "WORN" else room(holds(bag)), noteUnit = if used then nil else "bag", mark = if owned then nil else "lock", used = used, owned = owned,
			status = if used then "WEARING IT" elseif owned then "YOURS" else "NOT YOURS YET", tags = {}, rows = rows,
			look = bag.id, style = "bag", word = "WORN",
			parts = function()
				return GearInfo.parts("bag", i - 1)
			end,
			main = main,
		})
	end
	return out
end

-- how each cut (Tools.luau) breaks a toy, in a few words; tools without a cut go by their id
local CUTS: { [string]: string } = {
	pair = "Two bites", tunnel = "A deep tunnel", scatter = "Bits all over", crush = "The top, crushed", nibble = "Small nibbles",
	bat = "A wide bite", saw = "A thin slice", zapper = "A tall column", layer = "A flat slice", burrow = "A hole, inside out",
}

local function toolEntries(state: any, actions: Panels.Actions, redraw: () -> ()): { Entry }
	local out: { Entry } = {}
	local max = #Economy.Weapon.cost
	local inHand = Tools.get(actions.held())
	-- a weapon that is not owned yet arrives at the start of the best one's tier
	local function levelOf(tool: any): number
		local level = Rules.toolLevel(state, tool.id)
		return if Panels.owns(state, tool) then level else math.max(level, Tiers.start(Tiers.of(Rules.bestLevel(state), max), max))
	end
	-- its numbers at that level: one hit, one use (all its bites), seconds between uses, and damage a second
	local function measure(tool: any): any
		local level = levelOf(tool)
		local double, left = Rules.toolPerk(Economy, tool, level)
		local hit = Rules.toolDamage(Economy, tool, level) * Rules.harder(state)
		local use, wait = hit * (tool.bites or 1), math.max(tool.interval, tool.cooldown * left)
		return { hit = hit, use = use, double = double, wait = wait, rate = use / wait }
	end
	local function add(tool: any, owned: boolean)
		local used = owned and inHand ~= nil and inHand.id == tool.id
		local level = levelOf(tool)
		local tier = Tiers.of(level, max)
		local other = if used then nil else inHand
		local my, its = measure(tool), if other then measure(other) else nil
		local rows = { compare("Damage", my.hit, its and its.hit, Ui.number, "damage") }
		if tool.bites then
			table.insert(rows, compare(`All {tool.bites} bites`, my.use, its and its.use, Ui.number, "damage"))
		end
		table.insert(rows, compare("Per second", my.rate, its and its.rate, Ui.number, "damage"))
		local hits = HitsLeft.count(state, tool)
		if hits and owned then
			table.insert(rows, { name = "Hits for this toy", value = `about {Ui.number(hits)}` })
		end
		if tool.cooldown > 0 then
			table.insert(rows, compare("Recharge", my.wait, if other and other.cooldown > 0 then its.wait else nil, seconds, nil, true))
		else
			table.insert(rows, compare("Double hits", my.double, if other and other.cooldown == 0 then its.double else nil, percent))
			table.insert(rows, compare("Speed", tool.interval, if other and other.cooldown == 0 then other.interval else nil, seconds, nil, true))
		end
		table.insert(rows, compare("Works from", tool.reach, other and other.reach, studs))
		if tool.delay > 0 then
			table.insert(rows, { name = "Lands after", value = seconds(tool.delay) })
		end
		table.insert(rows, { name = "Breaks off", value = CUTS[tool.cut or tool.id] or "A round bite" })
		if tool.blast or tool.pull then
			table.insert(rows, { name = "Special", value = if tool.pull then "Tosses parts to you" else "Blast wave" })
		end
		if owned then
			table.insert(rows, 2, { name = "Level", value = `{level} of {max}` })
			local cost, goal = Rules.weaponCost(state, Economy, level), Tiers.next(level, max)
			if cost then
				table.insert(rows, { name = "Next level", value = Ui.number(cost), unit = "coins" })
			end
			if goal then
				table.insert(rows, { name = `{Tiers.get(tier + 1).name} tier`, value = `at level {goal}` })
				table.insert(rows, { name = "It adds", value = if tool.cooldown > 0 then `{percent(Economy.Weapon.recharge)} less recharge` else `+{percent(Economy.Weapon.bigHit)} double hits` })
			end
		else
			table.insert(rows, 1, { name = "Price", value = Ui.number(tool.cost), unit = "coins" })
			table.insert(rows, { name = "Starts at level", value = `{level} of {max}` })
		end
		local function upgrades()
			actions.open("upgrades", { tab = "tools", item = tool.id })
		end
		local away = owned and not used and state.resting ~= nil and state.resting[tool.id] == true -- off the hotbar
		table.insert(out, {
			key = tool.id, name = tool.name, about = tool.about, icon = tool.id, color = if owned then tierColor(tier) else C.edge, light = tier,
			note = if used then "IN HAND" elseif away then "PUT AWAY" elseif owned then `LV {level}` else Ui.short(tool.cost), noteUnit = if owned then nil else "coins", mark = if owned then nil else "lock", used = used, owned = owned,
			status = if used then "IN YOUR HAND" elseif away then "TOO WEAK FOR THE HOTBAR" elseif owned then `{Tiers.get(tier).name}  LV {level}/{max}` else "NOT YOURS YET", tags = {}, rows = rows,
			look = `{tool.id}{tier}`, style = "weapon", word = "IN HAND",
			parts = function()
				return UpgradeShow.fit(UpgradeShow.fromSpecs(ToolModels.dressed(tool.id, tier)))
			end,
			main = if used then { label = "IN HAND", face = "grey", icon = "check", act = nothing }
				elseif owned then { label = "EQUIP", face = "cyan", icon = tool.id, act = function()
					actions.equip(tool.id)
					redraw()
				end }
				else { label = "SEE IN UPGRADES", face = "yellow", icon = "up", act = upgrades },
			extra = if owned then { label = "LEVEL IT UP", face = "yellow", act = upgrades } else nil,
		})
	end
	-- the ones owned first, then what is left to buy
	for _, mine in { true, false } do
		for _, tool in Tools.List do
			if Panels.owns(state, tool) == mine then
				add(tool, mine)
			end
		end
	end
	return out
end

-- Supplies are what the machines and the Worker Chute take: how many you have, what one does, and the
-- shelf they are bought from with coins (shared/Supplies). ODDS shows the chances before a coin is spent.
local SUPPLY = {
	ticket = { model = "claw", color = rgb({ 255, 92, 190 }), about = "One free go at your newest claw machine, used when you press PLAY.", window = "machine" },
	capsule = { model = "capsule", color = rgb({ 255, 176, 64 }), about = "One drop on Toy Drop, the peg board beside the claw.", window = "drop" },
	fuse = { model = "fuse", color = rgb({ 235, 64, 84 }), about = "One round of the Toy Cannon.", window = "cannon" },
	worker = { model = "worker", color = rgb({ 80, 232, 255 }), about = "One ride down the Worker Chute for a new worker.", window = "chute" },
}

local function clock(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function alsoFrom(state: any, id: string): string
	if id == "ticket" then
		local every = (state.ticketEvery or Economy.Tickets.every) / 60
		return `every {math.floor(every * 10 + 0.5) / 10} min`
	end
	return if id == "capsule" then `every {Economy.Drop.every} toys` elseif id == "fuse" then "a frenzy" else "Cores"
end

local function supplyEntries(state: any, actions: Panels.Actions): { Entry }
	local out: { Entry } = {}
	local now = Workspace:GetServerTimeNow()
	local restricted = state.store ~= nil and state.store.restricted == true
	local spend = Supplies.spendable(state, restricted)
	for _, item in Supplies.List do
		local look = SUPPLY[item.id]
		local held = Supplies.held(state, item.id)
		local open = Supplies.open(state, item.id)
		local why = Supplies.blocked(state, item.id, now, spend)
		local left = Supplies.left(state, item.id, now)
		local price = Supplies.price(state, item.id)

		local rows: { Row } = { { name = "You have", value = `{Ui.number(held)} of {Supplies.hold(item.id)}` } }
		if open then
			table.insert(rows, { name = "On the shelf", value = if left > 0 then `{left} left` else "SOLD OUT" })
			table.insert(rows, { name = "Refills in", value = clock(Supplies.refillIn(now)) })
		end
		table.insert(rows, { name = "Also from", value = alsoFrom(state, item.id) })
		if restricted and (state.paidCoins or 0) > 0 then
			table.insert(rows, { name = "Buy with", value = "earned coins" })
		end

		local function missing()
			actions.warn(item.missing .. " first.", { kind = "locked" })
		end
		-- looked at again when pressed: the shelf may have turned over since this was drawn
		local function buy()
			local at = Workspace:GetServerTimeNow()
			local blocked = Supplies.blocked(state, item.id, at, Supplies.spendable(state, restricted))
			if not blocked then
				actions.send("buySupply", item.id)
			elseif blocked == "coins" and state.coins < Supplies.price(state, item.id) then
				actions.warn("You still need", { kind = "broke", amount = math.ceil(Supplies.price(state, item.id) - state.coins) })
			elseif blocked == "coins" then
				actions.warn("Only coins you earned by playing work here.", { kind = "locked" })
			elseif blocked == "closed" then
				missing()
			elseif blocked == "full" then
				actions.warn("You have enough of those. Use some first.", { kind = "locked" })
			else
				actions.warn("Sold out. The shelf fills again soon.", { kind = "locked" })
			end
		end
		local main: Press
		if why == nil or why == "coins" then
			main = { label = "BUY 1", face = "lime", price = price, afford = why == nil, act = buy }
		else
			main = { label = if why == "closed" then "LOCKED" elseif why == "full" then "FULL" else "SOLD OUT", face = "grey",
				icon = if why == "soldOut" then "timer" else "lock", act = buy }
		end

		local odds: Press = { label = "ODDS", face = "violet", act = function()
			if open then
				actions.open(look.window, if item.id == "worker" then { tab = "odds", item = "" } else nil)
			else
				missing()
			end
		end }
		-- the claw is always there to play; the others once built
		local play: Press = { label = "PLAY", face = if open or item.id == "ticket" then "cyan" else "grey", act = function()
			if open or item.id == "ticket" then
				actions.open(look.window)
			else
				missing()
			end
		end }

		table.insert(out, {
			key = item.id, name = item.name, about = if open then look.about else `{item.missing} to use these.`, icon = item.icon,
			color = look.color, light = look.color, note = `x{Ui.number(held)}`, used = false, owned = held > 0,
			status = `YOU HAVE {Ui.number(held)}`, tags = {}, rows = rows, look = item.id, style = "swirl", word = "",
			parts = function()
				return UpgradeShow.fit(UpgradeShow.fromSpecs(TicketModels.List[look.model]()))
			end,
			main = main, extra = play, more = odds,
		})
	end
	return out
end

Inventory.Sections = {
	{ id = "toys", label = "TOYS", face = "cyan", icon = "toys", list = toyEntries, places = function(state)
		return (if state.toy and not state.toy.keeper then 1 else 0) + state.stashMax
	end },
	{ id = "bags", label = "BAGS", face = "orange", icon = "bag", list = bagEntries },
	{ id = "tools", label = "TOOLS", face = "lime", icon = "hammer", list = toolEntries },
	{ id = "supplies", label = "SUPPLIES", face = "yellow", icon = "ticket", list = supplyEntries },
} :: { Section }

-- the pieces of the window -------------------------------------------------------------------

-- the first few lines of what its page says; the picture of each is by its name, or by what it counts
local ROW_ICONS = { ["Its Core"] = "core", ["Hits to smash"] = "hammer", Toughness = "power", ["Left to smash"] = "heart", ["Grip bonus"] = "brace",
	["Ticket chance"] = "ticket", ["Sell bonus"] = "deal", ["Times won"] = "trophy", ["Full load"] = "coin", Bag = "level", Reach = "magnet", ["With magnet"] = "magnet",
	["Per second"] = "speed", Level = "level", ["Hits for this toy"] = "toys", Recharge = "timer", ["Double hits"] = "double", Speed = "speed", ["Room left"] = "bag",
	["Lands after"] = "timer", ["On the shelf"] = "bag", ["Refills in"] = "timer", ["Also from"] = "gift", ["Buy with"] = "coin", ["Breaks off"] = "scrap", Special = "star", ["Next level"] = "up", ["It adds"] = "plus", ["Starts at level"] = "level", ["Works from"] = "map" }
local UNIT_ICONS = { coins = "coin", bag = "bag", damage = "power" }
local TIP_ROWS = 5
local TIP_ROOM = 18 -- letters beside a row's name; a comparison that is too long is left to the page

local function iconOf(info: Row): string
	return ROW_ICONS[info.name] or UNIT_ICONS[info.unit or ""] or "info"
end

local function tipOf(entry: Entry): TooltipCard.Tip
	local rows: { TooltipCard.Row } = {}
	for i = 1, math.min(TIP_ROWS, #entry.rows) do
		local info = entry.rows[i]
		rows[i] = { icon = iconOf(info), name = info.name, value = info.value,
			gain = if info.gain and #info.value + #info.gain <= TIP_ROOM then info.gain else nil, good = info.good }
	end
	local rarity = if entry.toy and entry.tags[1] then table.find(Rarity.All, entry.tags[1].text) else nil
	return { title = entry.name, kicker = entry.status, icon = entry.icon, toy = entry.toy, color = entry.color,
		glow = rarity or 2, tags = entry.tags, text = if entry.toy then nil else entry.about, rows = rows }
end

local function newTile(entry: Entry, compact: boolean, parent: Instance, pick: () -> ()): (Entry, number, boolean) -> ()
	local holder = Ui.make("TextButton", { Name = "Card_" .. entry.key, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = parent })
	local body = Ui.box({ Name = "Body", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.text, Parent = holder }, 9)
	local shade = Theme.gradient(body, { C.card, C.card })
	local rim = Ui.rim(body, C.card)
	local art = if compact then 40 else 64
	local slot = Ui.clear({ Name = "Picture", Position = UDim2.new(0.5, -art / 2, 0, if compact then 4 else 5), Size = UDim2.fromOffset(art, art), Parent = body })
	local _row, setNote, note = Amount.new(body, { size = if compact then 13 else 17, align = Enum.HorizontalAlignment.Center, outline = 0.12,
		props = { Name = "Note", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -4 else -6),
			Size = UDim2.new(1, -8, 0, if compact then 15 else 20), ZIndex = 2 } })
	local corner = Ui.clear({ Name = "Mark", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 3, 0, -3),
		Size = UDim2.fromOffset(if compact then 20 else 28, if compact then 20 else 28), ZIndex = 3, Parent = body })
	Anim.button(holder, body)
	holder.Activated:Connect(function()
		Ui.onPress()
		pick()
	end)
	local shown, drawn, mark = "", "", ""
	local latest = entry
	Tooltip.attach(holder, function()
		return tipOf(latest)
	end)
	return function(now, order, on)
		latest = now
		holder.LayoutOrder = order
		setNote(now.note, now.noteUnit or "")
		if drawn ~= now.look then
			drawn = now.look
			slot:ClearAllChildren()
			if now.toy then
				ToyPreview.new(now.toy.id, slot, now.toy.trait).Size = UDim2.fromScale(1, 1)
			else
				Icons.new(now.icon :: string, art, slot)
			end
		end
		if mark ~= (now.mark or "") then
			mark = now.mark or ""
			corner:ClearAllChildren()
			if now.mark then
				Icons.new(now.mark, corner.Size.X.Offset, corner)
			end
		end
		local key = `{on}{now.used}{now.owned}{now.color:ToHex()}`
		if key == shown then
			return
		end
		shown = key
		rim(if on then C.text elseif now.used then C.green else now.color:Lerp(C.card, if now.owned then 0.25 else 0.7))
		shade.Color = ColorSequence.new(now.color:Lerp(C.card, if on then 0.4 elseif now.owned then 0.68 else 0.9), C.card)
		note.TextColor3 = if now.used then C.green elseif now.owned then C.text else C.muted
	end
end

-- the right side: what it does, compared with the one in use, and the buttons
local function newDetail(parent: Instance, compact: boolean, extras: boolean): (Entry) -> () -> ()
	local current: Entry
	local pad = if compact then 7 else 12
	local about = Ui.text({ Name = "About", Position = UDim2.fromOffset(pad, if compact then 4 else 10), Size = UDim2.new(1, -pad * 2, 0, if compact then 38 else 62),
		FontFace = Theme.Fonts.body, TextSize = if compact then 11 else 16, TextColor3 = C.soft, RichText = true, Text = "", Parent = parent })
	local small, big = if compact then 30 else 46, if compact then 44 else 64
	-- as many rows as the entry has, in a list that scrolls when they do not fit
	local top, height, gap = if compact then 44 else 76, if compact then 21 else 33, if compact then 2 else 3
	local bottom = pad + big + (if compact then 5 else 8) + (if extras then small + (if compact then 5 else 9) else 0)
	local list = Panels.scroller({ Name = "Stats", Position = UDim2.fromOffset(pad - 8, top - 8), Size = UDim2.new(1, -pad * 2 + 16, 1, -top - bottom + 8), Parent = parent })
	list.ScrollBarThickness = if compact then 3 else 5
	Ui.make("UIListLayout", { Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local rows: { StatRow.Line } = {}
	local function newRow(i: number): StatRow.Line
		return StatRow.new(list, { height = height, width = (if compact then 202 else 276) - pad * 2, color = C.edge, props = { Name = "Row" .. i, LayoutOrder = i } })
	end
	local extra = Ui.button({ parent = parent, face = "grey", text = "", glow = false, size = UDim2.new(1, -pad * 2, 0, small), anchor = Vector2.new(0, 1),
		position = UDim2.new(0, pad, 1, -pad), textSize = if compact then 14 else 20 }, function()
		if current.extra then
			current.extra.act()
		end
	end)
	extra.root.Name, extra.root.Visible = "Extra", extras
	local more = Ui.button({ parent = parent, face = "violet", text = "", glow = false, size = UDim2.new(0.5, -pad - 3, 0, small), anchor = Vector2.new(1, 1),
		position = UDim2.new(1, -pad, 1, -pad), textSize = if compact then 14 else 20 }, function()
		if current.more then
			current.more.act()
		end
	end)
	more.root.Name, more.root.Visible = "More", false
	local act = Ui.button({ parent = parent, face = "lime", text = "", icon = "up", size = UDim2.new(1, -pad * 2, 0, big), anchor = Vector2.new(0, 1),
		position = UDim2.new(0, pad, 1, -pad - (if extras then small + (if compact then 5 else 9) else 0)), textSize = if compact then 18 else 27 }, function()
		current.main.act()
	end)
	act.root.Name = "Act"
	-- the same place, for what costs coins
	local buy = BuyButton.new({ parent = parent, face = "lime", size = act.root.Size, anchor = act.root.AnchorPoint,
		position = act.root.Position, textSize = if compact then 18 else 27 }, function()
		current.main.act()
	end)
	buy.root.Name, buy.root.Visible = "Buy", false
	local shown = ""
	return function(entry)
		current = entry
		about.Text = Rich.marks(entry.about, C.green)
		for i = #rows + 1, #entry.rows do
			rows[i] = newRow(i)
		end
		for i, one in rows do
			local info = entry.rows[i]
			one.root.Visible = info ~= nil
			if info then
				one.write({ icon = iconOf(info), name = info.name, value = info.value, unit = info.unit, gain = info.gain, good = info.good == true })
			end
		end
		if shown ~= entry.key then -- another one starts at its first row again
			shown = entry.key
			list.CanvasPosition = Vector2.zero
		end
		local priced = entry.main.price ~= nil
		act.root.Visible, buy.root.Visible = not priced, priced
		local shows = if priced then buy else act
		shows.label.Text = entry.main.label
		shows.setFace(entry.main.face)
		if priced then
			buy.price(entry.main.price, entry.main.afford)
		elseif entry.main.icon then
			act.setIcon(entry.main.icon)
		end
		extra.root.Visible = entry.extra ~= nil
		if entry.extra then
			extra.label.Text = entry.extra.label
			extra.setFace(entry.extra.face)
		end
		extra.root.Size = if entry.more then UDim2.new(0.5, -pad - 3, 0, small) else UDim2.new(1, -pad * 2, 0, small)
		more.root.Visible = entry.more ~= nil
		if entry.more then
			more.label.Text = entry.more.label
			more.setFace(entry.more.face)
		end
		return function()
			Anim.punch(act.body, 1.12)
			Particles.screen("coins", act.root, UDim2.fromScale(0.5, 0.5), { scale = if compact then 0.7 else 1 })
		end
	end
end

-- "1 DIVINE, 2 RARE", the rarest first; empty while no Core is carried
local function coresCarried(state: any): string
	local names = {}
	for i = #Rarity.All, 1, -1 do
		local n = (state.bagCores or {})[Rarity.All[i]]
		if n and n > 0 then
			table.insert(names, `{n} {string.upper(Rarity.All[i])}`)
		end
	end
	return table.concat(names, ", ")
end

-- under the sections, always in view: how full the bag is and what it sells for
local function newFoot(foot: Frame, compact: boolean): (any) -> ()
	local plate, rim = Ui.card({ Name = "Backpack", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.dark, Parent = foot }, Theme.Faces.orange[1])
	Tooltip.attach(plate, Tips.bag, { side = "right", tap = true })
	local function line(y: number, height: number, size: number, color: Color3, font: Font): TextLabel
		return Ui.text({ Position = UDim2.fromOffset(6, y), Size = UDim2.new(1, -12, 0, height), FontFace = font, TextSize = size, TextColor3 = color,
			Text = "", Parent = plate })
	end
	local art = if compact then 28 else 64
	local picture = Ui.clear({ Name = "Picture", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(art, art),
		Position = if compact then UDim2.fromOffset(20, 20) else UDim2.new(0.5, 0, 0, 42), Parent = plate })
	local count = line(if compact then 6 else 78, 28, if compact then 14 else 24, C.text, Theme.Fonts.value)
	count.Name = "Count"
	if compact then
		count.Position, count.Size = UDim2.fromOffset(36, 6), UDim2.new(1, -40, 0, 28)
	end
	local _back, set = Ui.bar(plate, UDim2.fromOffset(10, if compact then 38 else 108), UDim2.new(1, -20, 0, if compact then 9 else 15), "cyan")
	local _row, setWorth = Amount.new(plate, { unit = "coins", size = if compact then 16 else 28, color = C.gold, align = Enum.HorizontalAlignment.Center,
		icon = if compact then 16 else 28, props = { Name = "Worth", Position = UDim2.fromOffset(6, if compact then 50 else 130),
			Size = UDim2.new(1, -12, 0, if compact then 20 else 34) } })
	local cores = line(if compact then 70 else 164, if compact then 22 else 34, if compact then 9 else 13, C.soft, Theme.Fonts.body)
	cores.Name = "Cores"
	if compact then -- two short lines in the little room there is: at its usual size the second is cut off
		cores.TextScaled, cores.TextWrapped = true, true
		Ui.make("UITextSizeConstraint", { MaxTextSize = 11, Parent = cores })
	end
	local worn = 0
	return function(state)
		local share = if state.endless then BagPose.endless(state.bagVoxels) else math.clamp(state.bagVoxels / state.capacity, 0, 1)
		local full = state.bagVoxels >= state.capacity
		rim(if full then C.red elseif share >= 0.8 and not state.endless then C.gold else Theme.Faces.orange[1])
		if worn ~= state.bag then
			worn = state.bag
			picture:ClearAllChildren()
			Icons.new(Icons.bag(state.bag), art, picture)
		end
		if full then
			Anim.breathe(picture, 1.1)
		else
			Anim.stop(picture)
		end
		count.Text = if state.endless then `{Ui.number(math.floor(state.bagVoxels + 1e-6))} PARTS` else `{math.floor(state.bagVoxels + 1e-6)}/{Ui.number(state.capacity)}`
		count.TextColor3 = if full then C.red else C.text
		set(share, if full then "red" elseif share >= 0.8 and not state.endless then "yellow" else "cyan")
		setWorth(Ui.number(math.floor(state.bagValue)))
		local carried = coresCarried(state)
		cores.Text = if full then "FULL! Sell at the counter." elseif carried ~= "" then `CORES: {carried}` else "Sell at the counter"
		cores.TextColor3 = if full then C.red elseif carried ~= "" then C.gold else C.soft
	end
end

local tab = "toys" -- remembered while the game runs
local chosen: { [string]: string } = {} -- the shown entry of each section, until the window closes

-- a section's tiles, stage and description; returns what to call with its new entries
local function newPage(section: Section, body: Frame, compact: boolean, actions: Panels.Actions, redraw: () -> ()): ({ Entry }, any) -> ()
	Panels.clear(body)
	local left, side, gap = if compact then 172 else 256, if compact then 202 else 276, if compact then 4 else 8
	local grid = Panels.scroller({ Name = "Cards", Size = UDim2.new(0, left, 1, 0), Parent = body })
	if compact then
		grid.ScrollBarThickness = 3
	end
	Ui.make("UIGridLayout", { CellSize = if compact then UDim2.fromOffset(72, 66) else UDim2.fromOffset(110, 98),
		CellPadding = UDim2.fromOffset(if compact then 8 else 12, if compact then 8 else 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	local stage = UpgradeStage.new(body, { position = UDim2.fromOffset(left + gap, 8), size = UDim2.new(1, -left - side - gap * 2 - 8, 1, -16) })
	local setRim = Ui.rim(stage.root, C.edge)
	local name = Ui.text({ Name = "Title", Position = UDim2.fromOffset(8, if compact then 6 else 16), Size = UDim2.new(1, -16, 0, if compact then 22 else 34),
		FontFace = Theme.Fonts.name, TextScaled = true, Text = "", ZIndex = 5, Parent = stage.root })
	Theme.outline(name, nil, 0.12)
	local status = Ui.text({ Name = "Rank", Position = UDim2.fromOffset(8, if compact then 27 else 50), Size = UDim2.new(1, -16, 0, if compact then 16 else 24),
		FontFace = Theme.Fonts.button, TextSize = if compact then 13 else 20, TextWrapped = false, Text = "", ZIndex = 5, Parent = stage.root })
	Theme.outline(status, nil, 0.12)
	-- a toy's rarity, trait and size, two rows of them when there are three
	local tags = Ui.clear({ Name = "Tags", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 6, 1, if compact then -8 else -14),
		Size = UDim2.new(1, -12, 0, if compact then 46 else 72), ZIndex = 5, Parent = stage.root })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Wraps = true, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, if compact then 6 else 10), Parent = tags })
	local card, setCard = Ui.card({ Name = "Detail", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 8),
		Size = UDim2.new(0, side, 1, -16), BackgroundColor3 = C.dark, Parent = body }, C.blue)
	local describe = newDetail(Ui.clear({ Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = card }), compact, section.id == "tools" or section.id == "supplies")
	-- instead of all that, while there is nothing to show
	local none = Ui.clear({ Name = "None", Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 6, Parent = stage.root })
	Ui.text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.new(1, -24, 0, if compact then 60 else 90), FontFace = Theme.Fonts.name,
		TextSize = if compact then 15 else 22, TextColor3 = C.cream, Text = "No toys waiting. Win one from your claw machine.", Parent = none })
	Ui.button({ parent = none, face = "cyan", text = "ODDS", icon = "claw", glow = false, size = UDim2.new(0.8, 0, 0, if compact then 42 else 60),
		anchor = Vector2.new(0.5, 1), position = UDim2.new(0.5, 0, 1, if compact then -12 else -24), textSize = if compact then 17 else 25 }, function()
		actions.open("machine")
	end)

	local tiles: { [string]: { draw: (Entry, number, boolean) -> (), root: GuiObject } } = {}
	local spaces: { Frame } = {}
	local shown: { key: string, look: string, used: boolean }? = nil
	local tagged = ""
	return function(entries, state)
		local pick = chosen[section.id]
		local current: Entry? = nil
		for _, entry in entries do
			if entry.key == pick then
				current = entry
			end
		end
		if not current then -- the first time, or it was smashed: the one in use
			for _, entry in entries do
				if entry.used then
					current = entry
				end
			end
			current = current or entries[1]
			chosen[section.id] = (if current then current.key else nil) :: any
		end

		local here: { [string]: boolean } = {}
		for i, entry in entries do
			here[entry.key] = true
			local tile = tiles[entry.key]
			if not tile then
				local draw = newTile(entry, compact, grid, function()
					chosen[section.id] = entry.key
					redraw()
				end)
				tile = { draw = draw, root = grid:FindFirstChild("Card_" .. entry.key) :: GuiObject }
				tiles[entry.key] = tile
			end
			tile.draw(entry, i, entry == current)
		end
		for key, tile in tiles do
			if not here[key] then
				tile.root:Destroy()
				tiles[key] = nil
			end
		end
		-- free places, so the page shows how much more fits
		local free = if section.places then math.max(0, section.places(state) - #entries) else 0
		for i = #spaces + 1, free do
			local space = Ui.box({ Name = "Free", BackgroundColor3 = C.well, BackgroundTransparency = 0.45, LayoutOrder = 1000 + i, Parent = grid }, 9)
			local plus = Icons.new("plus", if compact then 22 else 34, space) :: any
			plus.AnchorPoint, plus.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
			plus.ImageColor3 = C.edge
			spaces[i] = space
		end
		for i, space in spaces do
			space.Visible = i <= free
		end

		none.Visible = current == nil
		card.Visible, tags.Visible = current ~= nil, current ~= nil
		if not current then
			name.Text, status.Text = "", ""
			if shown then
				stage.show({}, C.edge)
				shown = nil
			end
			return
		end
		name.Text, status.Text = current.name, current.status
		local light = if type(current.light) == "number" then tierColor(current.light) else current.light
		status.TextColor3 = if current.used then C.green elseif current.owned then light else C.muted
		setRim(light:Lerp(C.card, 0.3))
		setCard(light:Lerp(C.card, 0.3))
		if tagged ~= current.key then
			tagged = current.key
			Panels.clear(tags)
			for i, spec in current.tags do
				Tag.new(tags, spec, if compact then 11 else 15, if compact then 18 else 26).LayoutOrder = i
			end
		end
		local punch = describe(current)
		local was = shown
		shown = { key = current.key, look = current.look, used = current.used }
		if not was then
			stage.show(current.parts(), current.light)
		elseif was.key ~= current.key then
			stage.turn(current.parts(), current.light, current.style)
		elseif current.used and not was.used then
			stage.celebrate(current.parts(), current.light, current.word, current.style)
			punch()
		elseif was.look ~= current.look then
			stage.show(current.parts(), current.light)
		end
	end
end

function Inventory.tabs(): { string }
	local ids = {}
	for _, section in Inventory.Sections do
		table.insert(ids, section.id)
	end
	return ids
end

local asked: string? = nil -- the entry the next window shows

-- "toys", "bags", "tools" or "supplies": the page the next window opens on, and what is picked on it
function Inventory.show(id: string, item: string?)
	if table.find(Inventory.tabs(), id) then
		tab, asked = id, item
	end
end

-- the window is redrawn only when one of these changes
function Inventory.shownBy(state: any): string
	local own = ""
	for _, bag in Bags.Special do
		own ..= if state.special and state.special[bag.id].owned then "1" else "0"
	end
	local parts = { state.bag, state.bags, own, math.floor(state.bagVoxels + 1e-6), math.floor(state.bagValue), coresCarried(state), state.tickets or 0, state.capsules or 0, state.fuses or 0, state.workerTickets or 0,
		if state.toy then `{state.toy.number}:{state.toy.left}` else "-" }
	for _, record in state.stash do
		table.insert(parts, `{record.number}:{record.left}`)
	end
	return table.concat(parts, ",")
end

-- `back` is the window its X goes back to
function Inventory.new(parent: Instance, compact: boolean, actions: Panels.Actions, back: string?): Panels.Panel
	table.clear(chosen) -- it opens on what is in use
	chosen[tab], asked = asked :: any, nil
	local last: any = nil
	local drawn: string? = nil
	local page: (({ Entry }, any) -> ())? = nil
	local draw: (any) -> ()
	-- the window wears its dock button's color, like every other window
	local window = SectionWindow.new(parent, compact, { title = "ITEMS", color = Theme.Faces.orange[1], sections = Inventory.Sections,
		foot = if compact then 96 else 204, close = if back then function()
			actions.open(back)
		end else actions.close,
		pick = function(id)
			tab = id
			draw(last)
		end })
	local foot = newFoot(window.foot :: Frame, compact)
	draw = function(state: any)
		if not state then
			return
		end
		last = state
		Ui.setCoins(window.coins, state.coins)
		window.choose(tab)
		foot(state)
		local function redraw()
			draw(last)
		end
		for _, section in Inventory.Sections do
			if section.id == tab then
				if drawn ~= tab then
					drawn = tab
					page = newPage(section, window.body, compact, actions, redraw)
				end
				(page :: any)(section.list(state, actions, redraw), state)
			end
		end
	end
	-- the shelf's clock and refill move on their own
	task.spawn(function()
		while window.root.Parent do
			task.wait(1)
			if tab == "supplies" and window.root.Parent then
				draw(last)
			end
		end
	end)
	return { name = "items", root = window.root, draw = draw }
end

return Inventory
