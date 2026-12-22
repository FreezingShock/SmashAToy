-- How a tooltip looks: a block-cut card in the color of what it is about, with a lit header, rows of
-- numbers and a pointer. When it shows and where is Tooltip.luau's job.
--
-- Any line may carry pictures: "{coin} 1,250" draws the coin icon, by its name in Icons.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Pixel = require(script.Parent.Pixel)
local Rich = require(script.Parent.Rich)
local Shine = require(script.Parent.Shine)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local TooltipCard = {}

export type Row = {
	icon: string?,
	name: string,
	value: string, -- may hold pictures and rich text; with none, the name has the row and its color
	color: Color3?, -- of the value, cream when left out
	gain: string?, -- how it changes or compares, green, or red when `good` is false
	good: boolean?,
}
export type Tip = {
	title: string,
	kicker: string?, -- the small words over the title: what kind of thing it is
	icon: string?,
	toy: { id: string, trait: string?, unknown: boolean? }?, -- the toy itself instead of an icon; `unknown` only as a shadow
	count: string?, -- big, at the right end of the header
	-- its color, the first of these that is given: a rarity, a color, a face of Theme.Faces
	rarity: string?,
	color: Color3?,
	face: string?,
	glow: number?, -- how special it is, 1 to 7: from 3 its header glints, from 4 it sparkles, from 6 lights run round it. A rarity's own place when left out
	tags: { Tag.Spec }?,
	text: string?, -- a sentence or two, rich text
	bar: { share: number, face: string }?,
	rows: { Row }?,
	lines: { string }?, -- one line each, with pictures
	hint: string?, -- what a press does, in the strip at the bottom
}
export type Card = {
	root: Frame,
	size: () -> Vector2,
	point: (side: string, along: number) -> (), -- the side of its target the card is on, and where along its edge the pointer goes
	update: (tip: Tip) -> boolean, -- false when it needs another card
	arrive: (quick: boolean) -> (),
	leave: (done: () -> ()) -> (),
}

type Measures = { width: number, block: number, pad: number, header: number, icon: number, title: number, kicker: number, count: number,
	body: number, row: number, value: number, tag: number, gap: number, hint: number }
local DESKTOP: Measures = { width = 306, block = 3, pad = 11, header = 60, icon = 50, title = 22, kicker = 14, count = 26, body = 15, row = 27,
	value = 16, tag = 13, gap = 8, hint = 24 }
local PHONE: Measures = { width = 218, block = 2, pad = 7, header = 40, icon = 34, title = 15, kicker = 10, count = 18, body = 11, row = 19,
	value = 11, tag = 9, gap = 5, hint = 17 }

local function colorOf(tip: Tip): Color3
	local info = if tip.rarity then Rarity.Info[tip.rarity] else nil
	if info then
		return Color3.fromRGB(info.trim[1], info.trim[2], info.trim[3])
	end
	return tip.color or Theme.Faces[tip.face or "violet"][1]
end

local function glowOf(tip: Tip): number
	return tip.glow or (if tip.rarity then table.find(Rarity.Order, tip.rarity) or 1 else 1)
end

-- changes when the card has to be built again; everything else is updated in place
local function shapeOf(tip: Tip): string
	local parts = { colorOf(tip):ToHex(), tostring(glowOf(tip)), tip.icon or "", tip.kicker or "", tip.hint or "", tostring(tip.count ~= nil),
		tostring(tip.text ~= nil), tostring(tip.bar ~= nil), tostring(#(tip.lines or {})) }
	if tip.toy then
		table.insert(parts, `{tip.toy.id}:{tip.toy.trait or ""}:{tip.toy.unknown == true}`)
	end
	for _, row in tip.rows or {} do
		table.insert(parts, `{row.icon or ""}/{row.name}`)
	end
	for _, tag in tip.tags or {} do
		table.insert(parts, `{tag.text}={tag.value or ""}`)
	end
	return table.concat(parts, "|")
end

-- One line of words and pictures. Returns what writes it; the same words again do nothing.
local function flow(parent: Instance, props: { [string]: any }, size: number, font: Font, align: Enum.HorizontalAlignment): (string, Color3) -> ()
	local holder = Ui.clear(props)
	holder.Parent = parent
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = align,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, math.max(2, math.floor(size / 4))), Parent = holder })
	local said = ""
	return function(text, color)
		local key = text .. color:ToHex()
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
				Ui.text({ Name = "Words", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false, RichText = true,
					FontFace = font, TextSize = size, TextColor3 = color, Text = trimmed, LayoutOrder = order, Parent = holder })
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
			Icons.new(name :: any, math.floor(size * 1.35), holder).LayoutOrder = order
			from = last :: number + 1
		end
		words(string.sub(text, from))
	end
