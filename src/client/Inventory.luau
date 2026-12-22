-- The backpack (the ITEMS window). On the left, always in view: the bag being worn, how full it
-- is and what it sells for. On the right: toys waiting to be smashed, bags and tools, with toys
-- listed from most to least valuable. It only draws the server's state; buttons send requests.
-- A new kind of item is one more entry in TABS and one draw function in `pages`.
-- The state changes many times a second while a worker sweeps, so nothing is rebuilt on a redraw:
-- every button is made once and then updated, or a press that spans a redraw would be lost.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bags = require(Shared:WaitForChild("Bags"))
local Economy = require(Shared:WaitForChild("Economy"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tools = require(Shared:WaitForChild("Tools"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Inventory = {}

local TABS = {
	{ id = "toys", name = "TOYS", face = "cyan" },
	{ id = "bags", name = "BAGS", face = "orange" },
	{ id = "tools", name = "TOOLS", face = "lime" },
}

local tab = "toys" -- remembered while the game runs

function Inventory.tabs(): { string }
	local ids = {}
	for _, entry in TABS do
		table.insert(ids, entry.id)
	end
	return ids
end

-- "toys", "bags" or "tools": the page the next window opens on
function Inventory.show(id: string)
	for _, entry in TABS do
		if entry.id == id then
			tab = id
		end
	end
end

local function rarityColor(rarity: string): Color3
	local info = Rarity.Info[rarity]
	return if info then Color3.fromRGB(info.trim[1], info.trim[2], info.trim[3]) else C.edge
end

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

-- about what a toy still pays at the counter: what is left of it, its trait and size, the grip
-- it was won with and the seller's bonuses. The Core is the last part to come off.
local function worthOf(state: any, record: any, share: number): number
	local tier = 1
	for i, info in Economy.ToyTiers do
		if info.rarity == record.rarity then
			tier = i
		end
	end
	local whole = Economy.ToyTiers[tier].value * (record.mult or 1) * Traits.value(record.trait, record.size)
	local bonus = ((state.stats and state.stats.buyer) or 1) * (1 + (state.toyBonus or 0))
	return math.floor(whole * (Economy.CoreShare * Economy.CoreBonus + (1 - Economy.CoreShare) * share) * bonus)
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

-- the window is redrawn only when one of these changes
function Inventory.shownBy(state: any): string
	local parts = { state.bag, state.bags, math.floor(state.bagVoxels), math.floor(state.bagValue),
		if state.toy then `{state.toy.id}:{state.toy.left}:{Traits.key(state.toy.trait, state.toy.size)}` else "-" }
	table.insert(parts, coresCarried(state))
	for _, record in state.stash do
		table.insert(parts, `{record.slot}:{record.id}:{record.left}:{Traits.key(record.trait, record.size)}`)
	end
	return table.concat(parts, ",")
end

function Inventory.new(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local kit = Panels.kit
	-- the window wears its dock button's color, like every other window
	local accent = Theme.Faces.orange[1]
	local window, header = kit.frame(parent, compact, accent, "ITEMS")
	local coins = kit.closeAndCoins(header, compact, actions.close)
	local last: any = nil
	local draw: (any) -> ()

	-- taller screens (tablets, narrow windows) get a taller window
	local camera = Workspace.CurrentCamera
	local layout = HudLayout.get(camera.ViewportSize.X, camera.ViewportSize.Y, UserInputService.TouchEnabled)
	local wide = if compact then 804 else 1120
	local tall = if compact then 350 else 620
	if layout.compact == compact then
		tall = math.clamp(math.floor(layout.screen.h) - (if compact then 36 else 90), tall, if compact then 440 else 760)
	end
	window.Size = UDim2.fromOffset(wide, tall)

	local tabs = {}
	local width = if compact then 100 else 150
	for i, entry in TABS do
		local button = Ui.button({ parent = header, face = entry.face, text = entry.name, glow = false,
			size = UDim2.fromOffset(width, if compact then 40 else 54),
			position = UDim2.fromOffset((if compact then 150 else 260) + (i - 1) * (width + 12), 2),
			textSize = if compact then 17 else 26 }, function()
			tab = entry.id
			draw(last)
		end)
		tabs[entry.id] = { button = button, face = entry.face }
	end

	local pad = if compact then 16 else 28
	local top = if compact then 66 else 100
	local side = if compact then 188 else 270
	local column = Ui.clear({ Name = "Backpack", Position = UDim2.fromOffset(pad, top),
		Size = UDim2.fromOffset(side, tall - top - (if compact then 16 else pad)), Parent = window })
	local body = kit.scroller({ Position = UDim2.fromOffset(pad + side + 4, top - 8),
		Size = UDim2.new(1, -pad * 2 - side + 4, 1, -top - pad + 16), Parent = window })

	-- as many cards across as fit at a readable size
	local gap = 12
	local room = wide - pad * 2 - side + 4 - 18
	local across = math.max(1, math.floor((room + gap) / ((if compact then 130 else 172) + gap)))
	local cell = Vector2.new(math.floor((room - gap * (across - 1)) / across), if compact then 170 else 240)

	local arriving: { GuiObject } = {}
	local drawnTab = ""
	-- what is on the page, by what it stands for, and which of those this redraw still wants
	local kept: { [string]: any } = {}
	local wanted: { [string]: boolean } = {}

	local function grid()
		Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(cell.X, cell.Y),
			CellPadding = UDim2.fromOffset(gap, gap), SortOrder = Enum.SortOrder.LayoutOrder, Parent = body })
	end

	local function label(props: { [string]: any }, size: number, color: Color3, font: Font?): TextLabel
		props.TextSize, props.TextColor3, props.FontFace = size, color, font or Theme.Fonts.name
		return Ui.text(props)
	end

	local function newCard(): any
		local made: any = {}
		made.slot = Ui.clear({ Parent = body })
		local holder, rim = Ui.card({ Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.card, Parent = made.slot }, C.edge)
		made.holder, made.rim = holder, rim
		table.insert(arriving, holder)
		local artSize = if compact then 62 else 98
		made.well = Ui.box({ Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, artSize),
			BackgroundColor3 = C.well, ClipsDescendants = true, Parent = holder }, 4)
		local y = artSize + (if compact then 7 else 10)
		local function line(height: number, size: number, color: Color3, font: Font?): TextLabel
			local text = label({ Position = UDim2.fromOffset(5, y), Size = UDim2.new(1, -10, 0, height), Text = "",
				TextTruncate = Enum.TextTruncate.AtEnd, Parent = holder }, size, color, font)
			y += height
			return text
		end
		made.name = line(if compact then 29 else 40, if compact then 11 else 15, C.text)
		made.big = line(if compact then 17 else 23, if compact then 15 else 20, C.gold, Theme.Fonts.value)
		-- one line that shrinks to fit rather than being cut off
		local small = line(if compact then 13 else 18, if compact then 10 else 13, C.soft, Theme.Fonts.body)
		small.TextWrapped, small.TextScaled = false, true
		Ui.make("UITextSizeConstraint", { MaxTextSize = small.TextSize, MinTextSize = 8, Parent = small })
		made.note = small
		made.button = Ui.button({ parent = holder, face = "grey", text = "", glow = false,
			size = UDim2.new(1, -14, 0, if compact then 32 else 42), anchor = Vector2.new(0, 1),
			position = UDim2.new(0, 7, 1, -8), textSize = if compact then 14 else 20 }, function()
			if made.act then
				made.act()
			end
		end)
		return made
	end

	-- picture, name, a gold line, a small line and one button. `art.key` says when to draw the picture again
	local function card(key: string, order: number, name: string, big: string, note: string, noteColor: Color3, rim: Color3,
		art: { key: string, draw: (Instance, number) -> () }, text: string, face: string, act: (() -> ())?): Frame
		wanted[key] = true
		local made = kept[key]
		if not made then
			made = newCard()
			kept[key] = made
		end
		made.slot.Name, made.slot.LayoutOrder = "Item_" .. order, order
		made.rim(rim)
		if made.art ~= art.key then
			made.art = art.key
			made.well:ClearAllChildren()
			Ui.make("UICorner", { CornerRadius = UDim.new(0, 4), Parent = made.well })
			made.well.BackgroundColor3 = C.well
			local artSize = if compact then 62 else 98
			if Art.ready("burst") then
				made.burst = Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(artSize * 1.9, artSize * 1.9), ImageTransparency = 0.5, Parent = made.well })
			end
			art.draw(made.well, artSize - 2)
		end
		if made.burst then
			made.burst.ImageColor3 = rim
		end
		made.name.Text, made.big.Text, made.note.Text = name, big, note
		made.note.TextColor3 = noteColor
		made.button.label.Text = text
		made.button.setFace(face)
		made.act = act
		return made.holder
	end

	-- a free place, so the page shows how much more fits
	local function empty(order: number, words: string)
		local key = "empty:" .. order
		wanted[key] = true
		if kept[key] then
			return
		end
		local holder, _rim = Ui.card({ Name = "Empty_" .. order, BackgroundColor3 = C.well, BackgroundTransparency = 0.35,
			LayoutOrder = order, Parent = body }, C.edge)
		kept[key] = { slot = holder }
		if Icons.ready("plus") then
			local size = if compact then 34 else 56
			local plus = Icons.new("plus", size, holder) :: any
			plus.AnchorPoint = Vector2.new(0.5, 0.5)
			plus.Position = UDim2.fromScale(0.5, 0.42)
			plus.ImageColor3 = C.edge
		end
		label({ Position = UDim2.fromScale(0, 0.64), Size = UDim2.fromScale(1, 0.14), Text = words, Parent = holder },
			if compact then 12 else 16, C.muted)
	end

	local function centred(object: GuiObject)
		object.AnchorPoint = Vector2.new(0.5, 0.5)
		object.Position = UDim2.fromScale(0.5, 0.5)
	end

	-- the toy, with its trait and size labels along the bottom
	local function toyArt(id: string, trait: string?, grown: string?)
		return { key = `{id}|{trait or ""}|{grown or ""}`, draw = function(well: Instance, size: number)
			local picture = ToyPreview.new(id, well, trait)
			picture.Size = UDim2.fromOffset(size, size)
			centred(picture)
			-- one row, centred under the toy
			local text, tall = if compact then 8 else 11, if compact then 15 else 20
			local row = Ui.clear({ Name = "Tags", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -7 else -10),
				Size = UDim2.new(1, 0, 0, tall), ZIndex = 2, Parent = well })
			Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom,
				SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, if compact then 4 else 8), Parent = row })
			for i, spec in { Tag.size(grown) or false, Tag.trait(trait) or false } :: { any } do
				if spec then
					spec.value, spec.icon = nil, "" -- the toy is the picture
					Tag.new(row, spec, text, tall).LayoutOrder = i
				end
			end
		end }
	end

	local function iconArt(name: string, hue: Color3?)
		return { key = name, draw = function(well: Instance, size: number)
			if hue then
				(well :: Frame).BackgroundColor3 = hue
			end
			centred(Icons.new(name, size, well))
		end }
	end

	-- the trait or size color wins over the rarity color
	local function toyRim(toy: any): Color3
		local special = Traits.color(toy.trait, toy.size)
		return if special then rgb(special) else rarityColor(toy.rarity)
	end

	-- every press buys or says why it cannot
	local function buyBag(cost: number)
		if last.coins < cost then
			actions.warn("You still need", { kind = "broke", amount = math.ceil(cost - last.coins) })
		else
			actions.send("buy", "bag")
		end
	end

	-- the bag being worn: fill, sale value and the next bigger one. Built once, filled in on every redraw
	local function newSummary(): (any) -> ()
		local plate, rim = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.card, Parent = column }, accent)
		local function line(y: number, height: number, size: number, color: Color3, value: string, font: Font?): TextLabel
			return label({ Position = UDim2.fromOffset(6, y), Size = UDim2.new(1, -12, 0, height), Text = value,
				Parent = plate }, size, color, font)
		end

		local art = if compact then 42 else 92
		local picture = Ui.clear({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(art, art),
			Position = if compact then UDim2.fromOffset(8 + art / 2, 8 + art / 2) else UDim2.new(0.5, 0, 0, 12 + art / 2),
			Parent = plate })
		local bagName = if compact
			then label({ Position = UDim2.fromOffset(art + 12, 8), Size = UDim2.new(1, -art - 18, 0, art), Text = "",
				Parent = plate }, 14, C.cream)
			else line(108, 28, 21, C.cream, "")

		local y = if compact then 54 else 140
		local count = line(y, if compact then 22 else 36, if compact then 20 else 32, C.text, "", Theme.Fonts.value)
		y += if compact then 24 else 40
		local thick = if compact then 11 else 18
		local _back, set = Ui.bar(plate, UDim2.fromOffset(12, y), UDim2.new(1, -24, 0, thick), "cyan")
		y += thick + (if compact then 3 else 6)
		local room = line(y, if compact then 14 else 22, if compact then 11 else 15, C.soft, "", Theme.Fonts.body)

		-- what the counter pays for it
		y += if compact then 18 else 32
		local sale = Ui.box({ Name = "Sale", Position = UDim2.fromOffset(10, y),
			Size = UDim2.new(1, -20, 0, if compact then 56 else 96), BackgroundColor3 = C.well, Parent = plate }, 6)
		label({ Position = UDim2.fromOffset(0, if compact then 3 else 8), Size = UDim2.new(1, 0, 0, if compact then 13 else 18),
			Text = "SELLS FOR", Parent = sale }, if compact then 11 else 15, C.muted, Theme.Fonts.button)
		local row = Ui.clear({ Position = UDim2.fromOffset(0, if compact then 17 else 29),
			Size = UDim2.new(1, 0, 0, if compact then 24 else 40), Parent = sale })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6), Parent = row })
		Icons.new("coin", if compact then 22 else 36, row).LayoutOrder = 1
		local worth = label({ Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2,
			TextWrapped = false, Text = "", Parent = row }, if compact then 22 else 38, C.gold, Theme.Fonts.value)
		local each = label({ Position = UDim2.new(0, 0, 1, if compact then -15 else -24),
			Size = UDim2.new(1, 0, 0, if compact then 13 else 18), Text = "", Parent = sale },
			if compact then 10 else 13, C.soft, Theme.Fonts.body)

		-- a bigger bag, always in sight
		local height = if compact then 34 else 48
		local all = label({ Position = UDim2.new(0, 6, 1, -height - 8), Size = UDim2.new(1, -12, 0, height),
			Text = "You own every bag!", Visible = false, Parent = plate }, if compact then 12 else 17, C.green)
		local holds = label({ Position = UDim2.new(0, 6, 1, -height - (if compact then 24 else 36)),
			Size = UDim2.new(1, -12, 0, if compact then 14 else 22), Text = "", Parent = plate },
			if compact then 11 else 15, C.soft, Theme.Fonts.body)
		local button = Ui.button({ parent = plate, face = "grey", glow = false, text = "BIGGER BAG",
			size = UDim2.new(1, -16, 0, height), anchor = Vector2.new(0, 1), position = UDim2.new(0, 8, 1, -8),
			textSize = if compact then 13 else 20 }, function()
			local next = Bags.List[last.bags + 1]
			if next then
				buyBag(next.cost)
			end
		end)
		button.root.Name = "BiggerBag"

		local drawnBag = 0
		return function(state: any)
			local bag = Bags.List[state.bag]
			local share = math.clamp(state.bagVoxels / state.capacity, 0, 1)
			local full = state.bagVoxels >= state.capacity
			rim(if full then C.red elseif share >= 0.8 then C.gold else accent)
			if drawnBag ~= state.bag then
				drawnBag = state.bag
				picture:ClearAllChildren()
				Icons.new(Icons.bag(state.bag), art, picture)
			end
			if full then
				Anim.breathe(picture, 1.1)
			else
				Anim.stop(picture)
			end
			bagName.Text = bag.name
			count.Text = `{math.floor(state.bagVoxels + 1e-6)} / {state.capacity}`
			count.TextColor3 = if full then C.red else C.text
			set(share, if full then "red" elseif share >= 0.8 then "yellow" else "cyan")
			room.Text = if full then "FULL! Sell at the counter."
				else `Room for {math.ceil(state.capacity - state.bagVoxels - 1e-6)} more parts`
			room.TextColor3 = if full then C.red else C.soft
			local value = math.floor(state.bagValue)
			worth.Text = Ui.number(value)
			local cores = coresCarried(state)
			each.TextColor3 = if cores == "" then C.soft else C.gold
			each.Text = if cores ~= "" then `CORES IN BAG: {cores}`
				elseif state.bagVoxels >= 1
				then `about {string.format("%.1f", value / state.bagVoxels)} a part`
				else "Smash a toy to fill it"

			local next = Bags.List[state.bags + 1]
			all.Visible = next == nil
			holds.Visible, button.root.Visible = next ~= nil, next ~= nil
			if next then
				holds.Text = `Next: holds {next.capacity}`
				button.label.Text = `BIGGER BAG {Ui.number(next.cost)}`
				button.setFace(if state.coins >= next.cost then "yellow" else "grey")
			end
		end
	end
	local summary: ((any) -> ())? = nil

	local pages: { [string]: (any) -> () } = {}

	function pages.toys(state: any)
		if not state.toy and #state.stash == 0 then
			wanted.none = true
			if not kept.none then
				kept.none = { slot = label({ Size = UDim2.new(1, -8, 0, 60), Text = "No toys waiting. Win one from your claw machine.",
					Parent = body }, if compact then 14 else 20, C.soft, Theme.Fonts.body) }
			end
			return
		end
		local function left(share: number): string
			return if share >= 0.999 then "Whole" else `{math.max(1, math.round(share * 100))}% left`
		end
		local toy = state.toy
		if toy then
			local share = toy.left / toy.total
			card("pad", 0, Traits.title(toy.name, toy.trait, toy.size), `~{Ui.number(worthOf(state, toy, share))} coins`,
				`On the pad • {left(share)}`, C.green, toyRim(toy), toyArt(toy.id, toy.trait, toy.size),
				"PUT AWAY", if #state.stash < state.stashMax then "violet" else "grey", function()
					actions.send("storeToy") -- the server says when the shelf is full
				end)
		end
		-- the most valuable first
		local order = {}
		for _, record in state.stash do
			table.insert(order, { record = record, worth = worthOf(state, record, record.left) })
		end
		table.sort(order, function(a, b)
			return if a.worth == b.worth then a.record.slot < b.record.slot else a.worth > b.worth
		end)
		for i, entry in order do
			local record = entry.record
			local holder = card(`stash:{record.slot}`, i, Traits.title(record.name, record.trait, record.size), `~{Ui.number(entry.worth)} coins`,
				`{record.rarity} • {left(record.left)}`, C.soft, toyRim(record), toyArt(record.id, record.trait, record.size),
				if toy then "SWAP IN" else "SMASH", "lime", function()
					actions.send("placeToy", record.slot)
					actions.close()
				end)
			local best = holder:FindFirstChild("Best")
			if i ~= 1 or #order == 1 then
				if best then
					best:Destroy()
				end
			elseif not best then
				local tag = Tag.new(holder, { tag = "best", text = "Best" }, if compact then 10 else 13, if compact then 18 else 24)
				tag.Name, tag.AnchorPoint, tag.ZIndex = "Best", Vector2.new(1, 0), 4
				tag.Position = UDim2.new(1, -4, 0, 4)
			end
		end
		for i = #state.stash + 1, state.stashMax do
			empty(i, "Free spot")
		end
	end

	function pages.bags(state: any)
		for i, bag in Bags.List do
			local owned = i <= state.bags
			local text, face, act = "LOCKED", "grey", nil :: (() -> ())?
			if i == state.bag then
				text, act = "WEARING", function()
					actions.warn("You are already wearing that bag.", { bag = last.bag })
				end
			elseif owned then
				if bag.capacity >= state.bagVoxels then
					text, face, act = "WEAR", "cyan", function()
						actions.send("equipBag", i)
					end
				else
					text, act = "SELL FIRST", function()
						actions.warn("That bag is too small for what you carry. Sell first.", { kind = "bagFull" })
					end
				end
			elseif i == state.bags + 1 then
				text = if state.coins >= bag.cost then `BUY {Ui.number(bag.cost)}` else `{Ui.number(bag.cost)} COINS`
				face = if state.coins >= bag.cost then "yellow" else "grey"
				act = function()
					buyBag(bag.cost)
				end
			else
				act = function()
					actions.warn("Buy the bags before it first.", { kind = "locked" })
				end
			end
			card(`bag:{i}`, i, bag.name, `{bag.capacity} parts`, `reach {bag.reach}`, C.soft, if i == state.bag then C.gold else C.edge,
				iconArt(if owned then Icons.bag(i) else "lock", rgb(bag.color)), text, face, act)
		end
	end

	-- the ones owned first, then what is left to buy
	function pages.tools(state: any)
		local order = 0
		for _, tool in Tools.List do
			if tool.cost == 0 or state.tools[tool.id] then
				order += 1
				local holding = actions.held() == tool.id
				card(`tool:{tool.id}`, order, tool.name, `Damage {Ui.number(Rules.shownDamage(Economy, state, tool))}`, tool.about, C.soft, if holding then C.gold else C.edge,
					iconArt(tool.id), if holding then "IN HAND" else "EQUIP", if holding then "grey" else "cyan", function()
						actions.equip(tool.id)
						draw(last)
					end)
			end
		end
		for _, tool in Tools.List do
			if tool.cost > 0 and not state.tools[tool.id] then
				order += 1
				card(`locked:{tool.id}`, order, tool.name, `{Ui.number(tool.cost)} coins`, tool.about, C.muted, C.edge, iconArt("lock"),
					"IN SHOP", if state.coins >= tool.cost then "yellow" else "grey", function()
						actions.open("upgrades", { tab = "tools", item = tool.id })
					end)
			end
		end
	end

	draw = function(state: any)
		if not state then
			return
		end
		last = state
		coins.Text = Ui.number(state.coins)
		for id, entry in tabs do
			entry.button.setFace(if id == tab then entry.face else "grey")
		end
		if not summary then
			summary = newSummary()
		end
		(summary :: (any) -> ())(state)
		-- a new page starts empty at the top and its cards arrive in turn
		local fresh = tab ~= drawnTab
		drawnTab = tab
		if fresh then
			kit.clear(body)
			table.clear(kept)
			body.CanvasPosition = Vector2.zero
		end
		table.clear(arriving)
		table.clear(wanted)
		pages[tab](state)
		for key, made in kept do
			if not wanted[key] then
				made.slot:Destroy()
				kept[key] = nil
			end
		end
		-- the empty-shelf words stand alone; everything else sits in the grid
		local layout = body:FindFirstChildOfClass("UIGridLayout")
		if kept.none then
			if layout then
				layout:Destroy()
			end
		elseif not layout then
			grid()
		end
		if fresh then
			Anim.stagger(arriving, { from = 0.7, rise = 0 })
		end
	end

	return { name = "items", root = window, draw = draw }
end

return Inventory
