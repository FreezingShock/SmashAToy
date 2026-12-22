-- The one label of the game: a block-cut pixel tag with the thing's icon, its word and, when there is one,
-- its number in a dark socket. Rarity, trait, size, machine bonus, firsts, names and shop badges are all
-- kinds of it, so a change here reaches every screen (docs/reference/ui.md, "Labels").
--
--   Tag.new(row, Tag.rarity("Divine"), 22)
--   Tag.new(row, Tag.trait("candied"), 22)
--   local plate, set = Tag.new(row, { tag = "waiting", text = "2 toys waiting" }, 14)
--   set({ tag = "waiting", text = "No toys waiting", color = Theme.Faces.grey[1] })
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local Icons = require(script.Parent.Icons)
local Pixel = require(script.Parent.Pixel)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Tag = {}

export type Spec = {
	tag: string?, -- a name in KINDS
	text: string,
	value: string?, -- a number or odds, in the socket on the right
	color: Color3?, -- instead of the kind's
	icon: string?, -- instead of the kind's
	pips: number?, -- little gems along the top: the rarity's step on the ladder
	sparkle: boolean?,
	upper: boolean?, -- false keeps the words as written
}

-- what each kind looks like when the spec says nothing else
local KINDS: { [string]: { color: Color3, icon: string?, sparkle: boolean? } } = {
	plain = { color = C.window },
	rarity = { color = C.blue },
	trait = { color = C.pink, sparkle = true },
	size = { color = C.blue },
	machine = { color = C.gold, icon = "machine" },
	new = { color = C.green, icon = "book", sparkle = true },
	first = { color = C.pink, icon = "trophy", sparkle = true },
	double = { color = Theme.Faces.violet[1], icon = "double", sparkle = true },
	worth = { color = C.gold, icon = "coin" },
	waiting = { color = C.blue, icon = "toys" },
	best = { color = C.gold, icon = "trophy", sparkle = true },
	boost = { color = Theme.Faces.cyan[3], icon = "timer" },
	deal = { color = Theme.Faces.pink[3], icon = "deal", sparkle = true },
	soon = { color = C.gold, icon = "lock" },
}

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

function Tag.rarity(name: string): Spec
	local info = Rarity.Info[name]
	local step = table.find(Rarity.Order, name) or 1
	return { tag = "rarity", text = name, color = rgb(info.trim), icon = ("shard_" .. string.lower(name)), pips = step,
		sparkle = step >= 5 }
end

local function extra(kind: string, key: string, info: any): Spec
	return { tag = kind, text = info.name, value = `1 in {Ui.number(info.oneIn)}`, color = rgb(info.color), icon = `{kind}_{key}` }
end

-- nil for a toy without one, so callers can pass whatever the toy carries
function Tag.trait(id: string?): Spec?
	local info = Traits.get(id)
	return if info then extra("trait", id :: string, info) else nil
end

function Tag.size(id: string?): Spec?
	local info = Traits.size(id)
	return if info then extra("size", id :: string, info) else nil
end

-- white words on every color, so the outline does the reading; the socket's words take the color
local function shades(color: Color3): (Color3, Color3, Color3)
	return color, color:Lerp(C.text, 0.55), color:Lerp(C.ink, 0.45)
end

