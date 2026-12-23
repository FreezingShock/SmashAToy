-- One line of a list of numbers: a picture in its own well, what it is, and how much, in a pixel frame.
-- Every hover card draws its rows here, and so do the windows that list the same numbers.
--   local row = StatRow.new(parent, { height = 33, width = 270, color = C.gold })
--   row.write({ icon = "coin", name = "You have", value = "1,250" })     again for new words: it updates in place
-- Its frame has the color of its value where that says something (Epic, ready to buy), else its icon's.
-- A value may hold pictures: "{coin} 1,250". `StatRow.frame` is the empty frame, for a line of something else.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local Amount = require(script.Parent.Amount)
local Icons = require(script.Parent.Icons)
local Pixel = require(script.Parent.Pixel)
local Rich = require(script.Parent.Rich)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local StatRow = {}

export type Row = {
	icon: string?,
	name: string,
	value: string, -- may hold pictures and rich text; with none, the name has the row and its color
	unit: string?, -- a picture right before the value, as in Amount.Icons; left out when it is the row's own icon
	color: Color3?, -- of the value and the frame; cream and the icon's color when left out
	gain: string?, -- how it changes or compares, green, or red when `good` is false
	good: boolean?,
}
export type Spec = {
	height: number, -- the words and pictures follow from it
	width: number, -- how wide it is, so a long value can shrink clear of its name
	color: Color3, -- of the frame when neither the value nor the icon has one
	props: { [string]: any }?, -- of the row; as wide as its parent when they say nothing
}
export type Line = { root: Frame, write: (row: Row) -> () }

StatRow.Height = { desktop = 33, phone = 23 } -- in a hover card
StatRow.Gap = { desktop = 2, phone = 1 }

-- One line of words and pictures. Returns what writes it; the same words again do nothing.
function StatRow.flow(parent: Instance, props: { [string]: any }, size: number, font: Font, align: Enum.HorizontalAlignment, outline: number?): (text: string, color: Color3, fit: number?) -> ()
	local holder = Ui.clear(props)
	holder.Parent = parent
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = align,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, math.max(2, math.floor(size / 4))), Parent = holder })
	local said = ""
	return function(text, color, fit)
		local real = math.floor(size * (fit or 1))
		local key = `{text}{color:ToHex()}{real}`
		if key == said then
			return
		end
		said = key
		for _, child in holder:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local order = 0
		local function words(piece: string)
			local trimmed = string.match(piece, "^%s*(.-)%s*$") :: string
			if trimmed ~= "" then
				order += 1
				local label = Ui.text({ Name = "Words", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false, RichText = true,
					FontFace = font, TextSize = real, TextColor3 = color, Text = trimmed, LayoutOrder = order, Parent = holder })
				if outline then
					Theme.outline(label, nil, outline)
				end
			end
		end
		local from = 1
		while true do
			local first, last, name = string.find(text, "{([%w_]+)}", from)
			if not first then
				break
			end
			words(string.sub(text, from, first - 1))
			order += 1
			Icons.new(name :: any, math.floor(real * 1.35), holder).LayoutOrder = order
			from = last :: number + 1
		end
		words(string.sub(text, from))
	end
end

-- An ink outline, a lit border in `color`, a face with a shine on top and a dark lip below.
-- `block` is the size of one pixel. Returns it and what gives it another color.
function StatRow.frame(props: { [string]: any }, color: Color3, block: number): (Frame, (Color3) -> ())
	local root = Pixel.box(props, C.ink, block)
	local function inside(inset: number): { [string]: any }
		return { Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2), Parent = root }
	end
	local _, rim = Pixel.box(inside(block), C.ink, block, { 1 })
	local face = Ui.box(inside(block * 2), 0)
	face.Name = "Face"
	local shine = Ui.box({ Name = "Shine", Size = UDim2.new(1, 0, 0, block), BackgroundTransparency = 0.7, Parent = face }, 0)
	local lip = Ui.box({ Name = "Lip", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, block), Parent = face }, 0)
	local painted: Color3? = nil
	local function paint(now: Color3)
		if now == painted then
			return
		end
		painted = now
		local fill = C.well:Lerp(now, 0.16)
		rim(now:Lerp(C.well, 0.3))
		face.BackgroundColor3, shine.BackgroundColor3, lip.BackgroundColor3 = fill, now, fill:Lerp(C.ink, 0.55)
	end
	paint(color)
	return root, paint
