-- The inventory: everything the player owns in one window. Toys waiting to be smashed, bags,
-- tools and the parts being carried. It only draws the server's state; buttons send requests.
-- A new kind of item is one more entry in TABS and one draw function in `pages`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bags = require(Shared:WaitForChild("Bags"))
local CardPicture = require(Shared:WaitForChild("CardPicture"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Tools = require(Shared:WaitForChild("Tools"))
local Traits = require(Shared:WaitForChild("Traits"))

local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Inventory = {}

local TABS = {
	{ id = "toys", name = "TOYS", face = "cyan" },
	{ id = "bags", name = "BAGS", face = "orange" },
	{ id = "tools", name = "TOOLS", face = "lime" },
	{ id = "parts", name = "PARTS", face = "yellow" },
}

local tab = "toys" -- remembered while the game runs

-- "toys", "bags", "tools" or "parts": the page the next window opens on
function Inventory.show(id: string)
	tab = id
end

local function rarityColor(rarity: string): Color3
	local info = Rarity.Info[rarity]
	return if info then Color3.fromRGB(info.trim[1], info.trim[2], info.trim[3]) else C.edge
end

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

-- the window is redrawn only when one of these changes
function Inventory.shownBy(state: any): string
	local parts = { state.bag, state.bags, math.floor(state.bagVoxels), math.floor(state.bagValue),
		if state.toy then `{state.toy.id}:{state.toy.left}:{Traits.key(state.toy.trait, state.toy.size)}` else "-" }
	for _, record in state.stash do
		table.insert(parts, `{record.slot}:{record.id}:{record.left}:{Traits.key(record.trait, record.size)}`)
	end
	return table.concat(parts, ",")
end

function Inventory.new(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local kit = Panels.kit
	local window, header = kit.frame(parent, compact, C.blue, "ITEMS")
	local coins = kit.closeAndCoins(header, compact, actions.close)
	local last: any = nil
	local draw: (any) -> ()

	local tabs = {}
	local width = if compact then 92 else 130
	for i, entry in TABS do
		local button = Ui.button({ parent = header, face = entry.face, text = entry.name, glow = false,
			size = UDim2.fromOffset(width, if compact then 40 else 54),
			position = UDim2.fromOffset((if compact then 140 else 250) + (i - 1) * (width + 10), 2),
			textSize = if compact then 16 else 25 }, function()
			tab = entry.id
			draw(last)
		end)
		tabs[entry.id] = { button = button, face = entry.face }
	end

	local pad = if compact then 16 else 28
	local top = if compact then 66 else 100
	local body = kit.scroller({ Position = UDim2.fromOffset(pad - 8, top - 8),
		Size = UDim2.new(1, -pad * 2 + 16, 1, -top - pad + 16), Parent = window })
	local cell = if compact then Vector2.new(142, 178) else Vector2.new(200, 260)

	local function grid()
		Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(cell.X, cell.Y),
			CellPadding = UDim2.fromOffset(12, 14), SortOrder = Enum.SortOrder.LayoutOrder, Parent = body })
	end

	-- picture, name, one line under it and one button
	local function card(order: number, name: string, note: string, noteColor: Color3, rim: Color3,
		art: (Instance, number) -> (), label: string, face: string, act: (() -> ())?)
		local holder = Ui.card({ Name = "Item_" .. order, BackgroundColor3 = C.card, LayoutOrder = order, Parent = body }, rim)
		local artSize = if compact then 74 else 120
		local well = Ui.box({ Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, artSize),
			BackgroundColor3 = C.well, ClipsDescendants = true, Parent = holder }, 4)
		if Art.ready("burst") then
			Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(artSize * 1.9, artSize * 1.9), ImageColor3 = rim, ImageTransparency = 0.5, Parent = well })
		end
		art(well, artSize - 4)
		Ui.text({ Position = UDim2.fromOffset(4, artSize + 10), Size = UDim2.new(1, -8, 0, if compact then 30 else 44),
			TextSize = if compact then 13 else 17, Text = name, Parent = holder })
		Ui.text({ Position = UDim2.fromOffset(4, artSize + (if compact then 40 else 56)),
			Size = UDim2.new(1, -8, 0, if compact then 18 else 24), FontFace = Theme.Fonts.body,
			TextSize = if compact then 11 else 14, TextColor3 = noteColor, Text = note, Parent = holder })
		Ui.button({ parent = holder, face = face, text = label, glow = false,
			size = UDim2.new(1, -16, 0, if compact then 34 else 46), anchor = Vector2.new(0, 1),
			position = UDim2.new(0, 8, 1, -8), textSize = if compact then 15 else 21 }, act or function() end)
	end

	-- a free place, so the page shows how much more fits
	local function empty(order: number, words: string)
		local holder, _rim = Ui.card({ Name = "Empty_" .. order, BackgroundColor3 = C.well, BackgroundTransparency = 0.35,
			LayoutOrder = order, Parent = body }, C.edge)
		if Icons.ready("plus") then
			local size = if compact then 40 else 64
			local plus = Icons.new("plus", size, holder) :: any
			plus.AnchorPoint = Vector2.new(0.5, 0.5)
			plus.Position = UDim2.fromScale(0.5, 0.42)
			plus.ImageColor3 = C.edge
		end
		Ui.text({ Position = UDim2.fromScale(0, 0.62), Size = UDim2.fromScale(1, 0.14), TextSize = if compact then 12 else 16,
			TextColor3 = C.muted, Text = words, Parent = holder })
	end

	local function centred(object: GuiObject)
		object.AnchorPoint = Vector2.new(0.5, 0.5)
		object.Position = UDim2.fromScale(0.5, 0.5)
	end

	-- the toy, with its trait and size cards in the corner
	local function toyArt(id: string, trait: string?, grown: string?)
		return function(well: Instance, size: number)
			local picture = ToyPreview.new(id, well, trait)
			picture.Size = UDim2.fromOffset(size, size)
			centred(picture)
			local badge, x = if compact then 26 else 40, 3
			for _, name in { `size_{grown or ""}`, `trait_{trait or ""}` } do
				local extra = CardPicture.new(name, badge, well)
				if extra then
					extra.Position, extra.ZIndex = UDim2.fromOffset(x, 3), 2
					x += badge + 3
				end
			end
		end
	end

	local function iconArt(name: string, hue: Color3?)
		return function(well: Instance, size: number)
			if hue then
				(well :: Frame).BackgroundColor3 = hue
			end
			centred(Icons.new(name, size, well))
		end
	end

	local function note(text: string)
		Ui.text({ Size = UDim2.new(1, -8, 0, 60), FontFace = Theme.Fonts.body, TextSize = if compact then 14 else 20,
			TextColor3 = C.soft, Text = text, Parent = body })
	end

	-- the trait or size color wins over the rarity color
	local function toyRim(toy: any): Color3
		local special = Traits.color(toy.trait, toy.size)
		return if special then rgb(special) else rarityColor(toy.rarity)
	end

	local pages: { [string]: (any) -> () } = {}

	function pages.toys(state: any)
		if not state.toy and #state.stash == 0 then
			note("No toys waiting. Win one from your claw machine.")
			return
		end
		grid()
		local function left(share: number): string
			return if share >= 0.999 then "Whole" else `{math.max(1, math.round(share * 100))}% left`
		end
		local toy = state.toy
		if toy then
			local share = toy.left / toy.total
			card(0, Traits.title(toy.name, toy.trait, toy.size), `On the pad • {left(share)}`, C.green, toyRim(toy),
				toyArt(toy.id, toy.trait, toy.size),
				"PUT AWAY", if #state.stash < state.stashMax then "violet" else "grey", function()
					actions.send("storeToy")
				end)
		end
		for i, record in state.stash do
			local worth = Traits.value(record.trait, record.size)
			local bonus = if worth ~= 1 then `x{worth} • ` else ""
			card(i, Traits.title(record.name, record.trait, record.size), `{bonus}{record.rarity} • {left(record.left)}`,
				C.soft, toyRim(record), toyArt(record.id, record.trait, record.size), if toy then "SWAP IN" else "SMASH", "lime", function()
					actions.send("placeToy", record.slot)
					actions.close()
				end)
		end
		for i = #state.stash + 1, state.stashMax do
			empty(i, "Free spot")
		end
	end

	function pages.bags(state: any)
		grid()
		for i, bag in Bags.List do
			local owned = i <= state.bags
			local label, face, act = "LOCKED", "grey", nil :: (() -> ())?
			local own = `bag_{i}` -- each bag has its own picture once the icon sheet has it
			local picture = if Icons.ready(own) then own else "bag"
			local line = `{bag.capacity} parts • reach {bag.reach}`
			if i == state.bag then
				label = "WEARING"
			elseif owned then
				if bag.capacity >= state.bagVoxels then
					label, face, act = "WEAR", "cyan", function()
						actions.send("equipBag", i)
					end
				else
					label = "SELL FIRST"
				end
			elseif i == state.bags + 1 then
				local cost = bag.cost
				if state.coins >= cost then
					label, face, act = `BUY {Ui.number(cost)}`, "yellow", function()
						actions.send("buy", "bag")
					end
				else
					label = `{Ui.number(cost)} COINS`
				end
			end
			card(i, bag.name, line, C.soft, if i == state.bag then C.gold else C.edge,
				iconArt(if owned then picture else "lock", rgb(bag.color)), label, face, act)
		end
	end

	function pages.tools(state: any)
		grid()
		local order = 0
		for _, tool in Tools.List do
			if tool.cost == 0 or state.tools[tool.id] then
				order += 1
				local holding = actions.held() == tool.id
				card(order, tool.name, `Power x{tool.power}`, C.soft, if holding then C.gold else C.edge,
					iconArt(tool.id), if holding then "IN HAND" else "EQUIP", if holding then "grey" else "cyan", function()
						actions.equip(tool.id)
						draw(last)
					end)
			end
		end
	end

	function pages.parts(state: any)
		local bag = Bags.List[state.bag]
		local row = Ui.card({ Size = UDim2.new(1, -8, 0, if compact then 150 else 220), Parent = body }, C.gold)
		local art = if compact then 90 else 150
		Icons.new("bag", art, row).Position = UDim2.new(0, 14, 0.5, -art / 2)
		local x = art + 36
		local function text(y: number, size: number, color: Color3, value: string)
			Ui.text({ Position = UDim2.fromOffset(x, y), Size = UDim2.new(1, -x - 14, 0, size + 10), TextSize = size,
				TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, Text = value, Parent = row })
		end
		local step = if compact then 32 else 46
		local first = if compact then 14 else 24
		text(first, if compact then 20 else 32, C.cream, bag.name)
		text(first + step, if compact then 16 else 24, C.text,
			`{math.floor(state.bagVoxels + 1e-6)} of {state.capacity} parts`)
		text(first + step * 2, if compact then 16 else 24, C.gold,
			`Worth {Ui.number(math.floor(state.bagValue))} coins at the counter`)
		local _back, set = Ui.bar(row, UDim2.fromOffset(x, first + step * 3 + 4),
			UDim2.new(1, -x - 24, 0, if compact then 12 else 18), "cyan")
		set(state.bagVoxels / state.capacity, if state.bagVoxels >= state.capacity then "red" else "cyan")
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
		local scroll = body.CanvasPosition
		kit.clear(body)
		for _, child in body:GetChildren() do
			if child:IsA("UIGridLayout") then
				child:Destroy()
			end
		end
		pages[tab](state)
		body.CanvasPosition = scroll
	end

	return { name = "items", root = window, draw = draw }
end

return Inventory
