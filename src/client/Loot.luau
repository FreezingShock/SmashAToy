-- YOU GET on an item's page and on a pop-up deal's whole screen: a ribbon, then a tile for each thing, the picture big, the amount the loudest
-- words on it and a few small ones on the bar under it. How long it lasts is said once, on the ribbon.
local Anim = require(script.Parent.Anim)
local BookParts = require(script.Parent.BookParts)
local Icons = require(script.Parent.Icons)
local Pixel = require(script.Parent.Pixel)
local Rich = require(script.Parent.Rich)
local Shine = require(script.Parent.Shine)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Loot = {}

-- what goes on the ribbon instead of a tile of its own
local function tag(info: BookParts.Benefit): string?
	if info.label == "Lasts" then
		return `LASTS {info.value}`
	elseif info.label == "Yours" then
		return `YOURS {info.value}`
	end
	return nil
end

local function line(parent: Instance, name: string, position: UDim2, size: UDim2, font: Font, textSize: number, color: Color3, text: string): TextLabel
	local label = Ui.text({ Name = name, Position = position, Size = size, FontFace = font, TextSize = textSize, TextColor3 = color,
		TextScaled = true, Text = text, ZIndex = 4, Parent = parent })
	Ui.make("UITextSizeConstraint", { MaxTextSize = textSize, MinTextSize = 8, Parent = label })
	Theme.outline(label, nil, 0.11)
	return label
end

-- words that are levelled with the same words on the other tiles, and the room they have
type Words = { label: TextLabel, width: number, height: number }

-- One size for all of them: the largest at which the longest still fits its own box. `advance` is how wide the
-- font's letters are next to their size; `value` is for the amounts' font, which Ui.value sizes and sits.
local function level(list: { Words }, advance: number, value: boolean?): number
	local size = math.huge
	for _, words in list do
		size = math.min(size, words.height, words.width / (utf8.len(words.label.Text) :: number * advance))
	end
	for _, words in list do
		local label = words.label
		label.TextScaled, label.TextWrapped = false, false;
		(label:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint):Destroy()
		if value then
			Ui.value(label, math.max(8, math.floor(size)))
		else
			label.TextSize = math.max(8, math.floor(size))
		end
	end
	return math.floor(size)
end

