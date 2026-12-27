-- Sprinting and its button. Hold Shift, or toggle with L3 or a tap on the button. On a computer it
-- is a bar with its name; on touch screens a round button above Roblox's jump button, whose ring of
-- blocks runs out around it. The numbers are in shared/Sprint.luau, the spot in HudLayout.
--
-- A walk speed of 0 means something else is holding the player still (title, claw, upgrade), so it
-- is left alone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudLayout"))
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sprint"))

local Device = require(script.Parent.Device)
local Anim = require(script.Parent.Anim)
local CombatCam = require(script.Parent.CombatCam)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local Ring = require(script.Parent.Ring)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Sprint = {}

local FOV, WIDER = 70, 8 -- the view opens up this much at a full run
local WIDEN = 8 -- how quickly, per second
local REST = 1.2 -- seconds without running before starting again is heard

local state = Rules.new()
local latched = false -- switched on by L3 or a tap, until it is pressed again or the bar empties
local running = false
local ran = -math.huge -- when they last ran
local wide = 0 -- 0 to 1, how far the view has opened
local view: any = nil -- the widget's parts
local at: any = nil -- where it was built
local holder: Frame? = nil

local function toggle()
	if latched then
		latched = false
	elseif not state.tired then
		latched = true
	end
	if view then
		Anim.punch(view.body, 1.1)
	end
end

-- the round button's colors: the ring says how much is left, the disk what is going on
local FACE = { idle = C.blue:Lerp(C.ink, 0.62), run = C.gold:Lerp(C.ink, 0.42), tired = C.red:Lerp(C.ink, 0.68) }

local function drawRound()
	local state_ = if state.tired then "tired" elseif running or latched then "run" else "idle"
	view.ring.set(state.stamina, if state.tired then C.red elseif state.stamina < Rules.Recover then C.gold else C.blue)
	if view.state ~= state_ then
		view.state = state_
		view.ring.face(FACE[state_])
		view.icon.Rotation = if state_ == "run" then -10 else 0
		view.lines.Visible = state_ == "run"
		view.shade.Visible = state_ == "tired"
	end
	-- a pop as it comes back full
	if state.stamina >= 1 and view.spent then
		Anim.punch(view.body, 1.14)
	end
	view.spent = state.stamina < 1
end

local function draw()
	if not view then
		return
	end
	if view.ring then
		drawRound()
		return
	end
	view.fill.Size = UDim2.fromScale(state.stamina, 1)
	view.fill.Visible = state.stamina > 0
	local color = if state.tired then C.red elseif state.stamina < Rules.Recover then C.gold else C.blue
	view.fill.BackgroundColor3 = color
	view.setRim(if running or latched then C.gold else color)
	if view.name then
		view.name.Text = if state.tired then "TIRED" else "SPRINT"
		view.name.TextColor3 = if state.tired then C.red elseif running or latched then C.gold else C.text
	end
end

-- the touch button: a ring of blocks round a disk with a winged boot on it
local function round(button: TextButton, body: Frame, size: number)
	body.BackgroundTransparency = 1
	local cells = math.floor(size / 3)
	local ring = Ring.new(body, size, C.blue, cells, cells * 0.13)
	ring.root.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.root.Position = UDim2.fromScale(0.5, 0.5)
	-- a glint near the top of the disk
	for _, glint in { { 0.4, 0.23, 0.17 }, { 0.29, 0.29, 0.07 } } do
		Ui.box({ Name = "Glint", Position = UDim2.fromScale(glint[1], glint[2]), Size = UDim2.fromScale(glint[3], 0.045),
			BackgroundColor3 = C.text, BackgroundTransparency = 0.7, ZIndex = 4, Parent = body }, 2)
	end
	-- speed lines behind the boot while running
	local lines = Ui.clear({ Name = "Lines", Size = UDim2.fromScale(1, 1), ZIndex = 4, Visible = false, Parent = body })
	for i, long in { 0.14, 0.2, 0.11 } do
		Ui.box({ Name = "Line", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.36, 0.36 + i * 0.09),
			Size = UDim2.fromScale(long, 0.045), BackgroundColor3 = C.text, BackgroundTransparency = 0.25, ZIndex = 4,
			Parent = lines }, 2)
	end
	local art = math.floor(size * 0.56)
	local icon = Icons.new("speed", art, body)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.ZIndex = 5
	-- dims the boot while worn out
	local shade = Ui.box({ Name = "Tired", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(art, art), BackgroundColor3 = FACE.tired, BackgroundTransparency = 0.45, ZIndex = 6,
		Visible = false, Parent = body }, art)
	view = { button = button, body = body, ring = ring, icon = icon, lines = lines, shade = shade, spent = false }
	draw()
end