end

-- how tall a sentence is before Roblox has drawn it; the true height replaces it
local function guess(text: string, size: number, width: number): number
	local bare = string.gsub(text, "<[^>]*>", "")
	return math.ceil(#bare * size * 0.37 / width) * size
end

-- the stepped pointer: ink around the rim's color, on the edge that faces the target
local function pointer(root: Frame, block: number, light: Color3): (string, number, Vector2) -> ()
	local holder = Ui.clear({ Name = "Pointer", ZIndex = 5, Parent = root })
	local drawn = ""
	return function(side, along, size)
		local upright = side == "right" or side == "left" -- the card is beside its target, so the pointer is on a side edge
		if drawn ~= side then
			drawn = side
			holder:ClearAllChildren()
			local away = if side == "right" or side == "bottom" then -1 else 1
			local function slab(out: number, long: number, color: Color3, layer: number)
				-- `out` blocks past the edge of the card
				local at = if away < 0 then -out * block else (out - 1) * block
				local half = -long * block / 2
				Ui.box({ Name = "Slab", Position = if upright then UDim2.fromOffset(at, half) else UDim2.fromOffset(half, at),
					Size = if upright then UDim2.fromOffset(block, long * block) else UDim2.fromOffset(long * block, block),
					BackgroundColor3 = color, ZIndex = layer, Parent = holder }, 0)
			end
			for i = 0, 2 do
				slab(i + 1, 7 - i * 2, C.ink, 1)
				slab(i, 5 - i * 2, light, 2)
			end
		end
		local long = if upright then size.Y else size.X
		-- clear of the cut corners
		local spot = math.round(math.clamp(along * long, block * 7, long - block * 7))
		holder.Position = if side == "right" then UDim2.new(0, 0, 0, spot) elseif side == "left" then UDim2.new(1, 0, 0, spot)
			elseif side == "bottom" then UDim2.new(0, spot, 0, 0) else UDim2.new(0, spot, 1, 0)
	end
end

function TooltipCard.new(parent: Instance, tip: Tip, compact: boolean, resized: () -> ()): Card
	local M = if compact then PHONE else DESKTOP
	local color, glow = colorOf(tip), glowOf(tip)
	local light = color:Lerp(C.text, 0.5)
	local block = M.block
	local edge = block * 2
	local inner = M.width - edge * 2 - M.pad * 2
	local shape = shapeOf(tip)

	local root = Ui.clear({ Name = "Tooltip", Size = UDim2.fromScale(1, 1), Parent = parent })
	local back = Ui.box({ Name = "Back", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 1, -edge * 2),
		BackgroundColor3 = C.ink, ZIndex = 0, Parent = root }, 0)
	Theme.glow(back, color, 10 + glow * 3, 0.55 - glow * 0.04)
	Pixel.box({ Name = "Ink", Size = UDim2.fromScale(1, 1), Parent = root }, C.ink, block)
	Pixel.box({ Name = "Rim", Position = UDim2.fromOffset(block, block), Size = UDim2.new(1, -block * 2, 1, -block * 2), Parent = root }, color:Lerp(C.text, 0.2), block, { 1 })
	local face = Ui.box({ Name = "Face", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 1, -edge * 2),
		BackgroundColor3 = C.text, ClipsDescendants = true, ZIndex = 2, Parent = root }, 0)
	Theme.gradient(face, { C.window:Lerp(color, 0.2), C.window, C.dark })

	-- the header ---------------------------------------------------------------
	local header = Ui.box({ Name = "Header", Size = UDim2.new(1, 0, 0, M.header), BackgroundColor3 = C.text, ClipsDescendants = true, ZIndex = 2, Parent = face }, 0)
	Theme.gradient(header, { color:Lerp(C.ink, 0.25), color:Lerp(C.ink, 0.66) })
	if Art.ready("stripes") and glow >= 2 then
		Art.tile("stripes", { Position = UDim2.fromOffset(-64, 0), Size = UDim2.new(1, 64, 0, 64), ImageTransparency = 0.55, Parent = header })
	end
	-- blocks breaking off the lit edge, thicker toward the right
	local bit = block * 2
	for column = 1, 9 do
		for row = 0, 2 do
			if (column * 7 + row * 5) % 11 < column then
				Ui.box({ Name = "Bit", Position = UDim2.new(1, (column - 10) * bit, 1, -(row + 1) * bit - block), Size = UDim2.fromOffset(bit, bit),
					BackgroundColor3 = light, BackgroundTransparency = 0.72 + row * 0.08, Parent = header }, 0)
			end
		end
	end
	Ui.box({ Name = "Shine", Size = UDim2.new(1, 0, 0, block), BackgroundColor3 = light, BackgroundTransparency = 0.35, ZIndex = 2, Parent = header }, 0)
	Ui.box({ Name = "Lip", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, block), BackgroundColor3 = color,
		ZIndex = 2, Parent = header }, 0)

	local left = M.pad
	local picture: Frame? = nil
	if tip.icon or tip.toy then
		local size = M.icon
		local socket = Ui.clear({ Name = "Socket", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, M.pad - block + size / 2, 0.5, 0),
			Size = UDim2.fromOffset(size, size), ZIndex = 4, Parent = header })
		Pixel.box({ Size = UDim2.fromScale(1, 1), Parent = socket }, C.ink, block, { 1 })
		local well = Ui.box({ Name = "Well", Position = UDim2.fromOffset(block, block), Size = UDim2.new(1, -block * 2, 1, -block * 2), BackgroundColor3 = C.text, Parent = socket }, 0)
		Theme.gradient(well, { color:Lerp(C.ink, 0.45), C.well })
		local art = size - block * 2
		if tip.toy then
			local toy = ToyPreview.new(tip.toy.id, socket, tip.toy.trait)
			toy.Position, toy.Size, toy.ZIndex = UDim2.fromOffset(block, block), UDim2.fromOffset(art, art), 3
			toy.ImageColor3 = if tip.toy.unknown then Color3.fromRGB(70, 60, 112) else C.text
		else
			local icon = Icons.new(tip.icon :: string, art, socket)
			icon.Position, icon.ZIndex = UDim2.fromOffset(block, block), 3
		end
		picture = socket
		left += size + M.pad - block * 2
	end
	local side = if tip.count then math.ceil(#tip.count * M.count * 0.46) + 6 else 0
	local kickerTall = if tip.kicker then M.kicker + 1 else 0
	local top = math.floor((M.header - kickerTall - M.title * 1.1) / 2)
	if tip.kicker then
		local kicker = Ui.text({ Name = "Kicker", Position = UDim2.fromOffset(left, top), Size = UDim2.new(1, -left - side - M.pad, 0, M.kicker + 1),
			FontFace = Theme.Fonts.button, TextSize = M.kicker, TextColor3 = light, TextWrapped = false, Text = string.upper(tip.kicker),
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = header })
		Theme.outline(kicker, nil, 0.16)
	end
	-- a long name shrinks to one line
	local title = Ui.text({ Name = "Title", Position = UDim2.fromOffset(left, top + kickerTall), Size = UDim2.new(1, -left - side - M.pad, 0, math.ceil(M.title * 1.15)),
		FontFace = Theme.Fonts.name, TextSize = M.title, TextScaled = true, TextWrapped = false, Text = tip.title, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = header })
	Ui.make("UITextSizeConstraint", { MaxTextSize = M.title, Parent = title })
	Theme.outline(title, nil, 0.13)
	local count: TextLabel? = nil
	if tip.count then
		local label = Ui.text({ Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -M.pad, 0, 0), Size = UDim2.new(0, side, 1, -block),
			FontFace = Theme.Fonts.value, TextSize = M.count, TextColor3 = C.cream, TextWrapped = false, Text = tip.count, TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 4, Parent = header })
		Theme.outline(label, nil, 0.14)
		count = label
	end

	-- under it: a column that is as tall as what is in it ----------------------------
	local column = Ui.clear({ Name = "Column", Position = UDim2.fromOffset(M.pad, M.header + M.gap), Size = UDim2.new(1, -M.pad * 2, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = face })
	Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, M.gap), Parent = column })
	local bodies: { GuiObject } = {} -- what arrives one after another
	local tall, order = 0, 0
	local function add(height: number)
		tall += height + (if order > 0 then M.gap else 0)
		order += 1
	end
	-- a fixed slot in the column, with a centred body to animate
	local function slot(name: string, height: number): Frame
		add(height)
		local holder = Ui.clear({ Name = name, Size = UDim2.new(1, 0, 0, height), LayoutOrder = order, Parent = column })
		local body = Ui.clear({ Name = "Body", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Parent = holder })
		table.insert(bodies, body)
		return body
	end

	if tip.tags and #tip.tags > 0 then
		-- the trim of a trait's label hangs below it
		local line = slot("Tags", M.tag + 14 + block * 2)
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, if compact then 4 else 6), Parent = line })
		for i, spec in tip.tags do
			Tag.new(line, spec, M.tag).LayoutOrder = i
		end
	end
	local sentence: TextLabel? = nil
	if tip.text then
		add(guess(tip.text, M.body, inner))
		sentence = Ui.text({ Name = "Text", Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, FontFace = Theme.Fonts.body, TextSize = M.body,
			TextColor3 = C.soft, RichText = true, Text = tip.text, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, Parent = column })
	end
	local setBar: ((number, string?) -> ())? = nil
	if tip.bar then
		local line = slot("Bar", if compact then 13 else 18)
		local _, set = Ui.bar(line, UDim2.fromOffset(4, 3), UDim2.new(1, -8, 1, -6), tip.bar.face)
		set(tip.bar.share, tip.bar.face)
		setBar = set
	end
	local writeRows: { (Row) -> () } = {}
	if tip.rows and #tip.rows > 0 then
		local between = if compact then 2 else 3
		add(#tip.rows * (M.row + between) - between)
		local list = Ui.clear({ Name = "Rows", Size = UDim2.new(1, 0, 0, #tip.rows * (M.row + between) - between), LayoutOrder = order, Parent = column })
		for i, row in tip.rows do
			local body = Ui.box({ Name = "Row", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, (i - 1) * (M.row + between) + M.row / 2),
				Size = UDim2.new(1, 0, 0, M.row), BackgroundColor3 = C.card:Lerp(color, 0.1), Parent = list }, 0)
			Ui.box({ Name = "Mark", Size = UDim2.new(0, block, 1, 0), BackgroundColor3 = color, Parent = body }, 0)
			table.insert(bodies, body)
			local x = block + (if compact then 4 else 7)
			if row.icon then
				local art = M.row - (if compact then 3 else 5)
				Icons.new(row.icon, art, body).Position = UDim2.new(0, x, 0.5, -art / 2)
				x += art + (if compact then 4 else 6)
			end
			Ui.text({ Name = "Name", Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x, 1, 0), FontFace = Theme.Fonts.body, TextSize = M.body - 1,
				TextColor3 = if row.value == "" then row.color or C.text else C.muted, TextWrapped = false, Text = row.name, TextXAlignment = Enum.TextXAlignment.Left, Parent = body })
			local write = flow(body, { Name = "Value", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -(if compact then 5 else 8), 0, 0), Size = UDim2.fromScale(0.7, 1), ZIndex = 2 },
				M.value, Theme.Fonts.value, Enum.HorizontalAlignment.Right)
			writeRows[i] = function(now)
				write(if now.gain then `{now.value} {Rich.paint(now.gain, if now.good == false then C.red else C.green)}` else now.value, now.color or C.cream)
			end
			writeRows[i](row)
		end
	end
	local writeLines: { (string) -> () } = {}
	for i, line in tip.lines or {} do
		local write = flow(slot("Line", M.body + 4), { Size = UDim2.fromScale(1, 1) }, M.body, Theme.Fonts.body, Enum.HorizontalAlignment.Left)
		writeLines[i] = function(now)
			write(now, C.soft)
		end
		writeLines[i](line)
	end
	if order == 0 then
		column.Visible = false
	end
	local hint = if tip.hint then M.hint else 0
	if tip.hint then
		local strip = Ui.box({ Name = "Hint", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, M.hint),
			BackgroundColor3 = C.ink, ZIndex = 3, Parent = face }, 0)
		flow(strip, { Size = UDim2.fromScale(1, 1) }, if compact then 8 else 11, Theme.Fonts.hint, Enum.HorizontalAlignment.Center)(tip.hint, light)
	end

	local function size(): Vector2
		local under = if order == 0 then 0 else tall + M.gap * 2
		return Vector2.new(M.width, edge * 2 + M.header + under + hint)
	end
	column:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		-- in the card's own units, whatever it is scaled by; while it is small the rounding is rough
		local real = column.AbsoluteSize
		if real.X > 0 and order > 0 then
			local true_ = real.Y * inner / real.X
			if math.abs(true_ - tall) > 1.5 then
				tall = math.ceil(true_)
				resized()
			end
		end
	end)

	-- the rarer, the livelier; all of it stops with "Reduce flashing" and reduced motion
	if glow >= 3 then
		local shine = Shine.group(root)
		shine.glint(header, { every = 3, delay = os.clock() + 0.25, strength = 0.5, zIndex = 3 })
		if glow >= 4 then
			shine.sparkles(header, { count = glow - 2, color = light, size = if compact then 8 else 12 })
		end
		if glow >= 6 then
			shine.chase(header, M.width - edge * 2, M.header, { count = 2, color = color, block = block })
		end
	end

	local point = pointer(root, block, color:Lerp(C.text, 0.2))
	return {
		root = root,
		size = size,
		point = function(where, along)
			point(where, along, size())
		end,
		update = function(now)
			if shapeOf(now) ~= shape then
				return false
			end
			title.Text = now.title
			if count then
				count.Text = now.count :: string
			end
			if sentence then
				sentence.Text = now.text :: string
			end
			if setBar and now.bar then
				setBar(now.bar.share, now.bar.face)
			end
			for i, write in writeRows do
				write((now.rows :: { Row })[i])
			end
			for i, write in writeLines do
				write((now.lines :: { string })[i])
			end
			return true
		end,
		arrive = function(quick)
			Anim.open(root, { from = if quick then 0.88 else 0.6, rise = 0, seconds = if quick then 0.16 else nil })
			Anim.stagger(bodies, { from = if quick then 0.92 else 0.75, delay = if quick then 0 else 0.05 })
			if picture then
				Anim.stamp(picture, if quick then 0.8 else 0.3, if quick then 0 else -40, if quick then 0 else 0.04)
			end
		end,
		leave = function(done)
			if not Anim.reduced() then
				-- the rows fold up from the bottom while the card shrinks
				for i, body in bodies do
					task.delay((#bodies - i) * 0.012, function()
						if body.Parent then
							Anim.tween(Anim.scale(body), 0.1, { Scale = 0.8 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
						end
					end)
				end
			end
			Anim.close(root, done)
		end,
	}
end

return TooltipCard