-- the heading: the words, a gold rule out to the right, and the tag at its end
local function ribbon(holder: Frame, width: number, height: number, text: string, info: BookParts.Benefit?)
	local block = if height < 24 then 2 else 3
	local size = height - 2
	local heading = line(holder, "Heading", UDim2.fromOffset(0, 0), UDim2.fromOffset(math.ceil(size * 0.52 * #text), height), Theme.Fonts.button, size, C.text, text)
	heading.TextXAlignment = Enum.TextXAlignment.Left
	Theme.gradient(heading, { C.text, Theme.Faces.yellow[2], Theme.Faces.yellow[1] })
	local left = heading.Size.X.Offset + block * 3
	local right = width
	if info then
		local said = string.upper(tag(info) :: string)
		local tall = height + block
		local wide = math.ceil(tall * 1.1 + #said * size * 0.42)
		local hue = Theme.Faces[info.hue][1]
		local chip = BookParts.panel({ Name = "Tag", Position = UDim2.fromOffset(width - wide, -block // 2), Size = UDim2.fromOffset(wide, tall), ZIndex = 3, Parent = holder },
			hue, hue:Lerp(C.ink, 0.6), block * 2, block)
		local icon = Icons.new(info.icon, tall - block * 2, chip.root)
		icon.Position, icon.ZIndex = UDim2.fromOffset(block * 3, block), 4
		line(chip.root, "Text", UDim2.fromOffset(tall + block * 2, block), UDim2.new(1, -tall - block * 5, 1, -block * 2), Theme.Fonts.button, size - 3, C.text, said)
		right = width - wide - block * 3
	end
	for i, step in { { 0, Theme.Faces.yellow[1], 0 }, { block, Theme.Faces.yellow[3], block * 2 } } do
		Ui.box({ Name = "Rule" .. i, Position = UDim2.fromOffset(left + step[3] :: number, height // 2 - block + step[1] :: number),
			Size = UDim2.fromOffset(math.max(0, right - left - (step[3] :: number) * 2), block), BackgroundColor3 = step[2] :: Color3, ZIndex = 3, Parent = holder })
	end
end

-- One tile. A `tall` one stacks picture, amount and words, and a `wide` one puts the picture left of the amount;
-- both have the words on the bar underneath. A `grid` one, among three or more, puts the picture left and the
-- amount over the words. `alone` centers picture and amount as a group, bigger.
local function tile(parent: Instance, x: number, y: number, width: number, height: number, info: BookParts.Benefit, look: string, shine: Shine.Group, order: number, amounts: { Words }, names: { Words }): Frame
	local face = Theme.Faces[info.hue]
	local hue = face[1]
	local small = height < 80
	local block = if small then 2 else 3
	local grid = look == "grid"
	local caption = if grid then block * 2 else math.clamp(math.floor(height * (if look == "tall" then 0.2 else 0.3)), 13, if look == "tall" then 34 else 40)
	local panel = BookParts.panel({ Name = "Benefit_" .. info.label, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height), ZIndex = 3, Parent = parent },
		hue, hue:Lerp(C.ink, 0.74), caption, block)
	local root = panel.root
	local edge = block * 2
	-- light coming down the face behind the picture
	local light = Ui.box({ Name = "Light", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 1, -edge * 2 - caption), BackgroundColor3 = hue, Parent = root })
	Ui.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.55, 1), Parent = light })
	-- a phone's grid tile is short, so it gives half its padding to the words
	local pad = if grid and small then block else edge
	local body = height - pad * 2 - (if grid then 0 else caption)

	local amountArea, amountAt, iconSize, iconAt
	if look == "alone" then
		local amount = math.clamp(math.floor(body * 0.8), 22, 120)
		iconSize = math.floor(math.min(body * 0.9, width * 0.32))
		local gap = block * 5
		local words = math.min(width - edge * 2 - iconSize - gap * 3, math.ceil(#info.value * amount * 0.55))
		local left = (width - iconSize - gap - words) // 2
		iconAt = UDim2.fromOffset(left, edge + (body - iconSize) // 2)
		amountAt, amountArea = UDim2.fromOffset(left + iconSize + gap, edge + (body - amount) // 2), UDim2.fromOffset(words, amount)
	elseif look == "tall" then
		local amount = math.clamp(math.floor(body * 0.34), 18, 72)
		iconSize = math.floor(math.min(body - amount - block * 3, width * 0.8))
		local top = edge + math.max(0, (body - iconSize - amount - block) // 2)
		iconAt = UDim2.fromOffset((width - iconSize) // 2, top)
		amountAt, amountArea = UDim2.fromOffset(edge + block, top + iconSize + block), UDim2.fromOffset(width - (edge + block) * 2, amount)
	else
		iconSize = math.floor(math.min(body - block, width * (if grid then 0.32 else 0.27)))
		iconAt = UDim2.fromOffset(edge + block, pad + (body - iconSize) // 2)
		local left = edge + block * 3 + iconSize
		local share = if not grid then 0.8 elseif small then 0.56 else 0.62
		local amount = math.clamp(math.floor(body * share), 16, 72)
		amountAt, amountArea = UDim2.fromOffset(left, pad + (if grid then 0 else (body - amount) // 2)), UDim2.fromOffset(width - left - edge - block, amount)
	end
	-- the picture's own glow: stepped squares, brighter toward the middle
	for i, spread in { 1, 0.74 } do
		local size = math.floor(iconSize * spread)
		Pixel.box({ Name = "Glow" .. i, Position = iconAt + UDim2.fromOffset((iconSize - size) // 2, (iconSize - size) // 2), Size = UDim2.fromOffset(size, size),
			ZIndex = 2, Parent = root }, hue:Lerp(C.ink, if i == 1 then 0.55 else 0.35), math.max(2, size // 8))
	end
	local picture = Icons.new(info.icon, iconSize, root)
	picture.Position, picture.ZIndex = iconAt, 4

	local value = line(root, "Value", amountAt, amountArea, Theme.Fonts.value, amountArea.Y.Offset, C.text, info.value)
	table.insert(amounts, { label = value, width = amountArea.X.Offset, height = math.floor(amountArea.Y.Offset * (if grid and small then 0.95 else 0.82)) })
	Theme.gradient(value, { C.text, C.text, face[2] })
	-- the words: on the bar underneath, or in a grid tile under the amount
	local at = if grid then amountAt + UDim2.fromOffset(0, amountArea.Y.Offset) else UDim2.new(0, edge + block, 1, -edge - caption + block // 2)
	local area = if grid then UDim2.fromOffset(amountArea.X.Offset, body - amountArea.Y.Offset) else UDim2.new(1, -(edge + block) * 2, 0, caption - block)
	local name = line(root, "Name", at, area, Theme.Fonts.button, 16, face[2], string.upper(info.label))
	table.insert(names, { label = name, width = if grid then amountArea.X.Offset else width - (edge + block) * 2,
		height = if grid then area.Y.Offset else math.floor(caption * 0.82) })
	shine.glint(root, { every = 4.2, delay = order * 0.25, zIndex = 5, strength = 0.35 })
	if not small and width > 200 then
		shine.sparkles(root, { count = 3, color = Rich.tone(info.hue), size = 16 })
	end
	return root
end

-- Draws the ribbon and the tiles into `width` by `space`; returns the height taken. One or two sit side by
-- side; three or more go two to a row, and an odd first one takes a row to itself.
function Loot.draw(parent: Instance, y: number, width: number, space: number, heading: string, list: { BookParts.Benefit }, compact: boolean): number
	local holder = Ui.clear({ Name = "Loot", Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(width, space), ZIndex = 3, Parent = parent })
	local shine = Shine.group(holder)
	local things: { BookParts.Benefit } = {}
	local said: BookParts.Benefit? = nil
	for _, info in list do
		if tag(info) then
			said = info
		else
			table.insert(things, info)
		end
	end
	local tight = compact and #things > 2 -- two rows on a phone want every pixel
	local high = if tight then 15 elseif compact then 18 else 30
	ribbon(holder, width, high, heading, said)
	local top = high + (if tight then 3 elseif compact then 5 else 12)
	local count = #things
	if count == 0 then
		holder.Size = UDim2.fromOffset(width, high)
		return high
	end
	local across = math.min(count, 2)
	local odd = count > 2 and count % 2 == 1
	local rows = math.ceil(count / across)
	local gap = if tight then 4 elseif compact then 6 else 10
	local tallest = if compact then 110 elseif count > 2 then 110 else 250
	local height = math.min(tallest, (space - top - gap * (rows - 1)) // rows)
	local each = (width - gap * (across - 1)) // across
	local tiles: { GuiObject } = {}
	local amounts: { Words }, names: { Words } = {}, {}
	for i, info in things do
		local slot = if odd then i else i - 1 -- an odd first one fills the first two places
		if odd and i == 1 then
			slot = 0
		end
		local column, row = slot % across, slot // across
		local wide = if odd and i == 1 then width elseif column == across - 1 then width - column * (each + gap) else each
		local look = if count == 1 then "alone" elseif count > 2 then "grid" elseif height >= 130 then "tall" else "wide"
		table.insert(tiles, tile(holder, column * (each + gap), top + row * (height + gap), wide, height, info, look, shine, i, amounts, names))
	end
	local amount = level(amounts, 0.66, true)
	-- the words under an amount stay well under it
	for _, words in names do
		words.height = math.min(words.height, math.max(if tight then 18 else 14, math.floor(amount * Theme.Value.size * 0.45)))
	end
	level(names, 0.47)
	Anim.stagger(tiles, { delay = 0.1 })
	local taken = top + rows * (height + gap) - gap
	holder.Size = UDim2.fromOffset(width, taken)
	return taken
end

return Loot
