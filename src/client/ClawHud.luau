-- The claw machine's screen: the clock, what the claw is over, the drop button and touch stick,
-- the timing game's title (the game itself is in Grips), and full-screen flashes. The joystick
-- itself is on the machine. Layout keeps the middle of the screen clear.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudLayout"))
local Icons = require(script.Parent.Icons)
local Settings = require(script.Parent.Settings)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ClawHud = {}

local COLORS = { Perfect = C.gold, Good = C.green, Miss = C.red }

local page: Frame? = nil
local compact = false
local aimLayer: Frame, clock: TextLabel, prize: Frame, prizeName: TextLabel, prizeWorth: TextLabel
local pips: Frame
local tags: Frame
local tagged = ""
local clockRim: (Color3) -> ()
local word: TextLabel, tip: TextLabel, flash: Frame
local stickBase: Frame, stickKnob: Frame
local drag: InputObject? = nil
local dragFrom = Vector2.zero
local pull = Vector2.zero
local finger: InputObject? = nil -- held down during a timing game
local pointed: Vector2? = nil -- where on the page that is
local links: { RBXScriptConnection } = {}
local wordToken = 0
local scaler: UIScale

local function circle(props: { [string]: any }): Frame
	return Ui.box(props, 999)
end

-- where the line of help stands: along the bottom, or down the left side
local function place(aside: boolean)
	tip.AnchorPoint = if aside then Vector2.new(0, 0.5) else Vector2.new(0.5, 1)
	tip.Position = if aside then UDim2.new(0, 16, 0.5, 0) else UDim2.new(0.5, 0, 1, if compact then -14 else -30)
	tip.Size = if aside then UDim2.fromOffset(150, 120) else UDim2.fromOffset(640, 34)
	tip.TextXAlignment = if aside then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
end

