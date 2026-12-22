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
local Bags = require(Shared:WaitForChild("Bags"))
local Economy = require(Shared:WaitForChild("Economy"))
local GearInfo = require(Shared:WaitForChild("GearInfo"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))
local TierLook = require(Shared:WaitForChild("Models"):WaitForChild("TierLook"))
local Tiers = require(Shared:WaitForChild("Tiers"))
local ToolModels = require(Shared:WaitForChild("Models"):WaitForChild("ToolModels"))
local Tools = require(Shared:WaitForChild("Tools"))
local Traits = require(Shared:WaitForChild("Traits"))
local UpgradeShow = require(Shared:WaitForChild("UpgradeShow"))

local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Particles = require(script.Parent.Particles)
local Rich = require(script.Parent.Rich)
local SectionWindow = require(script.Parent.SectionWindow)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local UpgradeStage = require(script.Parent.UpgradeStage)
local C = Theme.Colors

local Inventory = {}

-- `gain` is how much better than the one in use, already written; `good` is its color
type Row = { name: string, value: string, gain: string?, good: boolean? }
type Press = { label: string, face: string, icon: string?, act: () -> () }
type Entry = {
	key: string, -- stays the same for as long as the player has it
	name: string,
	about: string,
	icon: string?, -- the tile's picture; a toy's tile shows the toy
	toy: { id: string, trait: string? }?,
	color: Color3, -- of its tile
	light: UpgradeStage.Light, -- of the podium
	note: string, -- under the picture on its tile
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
}
type Section = {
	id: string,
	label: string,
	face: string,
	icon: string,
	places: ((any) -> number)?, -- how many tiles to show in all, the free ones empty
	list: (state: any, actions: Panels.Actions, redraw: () -> ()) -> { Entry },
}

local ROWS = 5 -- most rows an entry may have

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

-- a value, and how it compares with the one in use
local function compare(name: string, value: number, now: number?, write: (number) -> string): Row
	local row: Row = { name = name, value = write(value) }
	if now then
		local gain = write(math.abs(value - now))
		if gain ~= write(0) then
			row.gain, row.good = (if value > now then "+" else "-") .. gain, value > now
		end
	end
	return row
end

-- the three sections ---------------------------------------------------------------------

