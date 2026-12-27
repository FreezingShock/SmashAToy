-- The pieces every screen is built from: labels, arcade buttons, windows, bars and plates.
local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Theme = require(script.Parent.Theme)
local Icons = require(script.Parent.Icons)
local Road = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Road"))
local C = Theme.Colors

local Ui = {}
-- kept for the game scripts that color banners and beams
Ui.Colors = C
-- runs on every button press, for its sound (init.client.luau sets it)
Ui.onPress = function(_sound: string?) end -- a sound from Sounds.luau; the button's own when left out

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

-- how many screens wide and high a cover is, and how much of that hangs over each edge
Ui.Cover = 1.5
Ui.Over = (Ui.Cover - 1) / 2

-- A plain color over the whole glass. The page stops at a phone's safe area, so a cover hangs over its
-- edges; the ScreenGui has to have ClipToDeviceSafeArea off, or Roblox cuts it there.
function Ui.cover(props: { [string]: any }): Frame
	return Ui.box(merge({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(Ui.Cover, Ui.Cover) }, props))
end

function Ui.clear(props: { [string]: any }): Frame
	return make("Frame", merge({ BackgroundTransparency = 1, BorderSizePixel = 0 }, props))
end

-- puts a label in the number font, as big as `size` looks in the other fonts
function Ui.value(label: TextLabel, size: number)
	local real = math.floor(size * Theme.Value.size + 0.5)
	label.FontFace, label.TextSize = Theme.Fonts.value, real
	local drop = label:FindFirstChild("Drop") or make("UIPadding", { Name = "Drop", Parent = label })
	;(drop :: UIPadding).PaddingTop = UDim.new(0, math.floor(real * Theme.Value.drop + 0.5))
end

-- the tallest a TextScaled number may get, for its size constraint
function Ui.valueSize(size: number): number
	return math.floor(size * Theme.Value.size + 0.5)
end

-- the smallest a sentence is set: below this a phone cannot read it
local SENTENCE = 13

function Ui.text(props: { [string]: any }): TextLabel
	local label = make("TextLabel", merge({
		Text = "", -- not Roblox's "Label", which shows until the words are set
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.name,
		TextColor3 = C.text,
		TextSize = 20,
		-- a number stays on one line, even in a box lower than its line
		TextWrapped = props.FontFace ~= Theme.Fonts.value,
	}, props))
	if props.FontFace == Theme.Fonts.value then
		Ui.value(label, props.TextSize or 20)
	elseif props.FontFace == Theme.Fonts.body and label.TextSize < SENTENCE then
		label.TextSize = SENTENCE
	end
	return label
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

-- a price for a button's small plate: millions and hundreds of thousands are cut short, rounded up so
-- the plate never says less than it costs (the big price above has every figure)
function Ui.short(price: number): string
	for _, step in { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } } do
		local size = step[1] :: number
		if price >= size and price >= 1e5 then
			local tenths = math.ceil(price / size * 10)
			local text = if tenths >= 1000 or tenths % 10 == 0 then tostring(math.ceil(tenths / 10)) else `{tenths // 10}.{tenths % 10}`
			return text .. (step[2] :: string)
		end
	end
	return Ui.number(price)
end

-- a card's drawn rim, tinted; a plain border until the picture is uploaded. Returns a setter for its color.
function Ui.rim(parent: GuiObject, color: Color3): (Color3) -> ()
	if Art.ready("card") then
		local rim = Art.new("card", { Position = UDim2.fromOffset(-3, -3), Size = UDim2.new(1, 6, 1, 6), ImageColor3 = color,
			Parent = parent })
		return function(value: Color3)
			rim.ImageColor3 = value
		end
	end
	local stroke = Ui.border(parent, 3, color)
	return function(value: Color3)
		stroke.Color = value
	end
end

-- a plate with a colored rim: the box behind every item, deal, toy and row
function Ui.card(props: { [string]: any }, color: Color3): (Frame, (Color3) -> ())
	local card = Ui.box(props, 9)
	return card, Ui.rim(card, color)
end

-- a chunky arcade button -----------------------------------------------------