end

-- the color a row takes from its value or its icon
function StatRow.hue(row: Row): Color3?
	if row.color and row.color ~= C.text and row.color ~= C.cream then
		return row.color
	end
	local icon = row.icon or ""
	local kind, id = string.match(icon, "^(%l+)_(.+)$")
	if kind == "trait" or kind == "size" then
		local info: any = if kind == "size" then Traits.size(id) else Traits.get(id)
		return if info then Color3.fromRGB(info.color[1], info.color[2], info.color[3]) else nil
	elseif kind == "shard" then
		for name, info in Rarity.Info do
			if string.lower(name) == id then
				return Color3.fromRGB(info.trim[1], info.trim[2], info.trim[3])
			end
		end
	end
	return Theme.IconHues[icon]
end

-- how much smaller a value has to be to stay clear of its name; the letters are guessed, a little wide
local function fitOf(name: string, value: string, room: number, height: number): number
	local bare, pictures = string.gsub(string.gsub(value, "<[^>]*>", ""), "{[%w_]+}", "")
	local need = #bare * height * 0.26 + pictures * height * 0.75
	return math.clamp((room - #name * height * 0.2 - height * 0.5) / math.max(1, need), 0.65, 1)
end

function StatRow.new(parent: Instance, spec: Spec): Line
	local height = spec.height
	local block = if height >= 28 then 2 else 1
	local edge = block * 2
	local props = table.clone(spec.props or {})
	props.Name, props.Size, props.Parent = props.Name or "Row", props.Size or UDim2.new(1, 0, 0, height), parent
	local root, paintFrame = StatRow.frame(props, spec.color, block)

	-- the picture stands in a well at the left end, as tall as the face
	local side = height - edge * 2
	local well = Ui.box({ Name = "Well", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(0, side + block * 2, 1, -edge * 2), Visible = false, Parent = root }, 0)
	local wall = Ui.box({ Name = "Wall", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, block, 1, 0), Parent = well }, 0)
	local art = side - (if block > 1 then 1 else 0)
	local pad = math.floor(height * 0.24)
	local name = Ui.text({ Name = "Name", FontFace = Theme.Fonts.button, TextSize = math.floor(height * 0.54 + 0.5), TextWrapped = false, Text = "",
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2, Parent = root })
	Theme.outline(name, nil, 0.15)
	local write = StatRow.flow(root, { Name = "Value", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -edge - pad, 0, 0), Size = UDim2.new(1, -edge - pad, 1, 0), ZIndex = 2 },
		math.floor(height * 0.56 + 0.5), Theme.Fonts.value, Enum.HorizontalAlignment.Right, 0.14)

	local function paint(color: Color3)
		paintFrame(color)
		well.BackgroundColor3, wall.BackgroundColor3 = C.well:Lerp(color, 0.42), color:Lerp(C.well, 0.3)
	end
	paint(spec.color)
	local shown: string? = nil
	local left = 0
	local function place()
		left = edge + pad + (if shown then side + block * 2 else 0)
		name.Position, name.Size = UDim2.fromOffset(left, 0), UDim2.new(1, -left - edge, 1, 0)
	end
	place()
	return {
		root = root,
		write = function(row)
			if row.icon ~= shown then
				shown = row.icon
				local old = well:FindFirstChild("Icon")
				if old then
					old:Destroy()
				end
				well.Visible = shown ~= nil
				if shown then
					local icon = Icons.new(shown, art, well)
					icon.Name, icon.AnchorPoint, icon.Position = "Icon", Vector2.new(0.5, 0.5), UDim2.new(0.5, -block / 2, 0.5, 0)
				end
				place()
			end
			name.Text = string.upper(row.name)
			name.TextColor3 = if row.value == "" then row.color or C.text else C.text
			local unit = if row.unit and row.unit ~= "" then Amount.Icons[row.unit] or row.unit else nil
			local value = if unit and unit ~= row.icon then `\{{unit}} {row.value}` else row.value
			local said = if row.gain then `{value} {row.gain}` else value
			write(if row.gain then `{value} {Rich.paint(row.gain, if row.good == false then C.red else C.green)}` else value, row.color or C.cream,
				fitOf(row.name, said, spec.width - left - edge - pad, height))
			paint(StatRow.hue(row) or spec.color)
		end,
	}
end

return StatRow