-- `rarity` and `color` name the shelf; onDrop is the button, onTap any press outside the controls and where
function ClawHud.open(parent: Frame, small: boolean, scale: UIScale, rarity: string, color: Color3, onDrop: () -> (),
	onTap: (Vector2) -> ())
	ClawHud.close()
	compact, scaler = small, scale
	local root = Ui.clear({ Name = "ClawHud", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = parent })
	page = root

	-- catches presses anywhere; while aiming, dragging on it is the joystick
	local zone = Ui.make("TextButton", { Name = "Zone", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		AutoButtonColor = false, Text = "", Parent = root })
	local function where(input: InputObject): Vector2
		-- input places leave out Roblox's top bar, as AbsolutePosition does
		return (Vector2.new(input.Position.X, input.Position.Y) - root.AbsolutePosition) / scaler.Scale
	end
	zone.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		if aimLayer.Visible then
			drag, pull = input, Vector2.zero
			dragFrom = Vector2.new(input.Position.X, input.Position.Y)
		else
			finger, pointed = input, where(input)
			onTap(pointed :: Vector2)
		end
	end)
	table.insert(links, UserInputService.InputChanged:Connect(function(input)
		if drag and (input == drag or input.UserInputType == Enum.UserInputType.MouseMovement) then
			local reach = if compact then 44 else 70
			local moved = Vector2.new(input.Position.X, input.Position.Y) - dragFrom
			pull = moved / math.max(reach, moved.Magnitude)
		elseif finger and (input == finger or input.UserInputType == Enum.UserInputType.MouseMovement) then
			pointed = where(input)
		end
	end))
	table.insert(links, UserInputService.InputEnded:Connect(function(input)
		if drag and (input == drag or input.UserInputType == Enum.UserInputType.MouseButton1) then
			drag, pull = nil, Vector2.zero
		end
		if finger and (input == finger or input.UserInputType == Enum.UserInputType.MouseButton1) then
			finger, pointed = nil, nil
		end
	end))

	aimLayer = Ui.clear({ Name = "Aim", Size = UDim2.fromScale(1, 1), Parent = root })
	-- in the corner, since the claw hangs across the top middle: the machine's picture, then its prize
	local wide, high = if compact then 236 else 356, if compact then 66 else 102
	local under = HudLayout.underBar(scale.Scale) -- Roblox's buttons are in this corner
	prize = Ui.clear({ Name = "Prize", Position = if compact then UDim2.fromOffset(22, math.max(12, under)) else UDim2.fromOffset(36, math.max(24, under)),
		Size = UDim2.fromOffset(wide, high), Parent = aimLayer })
	tags = Ui.clear({ Name = "Tags", Position = UDim2.new(0, 0, 1, if compact then 12 else 16), Size = UDim2.new(1, 0, 0, if compact then 25 else 30),
		Parent = prize })
	tagged = ""
	local face = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = prize }, color)
	Ui.make("UIGradient", { Color = ColorSequence.new(color:Lerp(C.window, 0.45), C.window), Parent = face })
	local picture = Icons.new(`claw_{string.lower(rarity)}`, high, prize)
	picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, high * 0.36, 0.5, 0), 3
	local words = Ui.clear({ Position = UDim2.fromOffset(high * 0.86, 0), Size = UDim2.new(1, -high * 0.86 - 12, 1, 0), ZIndex = 2, Parent = prize })
	Ui.text({ Position = UDim2.fromScale(0, 0.09), Size = UDim2.fromScale(1, 0.22), FontFace = Theme.Fonts.button, TextWrapped = false,
		TextSize = if compact then 11 else 16, TextColor3 = color:Lerp(C.text, 0.6), TextXAlignment = Enum.TextXAlignment.Left,
		Text = string.upper(rarity), Parent = words })
	prizeName = Ui.text({ Position = UDim2.fromScale(0, 0.31), Size = UDim2.fromScale(1, 0.36), TextScaled = true, TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = words })
	Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 18 else 28, Parent = prizeName })
	prizeWorth = Ui.text({ Position = UDim2.fromScale(0, 0.67), Size = UDim2.fromScale(1, 0.24), FontFace = Theme.Fonts.body,
		TextSize = if compact then 12 else 17, TextWrapped = false, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left,
		Text = "", Parent = words })
	local clockBox
	clockBox, clockRim = Ui.card({ Name = "Clock", AnchorPoint = Vector2.new(1, 0),
		Position = if compact then UDim2.new(1, -16, 0, 14) else UDim2.new(1, -30, 0, 26),
		Size = if compact then UDim2.fromOffset(104, 50) else UDim2.fromOffset(164, 78), BackgroundColor3 = C.window, Parent = aimLayer }, C.gold)
	local timer = Icons.new("timer", if compact then 38 else 60, clockBox)
	timer.AnchorPoint, timer.Position, timer.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, if compact then 18 else 28, 0.5, 0), 3
	clock = Ui.text({ Position = UDim2.fromScale(0.34, 0), Size = UDim2.fromScale(0.64, 1), FontFace = Theme.Fonts.value,
		TextSize = if compact then 21 else 34, TextColor3 = C.gold, Text = "", ZIndex = 2, Parent = clockBox })

	local dropSize = if compact then UDim2.fromOffset(136, 78) else UDim2.fromOffset(220, 108)
	Ui.button({ parent = aimLayer, face = "red", text = "DROP!", size = dropSize, anchor = Vector2.new(1, 1),
		position = UDim2.new(1, if compact then -26 else -44, 1, if compact then -22 else -44),
		textSize = if compact then 32 else 50 }, onDrop)

	local touch = UserInputService.TouchEnabled
	local base = if compact then 104 else 150
	stickBase = circle({ Name = "Stick", AnchorPoint = Vector2.new(0, 1), Size = UDim2.fromOffset(base, base),
		Position = UDim2.new(0, if compact then 30 else 48, 1, if compact then -22 else -40),
		BackgroundColor3 = C.window, BackgroundTransparency = 0.25, Visible = touch, Parent = aimLayer })
	Ui.border(stickBase, 4, C.pink)
	stickKnob = circle({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.44, 0.44), BackgroundColor3 = C.red, Parent = stickBase })
	Ui.border(stickKnob, 3)
	if not touch then
		local hint = Ui.card({ Name = "Keys", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 36, 1, -40),
			Size = UDim2.fromOffset(276, 84), BackgroundColor3 = C.window, Parent = aimLayer }, C.pink)
		for i, line in { { "WASD", "or drag to steer" }, { "SPACE", "to drop" } } do
			local y = 9 + (i - 1) * 34
			local key = Ui.box({ Position = UDim2.fromOffset(14, y + 2), Size = UDim2.fromOffset(84, 28), BackgroundColor3 = C.cream,
				ZIndex = 2, Parent = hint }, 7)
			Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = 18, TextColor3 = C.ink, Text = line[1], Parent = key })
			Ui.text({ Position = UDim2.fromOffset(108, y), Size = UDim2.new(1, -120, 0, 32), FontFace = Theme.Fonts.body, TextSize = 19,
				TextXAlignment = Enum.TextXAlignment.Left, Text = line[2], ZIndex = 2, Parent = hint })
		end
	end

	pips = Ui.clear({ Name = "Pips", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if compact then 14 else 30),
		Size = UDim2.fromOffset(700, if compact then 34 else 56), Visible = false, ZIndex = 4, Parent = root })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, if compact then 7 else 12), Parent = pips })

	word = Ui.text({ Name = "Word", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromOffset(700, 110), FontFace = Theme.Fonts.hit, TextSize = if compact then 44 else 76, Text = "",
		Visible = false, ZIndex = 4, Parent = root })
	Theme.outline(word, nil, 0.1)
	tip = Ui.text({ Name = "Tip", FontFace = Theme.Fonts.body, TextSize = if compact then 16 else 24, Text = "", ZIndex = 4, Parent = root })
	place(false)
	Theme.outline(tip, nil, 0.14)
	flash = Ui.cover({ Name = "Flash", BackgroundColor3 = C.text, BackgroundTransparency = 1,
		ZIndex = 9, Parent = root })
