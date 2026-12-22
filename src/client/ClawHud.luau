-- The claw machine's screen: the clock, what the claw is over, the drop button and touch stick,
-- the closing ring for each squeeze, and full-screen flashes. The joystick itself is on the
-- machine. Layout keeps the middle of the screen clear.
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ClawHud = {}

local RING = 118 -- width of the ring to hit
local GROW = 2.3 -- how much wider a ring starts, in ring widths

local COLORS = { Perfect = C.gold, Good = C.green, Miss = C.red }
local WORDS = { Perfect = "PERFECT!", Good = "GOOD!", Miss = "WEAK..." }

local page: Frame? = nil
local compact = false
local aimLayer: Frame, clock: TextLabel, prize: Frame, prizeName: TextLabel, prizeWorth: TextLabel
local squeeze: Frame, ring: Frame, ringStroke: UIStroke, goodBand: UIStroke, perfectBand: UIStroke, pips: Frame
local word: TextLabel, tip: TextLabel, flash: Frame
local stickBase: Frame, stickKnob: Frame
local drag: InputObject? = nil
local dragFrom = Vector2.zero
local pull = Vector2.zero
local links: { RBXScriptConnection } = {}
local wordToken = 0
local scaler: UIScale

local function circle(props: { [string]: any }): Frame
	return Ui.box(props, 999)
end

-- `rarity` and `color` name the shelf; onDrop is the button, onTap any press outside the controls
function ClawHud.open(parent: Frame, small: boolean, scale: UIScale, rarity: string, color: Color3, onDrop: () -> (), onTap: () -> ())
	ClawHud.close()
	compact, scaler = small, scale
	local root = Ui.clear({ Name = "ClawHud", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = parent })
	page = root

	-- catches presses anywhere; while aiming, dragging on it is the joystick
	local zone = Ui.make("TextButton", { Name = "Zone", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		AutoButtonColor = false, Text = "", Parent = root })
	zone.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		if aimLayer.Visible then
			drag, pull = input, Vector2.zero
			dragFrom = Vector2.new(input.Position.X, input.Position.Y)
		else
			onTap()
		end
	end)
	table.insert(links, UserInputService.InputChanged:Connect(function(input)
		if drag and (input == drag or input.UserInputType == Enum.UserInputType.MouseMovement) then
			local reach = if compact then 44 else 70
			local moved = Vector2.new(input.Position.X, input.Position.Y) - dragFrom
			pull = moved / math.max(reach, moved.Magnitude)
		end
	end))
	table.insert(links, UserInputService.InputEnded:Connect(function(input)
		if drag and (input == drag or input.UserInputType == Enum.UserInputType.MouseButton1) then
			drag, pull = nil, Vector2.zero
		end
	end))

	aimLayer = Ui.clear({ Name = "Aim", Size = UDim2.fromScale(1, 1), Parent = root })
	-- in the corner, since the claw hangs across the top middle
	local top = Ui.clear({ Position = if compact then UDim2.fromOffset(16, 12) else UDim2.fromOffset(28, 24),
		Size = UDim2.fromOffset(if compact then 190 else 290, if compact then 120 else 180), Parent = aimLayer })
	Ui.plate(top, if compact then 15 else 24)(rarity, color)
	local clockBox = Ui.box({ AnchorPoint = Vector2.new(1, 0), Position = if compact then UDim2.new(1, -16, 0, 12) else UDim2.new(1, -28, 0, 24),
		Size = if compact then UDim2.fromOffset(78, 50) else UDim2.fromOffset(120, 76), BackgroundColor3 = C.window, Parent = aimLayer },
		if compact then 12 else 18)
	Ui.border(clockBox, 3, C.gold)
	clock = Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.hint, TextSize = if compact then 22 else 36,
		TextColor3 = C.gold, Text = "", Parent = clockBox })
	prize = Ui.box({ Position = UDim2.fromOffset(0, if compact then 36 else 52), Size = UDim2.new(1, 0, 0, if compact then 62 else 96),
		BackgroundColor3 = C.window, Parent = top }, if compact then 10 else 16)
	Ui.border(prize, 3, color)
	prizeName = Ui.text({ Position = UDim2.fromOffset(12, 5), Size = UDim2.new(1, -24, 0.6, -5), TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = prize })
	Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 17 else 26, Parent = prizeName })
	prizeWorth = Ui.text({ Position = UDim2.new(0, 12, 0.62, 0), Size = UDim2.new(1, -24, 0.32, 0), FontFace = Theme.Fonts.body,
		TextSize = if compact then 12 else 18, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = prize })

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
		local hint = Ui.box({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 44, 1, -44),
			Size = UDim2.fromOffset(232, 76), BackgroundColor3 = C.window, BackgroundTransparency = 0.1, Parent = aimLayer }, 16)
		Ui.border(hint, 3, C.pink)
		for i, line in { "WASD or drag to steer", "SPACE to drop" } do
			Ui.text({ Position = UDim2.fromOffset(16, 8 + (i - 1) * 30), Size = UDim2.new(1, -24, 0, 30),
				FontFace = Theme.Fonts.body, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left,
				Text = line, Parent = hint })
		end
	end

	-- the ring sits on the toy; Position is set every frame
	local width = if compact then RING * 0.72 else RING
	squeeze = Ui.clear({ Name = "Squeeze", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(width, width),
		Visible = false, Parent = root })
	local function band(name: string, tint: Color3, clear: number): UIStroke
		local frame = Ui.clear({ Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1), Parent = squeeze })
		Ui.round(999, frame)
		local stroke = Ui.border(frame, 10, tint)
		stroke.Transparency = clear
		return stroke
	end
	goodBand = band("Good", C.green, 0.55)
	perfectBand = band("Perfect", C.gold, 0.1)
	ring = Ui.clear({ Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = squeeze })
	Ui.round(999, ring)
	ringStroke = Ui.border(ring, if compact then 5 else 7, C.text)

	pips = Ui.clear({ Name = "Pips", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if compact then 14 else 30),
		Size = UDim2.fromOffset(300, 34), Visible = false, Parent = root })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 12), Parent = pips })

	word = Ui.text({ Name = "Word", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromOffset(700, 110), FontFace = Theme.Fonts.hit, TextSize = if compact then 44 else 76, Text = "",
		Visible = false, ZIndex = 4, Parent = root })
	Theme.outline(word, nil, 0.1)
	tip = Ui.text({ Name = "Tip", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -14 else -30),
		Size = UDim2.fromOffset(640, 34), FontFace = Theme.Fonts.body, TextSize = if compact then 16 else 24, Text = "",
		Parent = root })
	Theme.outline(tip, nil, 0.14)
	flash = Ui.box({ Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, BackgroundTransparency = 1,
		ZIndex = 9, Parent = root })