-- builds the button inside `parent` for this HudLayout
function Sprint.make(parent: Frame, layout: any)
	at = layout
	holder = parent
	local spot = layout.sprint
	local small = layout.kind == "phone"
	local button, body = Anim.tile({ Name = "SprintBar", AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -spot.right, 1, -spot.bottom), Size = UDim2.fromOffset(spot.width, spot.height),
		Selectable = false, Parent = parent }, { hover = 1.04, press = 0.94 })
	local reach = HudLayout.reach(layout)
	Ui.reach(button, body, reach, reach)
	button.Activated:Connect(toggle)
	Tooltip.attach(button, Tips.sprint, { side = "top" })
	if spot.round then
		round(button, body, spot.width)
		return
	end
	body.BackgroundColor3 = C.window
	body.BackgroundTransparency = 0.1
	Ui.round(9, body)
	local setRim = Ui.rim(body, C.blue)

	local thick = if small then 8 else 10
	local art = spot.height - thick - (if small then 12 else 16)
	local icon = Icons.new("speed", art, body)
	icon.Position = if small then UDim2.fromOffset(math.floor((spot.width - art) / 2), 4) else UDim2.fromOffset(8, 5)

	local name: TextLabel? = nil
	if not small then
		name = Ui.text({ Position = UDim2.fromOffset(art + 12, 5), Size = UDim2.new(1, -art - 18, 0, art),
			FontFace = Theme.Fonts.button, TextSize = 17, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left,
			Text = "SPRINT", Parent = body })
		Theme.outline(name, nil, 0.12)
		local cap = KeyCap.new({ parent = body, text = "Shift", size = 34, anchor = Vector2.new(1, 0),
			position = UDim2.new(1, -7, 0, math.floor(5 + art / 2 - 17)), zIndex = 3, accent = Theme.Faces.violet[3] })
		cap.bind({ Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift })
		local label = name :: TextLabel
		Device.watch(cap.root, function(device)
			cap.root.Visible = device == "key"
			label.Size = UDim2.new(1, -art - (if device == "key" then 92 else 18), 0, art)
		end)
	end

	local back = Ui.box({ Name = "Stamina", Position = UDim2.new(0, 9, 1, -thick - 6), Size = UDim2.new(1, -18, 0, thick),
		BackgroundColor3 = C.well, Parent = body }, 4)
	Ui.border(back, 2)
	local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(1, 1), Parent = back }, 4)

	view = { button = button, body = body, setRim = setRim, fill = fill, name = name }
	draw()
end

-- the window changed shape
function Sprint.fit(layout: any)
	local old = at
	if not old or not view or not holder then
		return
	end
	local same = old.kind == layout.kind
	for key, value in layout.sprint do
		same = same and old.sprint[key] == value
	end
	at = layout
	if not same and (holder :: Frame).Parent then
		view.button:Destroy()
		Sprint.make(holder :: Frame, layout)
	end
end

-- its button; Shift and L3 sprint either way
function Sprint.show(on: boolean)
	if view then
		if on and not view.button.Visible then
			Anim.slide(view.button, Vector2.new(320, 0))
		end
		view.button.Visible = on
	end
end

function Sprint.arrive()
	if view then
		Anim.slide(view.button, Vector2.new(320, 0))
	end
end

function Sprint.running(): boolean
	return running
end

local function holding(): boolean
	if UserInputService:GetFocusedTextBox() then
		return false
	end
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
end

function Sprint.update(dt: number)
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local walk = StarterPlayer.CharacterWalkSpeed
	local free = humanoid ~= nil and humanoid.WalkSpeed > 0
	local moving = free and (humanoid :: Humanoid).MoveDirection.Magnitude > 0.1
	running = Rules.step(state, dt, latched or holding(), moving)
	if running then
		if os.clock() - ran > REST then
			Fx.play("sprint_on")
		end
		ran = os.clock()
	end
	if state.tired then
		latched = false
	end
	if free then
		local speed = if running then Rules.Speed else walk
		-- only between the two speeds this owns
		local now = (humanoid :: Humanoid).WalkSpeed
		if now ~= speed and (now == walk or now == Rules.Speed) then
			(humanoid :: Humanoid).WalkSpeed = speed
		end
	end

	-- the view opens up a little while running; other cameras are Scriptable and keep their own
	local camera = Workspace.CurrentCamera
	local goal = if running and not Anim.reduced() then 1 else 0
	wide += (goal - wide) * math.min(1, dt * WIDEN)
	if math.abs(goal - wide) < 0.01 then
		wide = goal
	end
	if camera.CameraType == Enum.CameraType.Custom and not CombatCam.active() then
		local now = camera.FieldOfView or FOV
		-- the second half puts back a wider view that a conversation saved mid-run and returned to
		if wide > 0 or (now > FOV and now <= FOV + WIDER) then
			camera.FieldOfView = FOV + WIDER * wide
		end
	end
	draw()
end

function Sprint.init()
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.ButtonL3 then
			toggle()
		end
	end)
	Players.LocalPlayer.CharacterAdded:Connect(function()
		state, latched, running = Rules.new(), false, false
	end)
end

return Sprint