-- a plus of five blocks
local function sparkle(parent: Instance, position: UDim2, block: number)
	for _, spot in { { 0, 0 }, { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
		Ui.box({ Name = "Sparkle", AnchorPoint = Vector2.new(0.5, 0.5), Position = position + UDim2.fromOffset(spot[1] * block, spot[2] * block),
			Size = UDim2.fromOffset(block, block), BackgroundColor3 = C.text, ZIndex = 3, Parent = parent }, 0)
	end
end

local function gems(parent: Instance, count: number, light: Color3, block: number)
	local side = block * 2
	local step = side + block + 1
	for i = 1, count do
		local x = (i - (count + 1) / 2) * step
		local rim = Ui.box({ Name = "Pip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, x, 0, 0),
			Size = UDim2.fromOffset(side + 2, side + 2), BackgroundColor3 = C.ink, ZIndex = 3, Parent = parent }, 0)
		Ui.box({ Position = UDim2.fromOffset(1, 1), Size = UDim2.fromOffset(side, side), BackgroundColor3 = if i == count then C.text else light,
			ZIndex = 3, Parent = rim }, 0)
	end
end

-- Returns the tag (which grows with its words) and a setter that redraws it for another spec.
function Tag.new(parent: Instance, spec: Spec?, size: number, height: number?): (Frame, (Spec) -> ())
	local tall = height or size + 14
	local block = if tall >= 30 then 3 else 2
	local root = Ui.clear({ Name = "Tag", Size = UDim2.fromOffset(0, tall), Parent = parent })
	-- the shape is its own layer, so the row's list does not place it too
	local plate = Ui.clear({ Name = "Shape", Size = UDim2.fromScale(1, 1), Parent = root })
	Pixel.box({ Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = plate }, C.ink, block)
	local _, rim = Pixel.box({ Position = UDim2.fromOffset(block, block), Size = UDim2.new(1, -block * 2, 1, -block * 2), ZIndex = 1,
		Parent = plate }, C.text, block, { 1 })
	local face = Ui.box({ Name = "Face", Position = UDim2.fromOffset(block * 2, block * 2), Size = UDim2.new(1, -block * 4, 1, -block * 4),
		BackgroundColor3 = C.window, Parent = plate }, 0)
	local lip = Ui.box({ Name = "Lip", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, block),
		Parent = face }, 0)
	-- a light along the top, and one glint block, so the face reads as a raised plate
	local shine = Ui.box({ Name = "Shine", Size = UDim2.new(1, 0, 0, block), BackgroundTransparency = 0.45, Parent = face }, 0)
	local deco = Ui.clear({ Name = "Deco", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = root })

	local row = Ui.clear({ Name = "Hug", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 4, Parent = root })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, math.max(3, math.floor(size / 4))), Parent = row })
	local pad = Ui.make("UIPadding", { Parent = row })
	local label = Ui.text({ Name = "Word", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		FontFace = Theme.Fonts.button, TextSize = size, LayoutOrder = 2, Parent = row })
	Theme.outline(label, nil, 0.14)
	local socket = Ui.box({ Name = "Socket", Size = UDim2.fromOffset(0, tall - block * 4), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.ink, LayoutOrder = 3, Visible = false, Parent = row }, 0)
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, block * 2), PaddingRight = UDim.new(0, block * 2), Parent = socket })
	local value = Ui.text({ Name = "Value", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		FontFace = Theme.Fonts.value, TextSize = math.max(9, math.floor(size * 0.85)), Parent = socket })

	-- the deco reaches past the shape, so the width comes from the words, not AutomaticSize
	Ui.hug(root, row, tall)

	local icon: GuiObject? = nil
	local shownIcon: string? = nil

	local function set(new: Spec)
		local kind = KINDS[new.tag or "plain"] or KINDS.plain
		local base, light, dark = shades(new.color or kind.color)
		rim(light)
		face.BackgroundColor3 = base
		lip.BackgroundColor3 = dark
		shine.BackgroundColor3 = light
		-- a plain tag holds a name; the others are small labels
		label.FontFace = if new.tag then Theme.Fonts.button else Theme.Fonts.name
		label.Text = if new.upper == false then new.text else string.upper(new.text)
		socket.Visible = new.value ~= nil
		value.Text = if new.value then string.upper(new.value) else ""
		value.TextColor3 = light

		local name = new.icon or kind.icon
		if name ~= shownIcon then
			if icon then
				icon:Destroy()
				icon = nil
			end
			shownIcon = name
			if name and Icons.ready(name) then
				-- a little taller than the face, so the picture reads at phone sizes
				local picture = Icons.new(name, tall - block, row)
				picture.LayoutOrder = 1
				icon = picture
			end
		end
		pad.PaddingLeft = UDim.new(0, if icon then block else block * 2 + 5)
		pad.PaddingRight = UDim.new(0, if new.value then block * 2 else block * 2 + 5)

		for _, child in deco:GetChildren() do
			child:Destroy()
		end
		if new.pips then
			gems(deco, new.pips, light, block)
		end
		if new.sparkle or (new.sparkle == nil and kind.sparkle) then
			sparkle(deco, UDim2.new(1, -block, 0, block), block)
		end
	end
	if spec then
		set(spec)
	end
	return root, set
end

return Tag