end

function ClawHud.close()
	for _, link in links do
		link:Disconnect()
	end
	table.clear(links)
	drag, pull = nil, Vector2.zero
	if page then
		page:Destroy()
		page = nil
	end
end

-- the page other claw scenes may draw on, and whether it is the phone layout
function ClawHud.page(): (Frame?, boolean)
	return page, compact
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

function ClawHud.aim(secondsLeft: number, name: string?, worth: number?, oneIn: number?)
	local left = math.max(0, math.ceil(secondsLeft))
	clock.Text = tostring(left)
	clock.TextColor3 = if left <= 5 then C.red else C.gold
	prizeName.Text = name or "Line up a toy"
	prizeName.TextColor3 = if name then C.text else C.muted
	local odds = if oneIn and oneIn > 1 then `  •  1 in {Ui.number(oneIn)}` else ""
	prizeWorth.Text = if worth then `Worth {Ui.number(worth)}{odds}` else "You win the one you touch"
	stickKnob.Position = UDim2.fromScale(0.5 + pull.X * 0.32, 0.5 + pull.Y * 0.32)
end

function ClawHud.tip(text: string)
	tip.Text = text
end

function ClawHud.beginSqueeze(count: number)
	for _, child in pips:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for i = 1, count do
		local pip = circle({ Name = "Pip" .. i, Size = UDim2.fromOffset(if compact then 20 else 30, if compact then 20 else 30),
			BackgroundColor3 = C.well, LayoutOrder = i, Parent = pips })
		Ui.border(pip, 3, C.text)
	end
	pips.Visible = true
	tip.Text = if UserInputService.TouchEnabled then "Tap when the ring closes" else "Click or press SPACE when the ring closes"
end

-- draws the ring `untilHit` seconds before its target, around the toy at `at`
function ClawHud.ring(at: Vector3, untilHit: number, lead: number, perfect: number, good: number)
	local camera = Workspace.CurrentCamera
	local point, seen = camera:WorldToViewportPoint(at)
	squeeze.Visible = seen and untilHit < lead
	if not squeeze.Visible or not page then
		return
	end
	local factor = scaler.Scale
	squeeze.Position = UDim2.fromOffset(point.X / factor, point.Y / factor)
	local width = squeeze.Size.X.Offset
	-- one second of ring travel, in pixels of radius
	local speed = width / 2 * GROW / lead
	goodBand.Thickness = good * speed
	perfectBand.Thickness = math.max(4, perfect * speed)
	local size = math.max(0.15, 1 + GROW * untilHit / lead)
	ring.Size = UDim2.fromScale(size, size)
	ringStroke.Color = if math.abs(untilHit) <= perfect then C.gold elseif math.abs(untilHit) <= good then C.green else C.text
end

function ClawHud.hideRing()
	squeeze.Visible = false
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
	end
	ClawHud.pop(WORDS[result], COLORS[result], 0.55)
end

function ClawHud.endSqueeze()
	squeeze.Visible = false
	pips.Visible = false
	tip.Text = ""
end

-- covers the screen in a color; `amount` 1 is solid. Calm mode fades to dark instead of flashing.
function ClawHud.cover(color: Color3, amount: number)
	flash.BackgroundColor3 = if Settings.on("calm") then C.well else color
	flash.BackgroundTransparency = 1 - math.clamp(amount, 0, 1)
end

return ClawHud