-- about what a toy still pays at the counter: what is left of it, its trait and size, the grip
-- it was won with and the seller's bonuses. The Core is the last part to come off.
local function worthOf(state: any, toy: any, share: number): number
	local tier = table.find(Rarity.Order, toy.rarity) or 1
	local whole = Economy.ToyTiers[tier].value * (toy.mult or 1) * Traits.value(toy.trait, toy.size)
	local bonus = ((state.stats and state.stats.buyer) or 1) * (1 + (state.toyBonus or 0))
	return math.floor(whole * (Economy.CoreShare * Economy.CoreBonus + (1 - Economy.CoreShare) * share) * bonus)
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
	local out: { Entry } = {}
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
		local rows: { Row } = {
			{ name = "Worth about", value = `{Ui.number(worth)} coins` },
			{ name = "Left to smash", value = if share >= 0.999 then "All of it" else `{math.max(1, math.round(share * 100))}%` },
			{ name = "Place", value = if used then "On the pad" else `{place(line)} in line` },
		}
		if toy.power then
			table.insert(rows, 3, { name = "Toughness", value = Ui.number(toy.power) })
		end
		table.insert(out, {
			key = `toy{toy.number}`, name = Traits.title(toy.name, toy.trait, toy.size),
			about = if toy.stocked then "Your Stocker fetched it. Picking another toy sends it back."
				elseif used then "This is the toy you are smashing."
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
		add(state.toy, state.toy.left / state.toy.total, 0)
	end
	for i, record in state.stash do
		add(record, record.left, i)
	end
	-- a trophy on the one that pays the most, once there is a choice
	local best, most = nil :: Entry?, 0
	for i, entry in out do
		local toy = if state.toy then (if i == 1 then state.toy else state.stash[i - 1]) else state.stash[i]
		local worth = worthOf(state, toy, if toy == state.toy then toy.left / toy.total else toy.left)
		if worth > most then
			best, most = entry, worth
		end
	end
	if best and #out > 1 then
		best.mark = "trophy"
	end
	return out
end

local function bagEntries(state: any, actions: Panels.Actions): { Entry }
	local out: { Entry } = {}
	local worn = Bags.List[state.bag]
	for i, bag in Bags.List do
		local used, owned = i == state.bag, i <= state.bags
		local main: Press
		if used then
			main = { label = "WEARING", face = "grey", icon = "check", act = function()
				actions.warn("You are already wearing that bag.", { bag = i })
			end }
		elseif owned and bag.capacity < state.bagVoxels then
			main = { label = "SELL FIRST", face = "grey", icon = "lock", act = function()
				actions.warn("That bag is too small for what you carry. Sell first.", { kind = "bagFull", bag = i })
			end }
		elseif owned then
			main = { label = "WEAR", face = "cyan", icon = "bag", act = function()
				actions.send("equipBag", i)
			end }
		elseif i > state.bags + 1 then
			main = { label = "LOCKED", face = "grey", icon = "lock", act = function()
				actions.warn("Buy the bags before it first.", { kind = "locked" })
			end }
		elseif state.coins >= bag.cost then
			main = { label = `BUY {Ui.number(bag.cost)}`, face = "lime", icon = "coin", act = function()
				actions.send("buy", "bag")
			end }
		else
			main = { label = "NEED " .. Ui.number(bag.cost - state.coins), face = "grey", icon = "lock", act = function()
				actions.warn("You still need", { kind = "broke", amount = math.ceil(bag.cost - state.coins) })
			end }
		end
		local rows = {
			compare("Holds", bag.capacity, if used then nil else worn.capacity, Ui.number),
			compare("Reach", bag.reach, if used then nil else worn.reach, function(value)
				return `{math.round(value * 10) / 10} studs`
			end),
		}
		if used then
			table.insert(rows, { name = "In it now", value = `{math.floor(state.bagVoxels + 1e-6)} parts` })
		elseif not owned then
			table.insert(rows, { name = "Price", value = `{Ui.number(bag.cost)} coins` })
		end
		local color = rgb(bag.color)
		table.insert(out, {
			key = bag.id, name = bag.name, about = bag.about, icon = Icons.bag(i), color = color, light = GearInfo.tier("bag", i - 1),
			note = if used then "WORN" else Ui.number(bag.capacity), mark = if owned then nil else "lock", used = used, owned = owned,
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

local function toolEntries(state: any, actions: Panels.Actions, redraw: () -> ()): { Entry }
	local out: { Entry } = {}
	local max = #Economy.Weapon.cost
	local inHand = Tools.get(actions.held())
	local function hit(tool: any): number
		return Rules.toolDamage(Economy, tool, Rules.toolLevel(state, tool.id))
	end
	local function short(value: number): string
		return `{math.round(value * 100) / 100}s`
	end
	local function add(tool: any, owned: boolean)
		local used = owned and inHand ~= nil and inHand.id == tool.id
		local level = Rules.toolLevel(state, tool.id)
		local tier = Tiers.of(level, max)
		local other = if used then nil else inHand
		local rows = { compare("Damage", hit(tool), other and hit(other), Ui.number) }
		if tool.cooldown > 0 then
			local _, recharge = Rules.toolPerk(Economy, tool, level)
			table.insert(rows, { name = "Recharge", value = short(tool.cooldown * recharge) })
		else
			table.insert(rows, compare("Per second", hit(tool) / tool.interval, if other and other.cooldown == 0 then hit(other) / other.interval else nil, Ui.number))
		end
		table.insert(rows, { name = "Works from", value = `{tool.reach} studs` })
		table.insert(rows, if owned then { name = "Level", value = `{level}/{max}` } else { name = "Price", value = `{Ui.number(tool.cost)} coins` })
		local function upgrades()
			actions.open("upgrades", { tab = "tools", item = tool.id })
		end
		table.insert(out, {
			key = tool.id, name = tool.name, about = tool.about, icon = tool.id, color = if owned then tierColor(tier) else C.edge, light = tier,
			note = if used then "IN HAND" elseif owned then `LV {level}` else Ui.number(tool.cost), mark = if owned then nil else "lock", used = used, owned = owned,
			status = if used then "IN YOUR HAND" elseif owned then `{Tiers.get(tier).name}  LV {level}/{max}` else "NOT YOURS YET", tags = {}, rows = rows,
			look = `{tool.id}{tier}`, style = "weapon", word = "IN HAND",
			parts = function()
				return UpgradeShow.fit(UpgradeShow.fromSpecs(TierLook.dress(ToolModels[tool.id], tier)))
			end,
			main = if used then { label = "IN HAND", face = "grey", icon = "check", act = nothing }
				elseif owned then { label = "EQUIP", face = "cyan", icon = tool.id, act = function()
					actions.equip(tool.id)
					redraw()
				end }
				else { label = "SEE IN UPGRADES", face = "yellow", act = upgrades },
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

Inventory.Sections = {
	{ id = "toys", label = "TOYS", face = "cyan", icon = "toys", list = toyEntries, places = function(state)
		return (if state.toy then 1 else 0) + state.stashMax
	end },
	{ id = "bags", label = "BAGS", face = "orange", icon = "bag", list = bagEntries },
	{ id = "tools", label = "TOOLS", face = "lime", icon = "hammer", list = toolEntries },
} :: { Section }

-- the pieces of the window -------------------------------------------------------------------

local function newTile(entry: Entry, compact: boolean, parent: Instance, pick: () -> ()): (Entry, number, boolean) -> ()
	local holder = Ui.make("TextButton", { Name = "Card_" .. entry.key, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = parent })
	local body = Ui.box({ Name = "Body", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.text, Parent = holder }, 9)
	local shade = Theme.gradient(body, { C.card, C.card })
	local rim = Ui.rim(body, C.card)
	local art = if compact then 40 else 64
	local slot = Ui.clear({ Name = "Picture", Position = UDim2.new(0.5, -art / 2, 0, if compact then 4 else 5), Size = UDim2.fromOffset(art, art), Parent = body })
	local note = Ui.text({ Name = "Note", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -4 else -6),
		Size = UDim2.new(1, -8, 0, if compact then 15 else 20), FontFace = Theme.Fonts.value, TextSize = if compact then 13 else 17, TextWrapped = false,
		Text = "", ZIndex = 2, Parent = body })
	Theme.outline(note, nil, 0.12)
	local corner = Ui.clear({ Name = "Mark", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 3, 0, -3),
		Size = UDim2.fromOffset(if compact then 20 else 28, if compact then 20 else 28), ZIndex = 3, Parent = body })
	Anim.button(holder, body)
	holder.Activated:Connect(function()
		Ui.onPress()
		pick()
	end)
	local shown, drawn, mark = "", "", ""
	return function(now, order, on)
		holder.LayoutOrder = order
		note.Text = now.note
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
	local top, height, gap = if compact then 46 else 80, if compact then 23 else 38, if compact then 3 else 6
	local rows = {}
	for i = 1, ROWS do
		local line = Ui.box({ Name = "Row" .. i, Position = UDim2.fromOffset(pad, top + (i - 1) * (height + gap)), Size = UDim2.new(1, -pad * 2, 0, height),
			BackgroundColor3 = C.card, Parent = parent }, 6)
		local size = if compact then 11 else 16
		local name = Ui.text({ Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0.5, -8, 1, 0), FontFace = Theme.Fonts.body, TextSize = size,
			TextColor3 = C.muted, TextWrapped = false, Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = line })
		local value = Ui.text({ Position = UDim2.fromScale(0.3, 0), Size = UDim2.new(0.7, -8, 1, 0), FontFace = Theme.Fonts.value, TextSize = size + 1,
			TextColor3 = C.gold, TextWrapped = false, RichText = true, Text = "", TextXAlignment = Enum.TextXAlignment.Right, Parent = line })
		rows[i] = { line = line, name = name, value = value }
	end
	local small, big = if compact then 30 else 46, if compact then 44 else 68
	local extra = Ui.button({ parent = parent, face = "grey", text = "", glow = false, size = UDim2.new(1, -pad * 2, 0, small), anchor = Vector2.new(0, 1),
		position = UDim2.new(0, pad, 1, -pad), textSize = if compact then 14 else 20 }, function()
		if current.extra then
			current.extra.act()
		end
	end)
	extra.root.Name, extra.root.Visible = "Extra", extras
	local act = Ui.button({ parent = parent, face = "lime", text = "", icon = "up", size = UDim2.new(1, -pad * 2, 0, big), anchor = Vector2.new(0, 1),
		position = UDim2.new(0, pad, 1, -pad - (if extras then small + (if compact then 5 else 9) else 0)), textSize = if compact then 18 else 27 }, function()
		current.main.act()
	end)
	act.root.Name = "Act"
	return function(entry)
		current = entry
		about.Text = Rich.marks(entry.about, C.green)
		for i, one in rows do
			local info = entry.rows[i]
			one.line.Visible = info ~= nil
			if info then
				one.name.Text = info.name
				one.value.Text = if info.gain then `{info.value} {Rich.paint(info.gain, if info.good then C.green else C.red)}` else info.value
			end
		end
		act.label.Text = entry.main.label
		act.setFace(entry.main.face)
		if entry.main.icon then
			act.setIcon(entry.main.icon)
		end
		extra.root.Visible = entry.extra ~= nil
		if entry.extra then
			extra.label.Text = entry.extra.label
			extra.setFace(entry.extra.face)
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
	for i = #Rarity.Order, 1, -1 do
		local n = (state.bagCores or {})[Rarity.Order[i]]
		if n and n > 0 then
			table.insert(names, `{n} {string.upper(Rarity.Order[i])}`)
		end
	end
	return table.concat(names, ", ")
end

-- under the sections, always in view: how full the bag is and what it sells for
local function newFoot(foot: Frame, compact: boolean): (any) -> ()
	local plate, rim = Ui.card({ Name = "Backpack", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.dark, Parent = foot }, Theme.Faces.orange[1])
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
	local worth = line(if compact then 50 else 130, if compact then 20 else 34, if compact then 16 else 28, C.gold, Theme.Fonts.value)
	worth.Name = "Worth"
	local cores = line(if compact then 70 else 164, if compact then 22 else 40, if compact then 9 else 13, C.soft, Theme.Fonts.body)
	cores.Name = "Cores"
	local worn = 0
	return function(state)
		local share = math.clamp(state.bagVoxels / state.capacity, 0, 1)
		local full = state.bagVoxels >= state.capacity
		rim(if full then C.red elseif share >= 0.8 then C.gold else Theme.Faces.orange[1])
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
		count.Text = `{math.floor(state.bagVoxels + 1e-6)}/{Ui.number(state.capacity)}`
		count.TextColor3 = if full then C.red else C.text
		set(share, if full then "red" elseif share >= 0.8 then "yellow" else "cyan")
		worth.Text = `{Ui.number(math.floor(state.bagValue))} coins`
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
	local describe = newDetail(Ui.clear({ Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = card }), compact, section.id == "tools")
	-- instead of all that, while there is nothing to show
	local none = Ui.clear({ Name = "None", Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 6, Parent = stage.root })
	Ui.text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.new(1, -24, 0, if compact then 60 else 90), FontFace = Theme.Fonts.name,
		TextSize = if compact then 15 else 22, TextColor3 = C.cream, Text = "No toys waiting. Win one from your claw machine.", Parent = none })
	Ui.button({ parent = none, face = "cyan", text = "PRIZES", icon = "claw", glow = false, size = UDim2.new(0.8, 0, 0, if compact then 42 else 60),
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

-- "toys", "bags" or "tools": the page the next window opens on
function Inventory.show(id: string)
	if table.find(Inventory.tabs(), id) then
		tab = id
	end
end

-- the window is redrawn only when one of these changes
function Inventory.shownBy(state: any): string
	local parts = { state.bag, state.bags, math.floor(state.bagVoxels), math.floor(state.bagValue), coresCarried(state),
		if state.toy then `{state.toy.number}:{state.toy.left}` else "-" }
	for _, record in state.stash do
		table.insert(parts, `{record.number}:{record.left}`)
	end
	return table.concat(parts, ",")
end

function Inventory.new(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	table.clear(chosen) -- it opens on what is in use
	local last: any = nil
	local drawn: string? = nil
	local page: (({ Entry }, any) -> ())? = nil
	local draw: (any) -> ()
	-- the window wears its dock button's color, like every other window
	local window = SectionWindow.new(parent, compact, { title = "ITEMS", color = Theme.Faces.orange[1], sections = Inventory.Sections,
		foot = if compact then 96 else 212, close = actions.close,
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
	return { name = "items", root = window.root, draw = draw }
end

return Inventory
