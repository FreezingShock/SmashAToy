-- The book's pixel panels: an ink outline, a colored border with stepped corners, a face, and a
-- darker bar along the bottom. Every item, drawer and benefit in the book is one of these.
local Icons = require(script.Parent.Icons)
local Pixel = require(script.Parent.Pixel)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BookParts = {}

export type Panel = {
	root: Frame, -- put what goes on it in here, at ZIndex 2 or more
	paint: (border: Color3, face: Color3) -> (),
}

export type Benefit = {
	label: string,
	value: string,
	icon: string,
	hue: string, -- a name in Theme.Faces
}

-- `lip` is how tall the darker bar is, `block` the size of one pixel step
function BookParts.panel(props: { [string]: any }, border: Color3, face: Color3, lip: number, block: number): Panel
	local root = Ui.clear(props)
	local function layer(inset: number, color: Color3): (Color3) -> ()
		local _, paint = Pixel.box({ Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2),
			Parent = root }, color, block, Pixel.Corner)
		return paint
	end
	layer(0, C.ink)
	local rim = layer(block, border)
	local fill = layer(block * 2, face)
	local edge = block * 2
	local _, paintBar = Pixel.foot({ Name = "Lip", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, edge, 1, -edge),
		Size = UDim2.new(1, -edge * 2, 0, lip), Parent = root }, lip, block)
	local shine = Ui.box({ Name = "Shine", Position = UDim2.fromOffset(edge + block * 2, edge),
		Size = UDim2.new(1, -edge * 2 - block * 4, 0, math.max(2, block - 1)), BackgroundTransparency = 0.55, Parent = root })
	-- the border's inner steps again, over the face: whatever is put in a panel is square, and would hide them
	local steps = Ui.clear({ Name = "Steps", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 1, -edge * 2),
		ZIndex = 3, Parent = root })
	BookParts.corners(steps, border, block, { "tl", "tr", "bl", "br" })
	local function paint(newBorder: Color3, newFace: Color3)
		for _, step in steps:GetChildren() do
			(step :: Frame).BackgroundColor3 = newBorder
		end
		rim(newBorder)
		fill(newFace)
		paintBar(newFace:Lerp(C.ink, 0.45))
		shine.BackgroundColor3 = newBorder
	end
	paint(border, face)
	return { root = root, paint = paint }
end

-- Draws a panel's corner steps on top of `over`: `where` names the corners of `over` that sit in the panel's
-- face ("tl", "tr", "bl", "br"). A panel does this for what is inside it; call it for a square thing that
-- lies over a panel from outside, such as a picture beside it.
function BookParts.corners(over: GuiObject, border: Color3, block: number, where: { string })
	for _, corner in where do
		local x, y = if string.sub(corner, 2) == "r" then 1 else 0, if string.sub(corner, 1, 1) == "b" then 1 else 0
		-- two steps, the longer one against the panel's top or bottom
		for row = 0, 1 do
			Ui.box({ Name = "Step", AnchorPoint = Vector2.new(x, y), Position = UDim2.new(x, 0, y, row * block * (1 - 2 * y)),
				Size = UDim2.fromOffset((2 - row) * block, block), BackgroundColor3 = border, ZIndex = 8, Parent = over })
		end
	end
end

-- Draws a panel's border again over what fills its face from edge to edge, 1 px over it on every side. Scaled
-- to a screen, two things that touch can round to a pixel apart: the border then hides the gap, and nothing
-- square shows past its stepped corners.
function BookParts.over(root: Frame, border: Color3, block: number, zIndex: number): Frame
	local over = Ui.clear({ Name = "Over", Size = UDim2.fromScale(1, 1), ZIndex = zIndex, Parent = root })
	for side = 0, 1 do
		local dir = 1 - 2 * side
		Ui.box({ Name = "Side", AnchorPoint = Vector2.new(side, 0), Position = UDim2.new(side, block * dir, 0, block * 3), Size = UDim2.new(0, block, 1, -block * 6), BackgroundColor3 = border, Parent = over })
		Ui.box({ Name = "Side", AnchorPoint = Vector2.new(0, side), Position = UDim2.new(0, block * 3, side, block * dir), Size = UDim2.new(1, -block * 6, 0, block), BackgroundColor3 = border, Parent = over })
		for down = 0, 1 do
			-- the outline's own pixels outside each corner
			local at = 1 - 2 * down
			Ui.box({ Name = "Out", AnchorPoint = Vector2.new(side, down), Position = UDim2.new(side, block * dir, down, block * at), Size = UDim2.fromOffset(block * 2, block), BackgroundColor3 = C.ink, Parent = over })
			Ui.box({ Name = "Out", AnchorPoint = Vector2.new(side, down), Position = UDim2.new(side, block * dir, down, block * 2 * at), Size = UDim2.fromOffset(block, block), BackgroundColor3 = C.ink, Parent = over })
		end
	end
	local face = Ui.clear({ Name = "Corners", Position = UDim2.fromOffset(block * 2, block * 2), Size = UDim2.new(1, -block * 4, 1, -block * 4), Parent = over })
	BookParts.corners(face, border, block, { "tl", "tr", "bl", "br" })
	return over
end

-- a number that shrinks to stay inside its box, however long it gets
local function value(parent: Instance, position: UDim2, size: UDim2, textSize: number, text: string)
	local label = Ui.text({ Name = "Value", Position = position, Size = size, FontFace = Theme.Fonts.value, TextSize = textSize,
		TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true, Text = text, ZIndex = 3,
		Parent = parent })
	Ui.make("UITextSizeConstraint", { MaxTextSize = Ui.valueSize(textSize), MinTextSize = 6, Parent = label })
	Theme.outline(label, nil, 0.08)
end

-- one thing a toy, tool, machine or trait gives: its picture, its name and its number
function BookParts.benefit(parent: Instance, position: UDim2, width: number, height: number, info: Benefit): Frame
	local color = Theme.Faces[info.hue][1]
	local small, large = height < 40, height >= 60
	local panel = BookParts.panel({ Name = "Benefit_" .. info.label, Position = position, Size = UDim2.fromOffset(width, height),
		Parent = parent }, color, color:Lerp(C.ink, 0.72), if small then 4 elseif large then 8 else 6, if large then 3 else 2)
	local icon = if small then 22 elseif large then math.floor(math.min(height - 22, width * 0.36)) else 30
	local left = 6
	if Icons.ready(info.icon) then
		local picture = Icons.new(info.icon, icon, panel.root)
		picture.Position = UDim2.fromOffset(if large then 10 else 5, math.floor((height - icon) / 2) - (if large then 3 else 1))
		picture.ZIndex = 3
		left = icon + (if large then 20 else 8)
	end
	local top = math.floor(height * 0.4)
	local name = Ui.text({ Name = "Name", Position = UDim2.fromOffset(left, if small then 3 elseif large then 7 else 4), Size = UDim2.new(1, -left - 5, 0, top - 2),
		FontFace = Theme.Fonts.button, TextSize = if small then 12 elseif large then 17 else 13, TextColor3 = color:Lerp(C.text, 0.45),
		TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
		Text = string.upper(info.label), ZIndex = 3, Parent = panel.root })
	if not large then
		-- as large as the narrow row has room for, and never cut
		name.TextScaled = true
		Ui.make("UITextSizeConstraint", { MaxTextSize = if small then 12 else 13, MinTextSize = 8, Parent = name })
	end
	value(panel.root, UDim2.fromOffset(left, top), UDim2.new(1, -left - 6, 1, -top - (if large then 10 else 4)), if small then 16 elseif large then 28 else 19, info.value)
	return panel.root
end

return BookParts