end

function ClawHud.close()
	for _, link in links do
		link:Disconnect()
	end
	table.clear(links)
	drag, pull = nil, Vector2.zero
	finger, pointed = nil, nil
	if page then
		page:Destroy()
		page = nil
	end
end

-- the page other claw scenes may draw on, whether it is the phone layout, and its scale
function ClawHud.page(): (Frame?, boolean, number)
	return page, compact, if page then scaler.Scale else 1
end

-- where on the page the finger or mouse button is held, during a timing game
function ClawHud.pointer(): Vector2?
	return pointed
end

function ClawHud.setAiming(on: boolean)
	aimLayer.Visible = on
	drag, pull = nil, Vector2.zero
	if on then
		pips.Visible = false
		tip.Text = ""
	end
end

-- how far the on-screen stick or mouse drag is pulled: right and down are positive
function ClawHud.pull(): Vector2
	return pull
end

function ClawHud.aim(secondsLeft: number, name: string?, worth: number?, oneIn: number?, trait: string?, size: string?)
	local left = math.max(0, math.ceil(secondsLeft))
	clock.Text = tostring(left)
	local tone = if left <= 5 then C.red else C.gold
	if clock.TextColor3 ~= tone then
		clock.TextColor3 = tone
		clockRim(tone)
	end
	prizeName.Text = name or "Line up a toy"
	prizeName.TextColor3 = if name then C.text else C.muted
	local odds = if oneIn and oneIn > 1 then `  •  1 in {Ui.number(oneIn)}` else ""
	prizeWorth.Text = if worth then `Worth {Ui.number(worth)}{odds}` else "You win the one you touch"
	stickKnob.Position = UDim2.fromScale(0.5 + pull.X * 0.32, 0.5 + pull.Y * 0.32)
	-- the labels of the toy under the claw, below its card
	local roll = `{trait or ""}|{size or ""}`
	if roll ~= tagged then
		tagged = roll
		tags:ClearAllChildren()
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 12), HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = tags })
		for i, spec in { Tag.size(size) or false, Tag.trait(trait) or false } :: { any } do
			if spec then
				spec.value = nil
				Tag.new(tags, spec, if compact then 11 else 16).LayoutOrder = i
			end
		end
	end
end

function ClawHud.tip(text: string)
	tip.Text = text
	place(false)
end

-- a timing game's how-to: on a phone it stands at the side, clear of the board
function ClawHud.teach(text: string)
	tip.Text = text
	place(compact)
end

-- the timing game's name, picture and a pip for each result, across the top
function ClawHud.beginGrip(title: string, icon: string, count: number)
	for _, child in pips:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local high = if compact then 34 else 56
	Icons.new(icon, high, pips).LayoutOrder = 1
	local label = Ui.text({ Size = UDim2.fromOffset(0, high), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		FontFace = Theme.Fonts.button, TextSize = if compact then 22 else 36, TextColor3 = C.cream, Text = title, LayoutOrder = 2, Parent = pips })
	Theme.outline(label, nil, 0.1)
	for i = 1, count do
		local wide = if compact then 15 else 24
		local pip = circle({ Name = "Pip" .. i, Size = UDim2.fromOffset(wide, wide), BackgroundColor3 = C.well, LayoutOrder = i + 2, Parent = pips })
		Ui.border(pip, 3, C.edge)
	end
	pips.Visible = true
	pips.Position = UDim2.new(0.5, 0, 0, -high - 20)
	TweenService:Create(pips, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, if compact then 8 else 20) }):Play()
end

-- a hit word that pops and fades
function ClawHud.pop(text: string, color: Color3, seconds: number?)
	word.Text, word.TextColor3, word.Visible = text, color, true
	word.Position = UDim2.fromScale(0.5, 0.26)
	TweenService:Create(word, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.2) }):Play()
	wordToken += 1
	local token, mine = wordToken, word
	task.delay(seconds or 0.7, function()
		if token == wordToken then
			mine.Visible = false
		end
	end)
end

function ClawHud.judge(index: number, result: string)
	local pip = pips:FindFirstChild("Pip" .. index)
	if pip then
		pip.BackgroundColor3 = COLORS[result]
		pip.UIStroke.Color = C.text
	end
end

function ClawHud.endGrip()
	pips.Visible = false
	tip.Text = ""
end

-- covers the screen in a color; `amount` 1 is solid. Calm mode fades to dark instead of flashing.
function ClawHud.cover(color: Color3, amount: number)
	flash.BackgroundColor3 = if Settings.on("calm") then C.well else color
	flash.BackgroundTransparency = 1 - math.clamp(amount, 0, 1)
end

return ClawHud
