-- YOU GET on an item's page: a ribbon, then a tile for each thing, the picture big, the amount the loudest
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

-- One tile. A tall one stacks picture, amount and words; a wide one puts the picture at the left, and one that
-- is `alone` centers the two as a group, bigger.
local function tile(parent: Instance, x: number, y: number, width: number, height: number, info: BookParts.Benefit, alone: boolean, shine: Shine.Group, order: number): Frame
	local face = Theme.Faces[info.hue]
	local hue = face[1]
	local small = height < 80
	local block = if small then 2 else 3
	local tall = height >= 130 or width < height * 1.5
	local caption = math.clamp(math.floor(height * (if tall then 0.2 else 0.3)), 13, if tall then 34 else 40)
	local panel = BookParts.panel({ Name = "Benefit_" .. info.label, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height), ZIndex = 3, Parent = parent },
		hue, hue:Lerp(C.ink, 0.74), caption, block)
	local root = panel.root
	local edge = block * 2
	-- light coming down the face behind the picture
	local light = Ui.box({ Name = "Light", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 1, -edge * 2 - caption), BackgroundColor3 = hue, Parent = root })
	Ui.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.55, 1), Parent = light })
	local body = height - edge * 2 - caption

	local amountArea, amountAt, iconSize, iconAt
	if alone then
		-- the picture and its amount side by side, as one group in the middle
		local amount = math.clamp(math.floor(body * 0.8), 22, 120)
		iconSize = math.floor(math.min(body * 0.9, width * 0.32))
		local gap = block * 5
		local words = math.min(width - edge * 2 - iconSize - gap * 3, math.ceil(#info.value * amount * 0.45))
		local left = (width - iconSize - gap - words) // 2
		iconAt = UDim2.fromOffset(left, edge + (body - iconSize) // 2)
		amountAt, amountArea = UDim2.fromOffset(left + iconSize + gap, edge + (body - amount) // 2), UDim2.fromOffset(words, amount)
	elseif tall then
		local amount = math.clamp(math.floor(body * 0.42), 18, 86)
		iconSize = math.floor(math.min(body - amount * 0.82, width * 0.82))
		local used = iconSize + math.floor(amount * 0.82)
		local top = edge + math.max(0, (body - used) // 2)
		iconAt = UDim2.fromOffset((width - iconSize) // 2, top)
		amountAt, amountArea = UDim2.fromOffset(edge + block, top + used - amount), UDim2.fromOffset(width - (edge + block) * 2, amount)
	else
		iconSize = math.floor(math.min(body - 2, width * 0.3))
		local amount = math.clamp(math.floor(body * 0.8), 18, 72)
		iconAt = UDim2.fromOffset(edge + block * 2, edge + (body - iconSize) // 2)
		local left = edge + block * 4 + iconSize
		amountAt, amountArea = UDim2.fromOffset(left, edge + (body - amount) // 2), UDim2.fromOffset(width - left - edge - block * 2, amount)
	end
	-- the picture's own glow: stepped squares, brighter toward the middle
	for i, spread in { 1.12, 0.82 } do
		local size = math.floor(iconSize * spread)
		Pixel.box({ Name = "Glow" .. i, Position = iconAt + UDim2.fromOffset((iconSize - size) // 2, (iconSize - size) // 2), Size = UDim2.fromOffset(size, size),
			ZIndex = 2, Parent = root }, hue:Lerp(C.ink, if i == 1 then 0.55 else 0.35), math.max(2, size // 8))
	end
	local picture = Icons.new(info.icon, iconSize, root)
	picture.Position, picture.ZIndex = iconAt, 4

	local value = line(root, "Value", amountAt, amountArea, Theme.Fonts.value, Ui.valueSize(math.floor(amountArea.Y.Offset / 1.05)), C.text, info.value)
	Theme.gradient(value, { C.text, C.text, face[2] })
	line(root, "Name", UDim2.new(0, edge + block, 1, -edge - caption + block // 2), UDim2.new(1, -(edge + block) * 2, 0, caption - block), Theme.Fonts.button,
		math.floor(caption * 0.82), face[2], string.upper(info.label))

	shine.glint(root, { every = 4.2, delay = order * 0.25, zIndex = 5, strength = 0.35 })
	if not small and width > 200 then
		shine.sparkles(root, { count = 3, color = Rich.tone(info.hue), size = 16 })
	end
	return root
end

-- Draws the ribbon and the tiles into `width` by `space`; returns the height taken. One row holds up to
-- four; more wrap onto a second.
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
	local high = if compact then 18 else 30
	ribbon(holder, width, high, heading, said)
	local top = high + (if compact then 5 else 12)
	local count = #things
	if count == 0 then
		holder.Size = UDim2.fromOffset(width, high)
		return high
	end
	local across = if count > 4 then math.ceil(count / 2) else count
	local rows = math.ceil(count / across)
	local gap = if compact then 6 else 10
	local tallest = if compact then 110 else 250
	local height = math.min(tallest, (space - top - gap * (rows - 1)) // rows)
	local each = (width - gap * (across - 1)) // across
	local tiles: { GuiObject } = {}
	for i, info in things do
		local column, row = (i - 1) % across, (i - 1) // across
		local wide = if i == count then width - column * (each + gap) else each
		table.insert(tiles, tile(holder, column * (each + gap), top + row * (height + gap), wide, height, info, count == 1, shine, i))
	end
	Anim.stagger(tiles, { delay = 0.1 })
	local taken = top + rows * (height + gap) - gap
	holder.Size = UDim2.fromOffset(width, taken)
	return taken
end

return Loot