export type Button = {
	root: TextButton,
	body: Frame,
	label: TextLabel,
	setFace: (face: string) -> (),
	setIcon: (icon: string?) -> (), -- nil takes it away and gives the words the whole button back
}

-- `lip` is where the dark lower edge starts, for the drawn button that has it in its gradient
local function faceColors(gradient: UIGradient, face: string, lip: number?)
	local colors = Theme.Faces[face]
	if lip then
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, colors[2]),
			ColorSequenceKeypoint.new(0.42, colors[1]),
			ColorSequenceKeypoint.new(lip, colors[1]),
			ColorSequenceKeypoint.new(lip + 0.004, colors[3]),
			ColorSequenceKeypoint.new(1, colors[3]),
		})
		return
	end
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, colors[2]),
		ColorSequenceKeypoint.new(0.55, colors[1]),
		ColorSequenceKeypoint.new(1, colors[1]),
	})
end

-- a bigger touch area round a button whose picture stays where it was and as big as it was
function Ui.reach(button: GuiObject, body: GuiObject, wide: number, tall: number)
	local drawn = button.Size
	wide, tall = math.max(wide, drawn.X.Offset), math.max(tall, drawn.Y.Offset)
	local x, y = wide - drawn.X.Offset, tall - drawn.Y.Offset
	button.Size = UDim2.fromOffset(wide, tall)
	button.Position += UDim2.fromOffset(x * (button.AnchorPoint.X - 0.5), y * (button.AnchorPoint.Y - 0.5))
	body.Size = drawn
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
	icon: string?, -- drawn left of the text, or in the middle without any, once it has a picture
	sound: string?, -- instead of the button's tap: "tab", "switch", "page"
	together: boolean?, -- centers the icon and the text as one, for a wide button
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
	local drawn = Art.ready("button")
	local base = Ui.box({ Name = "Lip", Size = UDim2.fromScale(1, 1), Parent = body }, if drawn then 8 else radius)
	local face: GuiObject
	if drawn then
		face = Art.new("button", { Name = "Face", Position = UDim2.fromOffset(-4, -4), Size = UDim2.new(1, 8, 1, 8), Parent = base },
			if height < 50 then 0.8 else 1)
	else
		Ui.border(base, 4)
		face = Ui.box({ Name = "Face", Size = UDim2.new(1, 0, 1, -lip), BackgroundColor3 = C.text, Parent = base }, radius)
	end
	local gradient = Theme.gradient(face, { C.text, C.text })
	local lipAt = if drawn then (height + 4 - lip) / (height + 8) else nil
	local textSize = props.textSize or math.floor(height * 0.46)
	local label = Ui.text({
		Name = "Label",
		Size = UDim2.new(1, 0, 1, -lip),
		FontFace = Theme.Fonts.button,
		TextSize = textSize,
		TextWrapped = false,
		Text = props.text or "",
		ZIndex = 2,
		Parent = body,
	})
	Theme.outline(label, nil, 0.12)
	-- a price or amount alone on a button is a value, not a label
	local stroke, numeric = label:FindFirstChildOfClass("UIStroke") :: UIStroke, false
	local function dress()
		local now = string.find(label.Text, "%d") ~= nil and not string.find(label.Text, "%a")
		if now == numeric then
			return
		end
		numeric = now
		if now then
			textSize = label.TextSize
			Ui.value(label, textSize)
		else
			label.FontFace, label.TextSize = Theme.Fonts.button, textSize
			label:FindFirstChild("Drop"):Destroy()
		end
		stroke.Thickness = 0.12 / (if now then Theme.Value.size else 1)
	end
	dress()
	local shownIcon: string? = nil
	local icon: GuiObject? = nil
	local art, left = math.floor((height - lip) * 0.8), math.floor(height / 8)
	local row: Frame? = nil
	if props.together then
		local both = Ui.clear({ Name = "Row", Size = UDim2.new(1, 0, 1, -lip), ZIndex = 2, Parent = body })
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, left), SortOrder = Enum.SortOrder.LayoutOrder, Parent = both })
		label.AutomaticSize, label.Size, label.LayoutOrder = Enum.AutomaticSize.X, UDim2.fromScale(0, 1), 2
		label.Parent = both
		row = both
	end
	-- the words make room for the picture, which has the middle to itself when there are none
	local function arrange()
		if not icon or row then
			return
		end
		local top = math.floor((height - lip - art) / 2)
		if label.Text == "" then
			icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, top)
		else
			icon.AnchorPoint, icon.Position = Vector2.zero, UDim2.fromOffset(left, top)
		end
		label.Size = UDim2.new(1, -left * 2 - art, 1, -lip)
		label.Position = UDim2.fromOffset(left + art, 0)
	end
	label:GetPropertyChangedSignal("Text"):Connect(function()
		dress()
		arrange()
	end)
	local function setIcon(name: string?)
		if name == shownIcon then
			return
		end
		shownIcon = name
		if icon then
			icon:Destroy()
			icon = nil
		end
		if not name then
			if not row then
				label.Size, label.Position = UDim2.new(1, 0, 1, -lip), UDim2.new()
			end
			return
		end
		local new = Icons.new(name, art, row or body)
		new.ZIndex, new.LayoutOrder = 2, 1
		icon = new
		arrange()
	end
	if props.icon and Icons.ready(props.icon) then
		setIcon(props.icon)
	end

	local glow = if props.glow ~= false then Theme.glow(base, Theme.Faces[props.face][1], 18) else nil
	local function setFace(name: string)
		base.BackgroundColor3 = Theme.Faces[name][3]
		faceColors(gradient, name, lipAt)
		if glow then
			glow.Color = Theme.Faces[name][1]
		end
	end
	setFace(props.face)
	Anim.button(root, body, { lift = 3, sink = 4 })
	root.Activated:Connect(function()
		Ui.onPress(props.sound)
		onClick()
	end)
	return { root = root, body = body, label = label, setFace = setFace, setIcon = setIcon }
