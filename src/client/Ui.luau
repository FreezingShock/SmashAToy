-- The pieces every screen is built from: labels, arcade buttons, windows, bars and plates.
local Anim = require(script.Parent.Anim)
local Theme = require(script.Parent.Theme)
local Icons = require(script.Parent.Icons)
local C = Theme.Colors

local Ui = {}
-- kept for the game scripts that color banners and beams
Ui.Colors = C

function Ui.make(class: string, props: { [string]: any }, children: { Instance }?): any
	local object = Instance.new(class)
	for key, value in props do
		if key ~= "Parent" then
			(object :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = object
	end
	object.Parent = props.Parent
	return object
end
local make = Ui.make

local function merge(base: { [string]: any }, props: { [string]: any }): { [string]: any }
	for key, value in props do
		base[key] = value
	end
	return base
end

function Ui.round(radius: number?, parent: Instance?): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, radius or 12), Parent = parent })
end

function Ui.border(parent: Instance, thickness: number, color: Color3?): UIStroke
	return make("UIStroke", {
		Thickness = thickness,
		Color = color or C.ink,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function Ui.box(props: { [string]: any }, radius: number?): Frame
	local frame = make("Frame", merge({ BackgroundColor3 = C.card, BorderSizePixel = 0 }, props))
	if radius then
		Ui.round(radius, frame)
	end
	return frame
end

function Ui.clear(props: { [string]: any }): Frame
	return make("Frame", merge({ BackgroundTransparency = 1, BorderSizePixel = 0 }, props))
end

function Ui.text(props: { [string]: any }): TextLabel
	return make("TextLabel", merge({
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.name,
		TextColor3 = C.text,
		TextSize = 20,
		TextWrapped = true,
	}, props))
end

function Ui.number(n: number): string
	local text = tostring(math.floor(n + 0.5))
	while true do
		local replaced, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		text = replaced
		if count == 0 then
			return text
		end
	end
end

-- a chunky arcade button -----------------------------------------------------

export type Button = {
	root: TextButton,
	body: Frame,
	label: TextLabel,
	setFace: (face: string) -> (),
}

local function faceColors(gradient: UIGradient, face: string)
	local colors = Theme.Faces[face]
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, colors[2]),
		ColorSequenceKeypoint.new(0.55, colors[1]),
		ColorSequenceKeypoint.new(1, colors[1]),
	})
end

function Ui.button(props: {
	parent: Instance,
	face: string,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	order: number?,
	text: string?,
	textSize: number?,
	radius: number?,
	glow: boolean?,
	icon: string?, -- drawn left of the text, once it has a picture
}, onClick: () -> ()): Button
	local height = props.size.Y.Offset
	local radius = props.radius or math.min(18, math.floor(height / 4))
	local lip = math.max(4, math.floor(height / 10))
	local root = make("TextButton", {
		Size = props.size,
		Position = props.position or UDim2.new(),
		AnchorPoint = props.anchor or Vector2.zero,
		LayoutOrder = props.order or 0,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Parent = props.parent,
	})
	-- centred, so it grows from its middle while the click area stays still
	local body = Ui.clear({ Name = "Body", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1), Parent = root })
	local base = Ui.box({ Name = "Lip", Size = UDim2.fromScale(1, 1), Parent = body }, radius)
	Ui.border(base, 4)
	local face = Ui.box({ Name = "Face", Size = UDim2.new(1, 0, 1, -lip), BackgroundColor3 = C.text, Parent = base }, radius)
	local gradient = Theme.gradient(face, { C.text, C.text })
	local textSize = props.textSize or math.floor(height * 0.46)
	local label = Ui.text({
		Name = "Label",
		Size = UDim2.new(1, 0, 1, -lip),
		-- Luckiest Guy sits high in its box
		Position = UDim2.fromOffset(0, math.floor(textSize / 10)),
		FontFace = Theme.Fonts.button,
		TextSize = textSize,
		TextWrapped = false,
		Text = props.text or "",
		ZIndex = 2,
		Parent = body,
	})
	Theme.outline(label, nil, 0.12)
	if props.icon and Icons.ready(props.icon) then
		local art = math.floor((height - lip) * 0.8)
		local left = math.floor(height / 8)
		local icon = Icons.new(props.icon, art, body)
		icon.Position = UDim2.new(0, left, 0, math.floor((height - lip - art) / 2))
		icon.ZIndex = 2
		label.Size = UDim2.new(1, -left * 2 - art, 1, -lip)
		label.Position += UDim2.fromOffset(left + art, 0)
	end

	local function setFace(name: string)
		base.BackgroundColor3 = Theme.Faces[name][3]
		faceColors(gradient, name)
	end
	setFace(props.face)
	if props.glow ~= false then
		Theme.glow(base, Theme.Faces[props.face][1], 18)
	end
	Anim.button(root, body, { lift = 3, sink = 4 })
	root.Activated:Connect(onClick)
	return { root = root, body = body, label = label, setFace = setFace }
end