end

-- puts a gamepad's selection on `button`, only when one is being played with
function Ui.select(button: GuiObject)
	local ok, kind = pcall(function()
		return game:GetService("UserInputService"):GetLastInputType().Name
	end)
	if ok and string.find(kind, "Gamepad") then
		game:GetService("GuiService").SelectedObject = button
	end
end

-- the red number on a button's top right corner; returns what sets it, nil hides it
function Ui.badge(parent: Instance, dot: number, position: UDim2?): (string?) -> ()
	local badge = Ui.box({
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position or UDim2.fromScale(0.96, 0.04),
		Size = UDim2.fromOffset(dot, dot),
		BackgroundColor3 = C.red,
		Visible = false,
		ZIndex = 4,
		Parent = parent,
	}, dot)
	if Art.ready("badge") then
		badge.BackgroundTransparency = 1
		Art.new("badge", { Position = UDim2.fromOffset(-3, -3), Size = UDim2.new(1, 6, 1, 6), ImageColor3 = C.red, Parent = badge })
	else
		Ui.border(badge, 3)
	end
	local count = Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value,
		TextSize = math.floor(dot * 0.72), ZIndex = 5, Parent = badge })
	local outlined = false
	return function(value: string?)
		if value and not outlined then -- every outline costs a draw, so only a count that shows has one
			outlined = true
			Theme.outline(count, Color3.new(0, 0, 0), 0.12)
		end
		badge.Visible = value ~= nil
		count.Text = value or ""
		if value then
			Anim.breathe(badge, 1.15)
		else
			Anim.stop(badge)
		end
	end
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
	-- the icon sits at the top and the name fills everything under it (Nate)
	local art, band = math.floor(size * 0.68), math.floor(size * 0.38)
	local icon = Icons.new(props.icon, art, button.body)
	icon.Position = UDim2.fromOffset(math.floor((size - art) / 2), -math.floor(size * 0.01))
	icon.ZIndex = 2
	button.label.Text = props.text
	-- as big as its box allows, so a short name is big and a long one still fits
	button.label.TextScaled = true
	Ui.make("UITextSizeConstraint", { MaxTextSize = band, Parent = button.label })
	button.label.Size = UDim2.new(1, -4, 0, band)
	button.label.AnchorPoint = Vector2.new(0.5, 1)
	button.label.Position = UDim2.new(0.5, 0, 1, -math.floor(size * 0.04))
	button.label.ZIndex = 3
	button.root.MouseEnter:Connect(function()
		Anim.wiggle(icon)
	end)

	return button, Ui.badge(button.body, math.floor(size / 3))
end

-- panels ----------------------------------------------------------------------

-- The drawn cabinet around a window. It reaches 12 pixels (8 on small windows) past the
-- window's own edge and as far inside it.
local function cabinet(frame: Frame, rim: Color3)
	local small = frame.Size.Y.Offset < 400
	local scale = if small then 0.67 else 1
	local out = if small then 8 else 12
	Art.tile("carpet", { Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = frame })
	for _, name in { "cabinet", "tube", "tube_core" } do
		Art.new(name, { Position = UDim2.fromOffset(-out, -out), Size = UDim2.new(1, out * 2, 1, out * 2),
			ImageColor3 = if name == "tube" then rim else C.text, Parent = frame }, scale)
	end
	local cap = 64 * scale
	for i, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(1, 1), Vector2.new(0, 1) } do
		-- the middle of each bracket, just outside the window's corner
		local inset = cap / 2 - out - 3
		Art.new("cap", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(cap, cap), Rotation = (i - 1) * 90,
			Position = UDim2.new(corner.X, inset * (1 - 2 * corner.X), corner.Y, inset * (1 - 2 * corner.Y)),
			ImageColor3 = rim, Parent = frame })
	end
	if not small then
		-- whole pairs of bulbs only, between the brackets
		local width = math.floor((frame.Size.X.Offset - 130) / 28) * 28
		Art.tile("bulbs", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromOffset(width, 12), Parent = frame })
	end
end

-- An arcade cabinet with a neon tube in its frame, carpet inside and lit bulbs along the top.
-- It pops in when made and each time it is shown.
function Ui.window(props: { [string]: any }, rim: Color3, radius: number): Frame
	local drawn = Art.ready("cabinet")
	local frame = Ui.box(merge({ BackgroundColor3 = C.window }, props), if drawn then 4 else radius)
	Theme.glow(frame, rim, 40, 0.4)
	if drawn then
		cabinet(frame, rim)
	else
		Ui.border(frame, 4, rim)
	end
	local function arrive()
		if frame.Visible then
			Anim.open(frame)
		end
	end
	frame:GetPropertyChangedSignal("Visible"):Connect(arrive)
	arrive()
	return frame
end

--- A title bar that is part of a window's cabinet: as wide as the window and lying under the frame's art, so
--- the frame cuts its edges and corners. Returns the bar, to color, and how far down the frame covers it.
function Ui.titleBar(window: Frame, height: number): (Frame, number)
	local small = window.Size.Y.Offset < 400 -- as in `cabinet`
	local lip = if small then 7 else 11
	local block = if small then 2 else 3
	local bar = Ui.box({ Name = "TitleBar", Size = UDim2.new(1, 0, 0, height), BackgroundColor3 = C.text, ZIndex = 0, Parent = window }, 4)
	-- a light line under the frame, and a dark ledge where the bar ends
	Ui.box({ Name = "Shine", Position = UDim2.fromOffset(0, lip), Size = UDim2.new(1, 0, 0, block), BackgroundColor3 = C.text,
		BackgroundTransparency = 0.45, ZIndex = 2, Parent = bar }, 0)
	Ui.box({ Name = "Ledge", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, block * 2),
		BackgroundColor3 = C.ink, ZIndex = 2, Parent = bar }, 0)
	return bar, lip
end