-- the square side button: icon poking out of the top, label over the bottom
function Ui.sideButton(props: {
	parent: Instance,
	face: string,
	size: number,
	icon: string,
	text: string,
	order: number?,
}, onClick: () -> ()): (Button, (string?) -> ())
	local size = props.size
	local button = Ui.button({
		parent = props.parent,
		face = props.face,
		size = UDim2.fromOffset(size, size),
		radius = math.floor(size / 5),
		order = props.order,
	}, onClick)
	button.root.Name = "Side_" .. string.lower(props.text)
	local icon = Icons.new(props.icon, math.floor(size * 0.8), button.body)
	icon.Position = UDim2.fromOffset(math.floor(size * 0.1), -math.floor(size * 0.06))
	icon.ZIndex = 2
	button.label.Text = props.text
	button.label.TextSize = math.max(14, math.floor(size * 0.23))
	button.label.Size = UDim2.new(1, 20, 0, math.floor(size * 0.28))
	button.label.Position = UDim2.new(0, -10, 1, -math.floor(size * 0.22))
	button.label.ZIndex = 3
	button.root.MouseEnter:Connect(function()
		Anim.wiggle(icon)
	end)

	local dot = math.floor(size / 3)
	local badge = Ui.box({
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.96, 0.04),
		Size = UDim2.fromOffset(dot, dot),
		BackgroundColor3 = C.red,
		Visible = false,
		ZIndex = 4,
		Parent = button.body,
	}, dot)
	Ui.border(badge, 3)
	local count = Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button,
		TextSize = math.floor(dot * 0.65), ZIndex = 5, Parent = badge })
	return button, function(value: string?)
		badge.Visible = value ~= nil
		count.Text = value or ""
		if value then
			Anim.breathe(badge, 1.15)
		else
			Anim.stop(badge)
		end
	end
end

-- panels ----------------------------------------------------------------------

-- a dark window with a colored neon rim; it pops in when made and each time it is shown
function Ui.window(props: { [string]: any }, rim: Color3, radius: number): Frame
	local frame = Ui.box(merge({ BackgroundColor3 = C.window }, props), radius)
	Ui.border(frame, 4, rim)
	Theme.glow(frame, rim, 40, 0.4)
	local function arrive()
		if frame.Visible then
			Anim.open(frame)
		end
	end
	frame:GetPropertyChangedSignal("Visible"):Connect(arrive)
	arrive()
	return frame
end

function Ui.coins(parent: Instance, textSize: number): (Frame, TextLabel)
	local height = math.floor(textSize * 1.75)
	local pill = Ui.box({
		Name = "Coins",
		Size = UDim2.fromOffset(0, height),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.well,
		Parent = parent,
	}, height)
	Ui.border(pill, 3, C.gold)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, math.floor(textSize / 4)), Parent = pill })
	make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, math.floor(textSize / 2)), Parent = pill })
	Icons.new("coin", math.floor(textSize * 1.4), pill).LayoutOrder = 1
	local value = Ui.text({ FontFace = Theme.Fonts.button, TextSize = textSize, TextColor3 = C.cream,
		Size = UDim2.fromOffset(0, textSize), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		LayoutOrder = 2, Text = "0", Parent = pill })
	Theme.shadow(value, Theme.Faces.orange[1], 10)
	return pill, value
end

-- rolls the number to its new value, and wobbles the coin when it grew
function Ui.setCoins(label: TextLabel, coins: number)
	if Anim.count(label, coins, Ui.number) then
		local icon = label.Parent and label.Parent:FindFirstChildOfClass("ViewportFrame")
		if icon then
			Anim.wiggle(icon)
		end
	end
end

-- returns the back and a function that sets how full it is and its color
function Ui.bar(parent: Instance, position: UDim2, size: UDim2, face: string): (Frame, (number, string?) -> ())
	local back = Ui.box({ Position = position, Size = size, BackgroundColor3 = C.well, Parent = parent }, 20)
	Ui.border(back, 3)
	local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.text, Parent = back }, 20)
	local gradient = Theme.gradient(fill, { C.text, C.text })
	faceColors(gradient, face)
	local filled = false
	return back, function(amount: number, color: string?)
		local goal = UDim2.fromScale(math.clamp(amount, 0, 1), 1)
		if filled and not Anim.reduced() then
			Anim.tween(fill, 0.2, { Size = goal })
		else
			fill.Size = goal
		end
		filled = true
		fill.Visible = amount > 0
		faceColors(gradient, color or face)
	end
end

-- the rarity plate: the name always sits on a solid color
function Ui.plate(parent: Instance, textSize: number): (string, Color3) -> Frame
	local plate = Ui.box({ Name = "Plate", Size = UDim2.fromOffset(0, textSize + 12), AutomaticSize = Enum.AutomaticSize.X,
		Parent = parent }, math.floor(textSize / 2))
	Ui.border(plate, 3)
	make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = plate })
	local label = Ui.text({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		TextSize = textSize, Parent = plate })
	return function(rarity: string, color: Color3)
		label.Text = string.upper(rarity)
		plate.BackgroundColor3 = color
		-- white letters on the dark colors, ink on the light ones
		local light = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B > 0.45
		label.TextColor3 = if light then C.ink else C.text
		return plate
	end
end

return Ui