-- Makes a plate as wide as what is written on it. Never AutomaticSize here: the drawn art sticks out
-- past the plate and is sized from it, so Roblox counts the art as content and the plate only grows.
-- The width comes from `content` alone, a row that fills the frame's height and sizes itself.
function Ui.hug(frame: GuiObject, content: GuiObject, height: number)
	-- Setting the size can move the content's by a pixel, which asks again. While a window pops in small, a pixel is
	-- a tenth of the height, and that never settled: so only a few answers a frame, and never back and forth
	local answers, late, before = 0, false, -1
	local fit: () -> ()
	local function set(wide: number)
		before = frame.Size.X.Offset
		answers += 1
		if answers == 1 then
			task.delay(0, function()
				answers = 0
				if late then
					late = false
					fit()
				end
			end)
		end
		frame.Size = UDim2.fromOffset(wide, height)
	end
	fit = function()
		if answers >= 3 then
			late = true
			return
		end
		-- on-screen pixels; the content is `height` tall in the screen's own units
		local real = content.AbsoluteSize
		if real.Y <= 0 then
			return
		end
		local wide, size = math.ceil(real.X * height / real.Y - 0.01), frame.Size
		-- A pixel of rounding is this many units here. Following it would set the size, which moves the
		-- content's by a pixel again, until Roblox gives up ("event re-entrancy depth", seen in Studio)
		if size.Y.Offset ~= height or math.abs(size.X.Offset - wide) > math.ceil(height / real.Y) then
			if wide == before and wide < size.X.Offset and answers > 0 then
				return -- it was this wide a moment ago: the wider of the two holds the words
			end
			set(wide)
		end
	end
	content:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
end

-- A one-line plate that grows with what is in it. Returns the plate and the row to fill.
function Ui.pill(props: { [string]: any }, height: number, color: Color3, back: Color3?): (Frame, Frame)
	local pill = Ui.clear(merge({ Size = UDim2.fromOffset(0, height) }, props))
	-- the plate is its own layer, so the row's list does not place the rim too
	local plate = Ui.box({ Name = "Plate", Size = UDim2.fromScale(1, 1), BackgroundColor3 = back or C.well, Parent = pill },
		if Art.ready("card") then 8 else height)
	Ui.rim(plate, color)
	local row = Ui.clear({ Name = "Hug", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2, Parent = pill })
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, math.floor(height / 6)), Parent = row })
	make("UIPadding", { PaddingLeft = UDim.new(0, math.floor(height / 6) + 2), PaddingRight = UDim.new(0, math.floor(height / 3)), Parent = row })
	Ui.hug(pill, row, height)
	return pill, row
end

function Ui.coins(parent: Instance, textSize: number): (Frame, TextLabel)
	local height = math.floor(textSize * 1.75)
	local pill, row = Ui.pill({ Name = "Coins", Parent = parent }, height, C.gold, C.window)
	Icons.new("coin", math.floor(textSize * 1.4), row).LayoutOrder = 1
	local value = Ui.text({ FontFace = Theme.Fonts.value, TextSize = textSize, TextColor3 = C.cream,
		Size = UDim2.fromOffset(0, textSize), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		LayoutOrder = 2, Text = "0", Parent = row })
	return pill, value
end

-- the whole count up to 99,999, then 340.1K, 85.3M, 988.6B
function Ui.shortCoins(n: number): string
	return if n < 100000 then Ui.number(n) else Road.short(n)
end

-- rolls the number to its new value, and wobbles the coin when it grew
function Ui.setCoins(label: TextLabel, coins: number)
	-- in a window's header there is little room: 85.3M, and the whole count is in its hover card
	local format = if label:GetAttribute("Short") then Ui.shortCoins else Ui.number
	if Anim.count(label, coins, format) then
		local icon = label.Parent and (label.Parent:FindFirstChildOfClass("ImageLabel") or label.Parent:FindFirstChildOfClass("ViewportFrame"))
		if icon then
			Anim.wiggle(icon)
		end
	end
end

-- returns the back and a function that sets how full it is and its color
function Ui.bar(parent: Instance, position: UDim2, size: UDim2, face: string): (Frame, (number, string?) -> ())
	local back = Ui.box({ Position = position, Size = size, BackgroundColor3 = C.well, Parent = parent }, if Art.ready("bar") then 2 else 20)
	local drawn = Art.ready("bar")
	local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.text, Parent = back }, if drawn then 2 else 20)
	local gradient = Theme.gradient(fill, { C.text, C.text })
	local lip = if drawn then 0.72 else nil
	faceColors(gradient, face, lip)
	if drawn then
		Art.tile("notch", { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = back })
		Art.new("bar", { Position = UDim2.fromOffset(-5, -5), Size = UDim2.new(1, 10, 1, 10), ZIndex = 3, Parent = back })
	else
		Ui.border(back, 3)
	end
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
		faceColors(gradient, color or face, lip)
	end
end

return Ui
