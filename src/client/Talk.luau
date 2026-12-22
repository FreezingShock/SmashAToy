-- The conversation screen: a box that slides up with the character's line typing itself out,
-- answers on the keys 1, 2 and 3 (or tap them), each with an icon for the kind of answer, and a
-- camera that swings round to frame who you are talking to. Walk away, or press Q, to leave.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Actors = require(script.Parent.Actors)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local Prompts = require(script.Parent.Prompts)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Talk = {}

local WALK_AWAY = 4 -- studs walked from where the conversation began
local TYPE_SPEED = 55 -- letters a second
local KEYS = {
	{ Enum.KeyCode.One, Enum.KeyCode.KeypadOne, Enum.KeyCode.DPadLeft },
	{ Enum.KeyCode.Two, Enum.KeyCode.KeypadTwo, Enum.KeyCode.DPadUp },
	{ Enum.KeyCode.Three, Enum.KeyCode.KeypadThree, Enum.KeyCode.DPadRight },
}

-- each kind of answer: its color, its picture in the icon set and, for pictures that are only in
-- the uploaded sheets, a small pixel drawing that stands in until those are uploaded
local KINDS: { [string]: { face: string, icon: string, art: { string }? } } = {
	sell = { face = "yellow", icon = "coin" },
	upgrades = { face = "lime", icon = "up" },
	tools = { face = "orange", icon = "hammer" },
	bags = { face = "cyan", icon = "bag" },
	claw = { face = "cyan", icon = "claw" },
	book = { face = "violet", icon = "book" },
	room = { face = "violet", icon = "machine" },
	ask = { face = "cyan", icon = "help", art = { ".###.", "#...#", "...#.", "..#..", ".....", "..#.." } },
	tip = { face = "yellow", icon = "info", art = { "..#..", "#.#.#", ".###.", "#.#.#", "..#.." } },
	story = { face = "pink", icon = "heart", art = { ".#.#.", "#####", "#####", ".###.", "..#.." } },
	back = { face = "grey", icon = "back", art = { "..#..", ".#...", "#####", ".#...", "..#.." } },
	bye = { face = "red", icon = "close", art = { "#...#", ".#.#.", "..#..", ".#.#.", "#...#" } },
}
Talk.KINDS = KINDS

type Open = {
	id: string,
	model: Model,
	serial: number,
	count: number,
	from: Vector3?,
	text: string,
	shownAt: number,
	typed: boolean,
	answered: boolean,
}

local send: (string, any?) -> () = function() end
local setBusy: (boolean) -> () = function() end

local open: Open? = nil
local gui: ScreenGui
local scale: UIScale
local root: Frame
local panel: Frame? = nil
local bars: { Frame } = {}
local nameLabel: TextLabel, titleLabel: TextLabel, plate: Frame, line: TextLabel
local answers: Frame
local rim: UIStroke
local compact = false
local savedView: number? = nil

local function tween(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

function Talk.isOpen(): boolean
	return open ~= nil
end

local function body(): BasePart?
	local character = Players.LocalPlayer.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- the player's own avatar steps out of the shot while they talk
local function fadeSelf(amount: number)
	local character = Players.LocalPlayer.Character
	if character then
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = amount
			end
		end
	end
end

-- a little to one side of where the player stands, looking at the character's face. The look
-- point sits below the head so the face clears the box at the bottom of the screen.
local function frameShot(model: Model)
	local camera = Workspace.CurrentCamera
	local head = model:FindFirstChild("Head") :: BasePart?
	local me = body()
	if not head or not me then
		return
	end
	local toMe = (me.Position - head.Position) * Vector3.new(1, 0, 1)
	local forward = if toMe.Magnitude > 0.5 then toMe.Unit else Vector3.zAxis
	local side = forward:Cross(Vector3.yAxis)
	local eye = head.Position + forward * 8 + side * 2.5 + Vector3.new(0, 1.5, 0)
	local view = CFrame.lookAt(eye, head.Position - Vector3.new(0, 1.7, 0))
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		savedView = camera.FieldOfView or 70
		camera.CameraType = Enum.CameraType.Scriptable
	end
	tween(camera, 0.55, { CFrame = view, FieldOfView = 52 }, Enum.EasingStyle.Sine)
end

local function releaseShot()
	local camera = Workspace.CurrentCamera
	if savedView then
		tween(camera, 0.3, { FieldOfView = savedView })
		savedView = nil
		camera.CameraType = Enum.CameraType.Custom
	end
end

-- closes this side only
local function close()
	local current = open
	if not current then
		return
	end
	open = nil
	Actors.hush()
	Actors.setPlates(true)
	ContextActionService:UnbindAction("Talk")
	Prompts.setHidden("dialogue", false)
	releaseShot()
	fadeSelf(0)
	local going = panel
	panel = nil
	if going then
		tween(going, 0.2, { Position = UDim2.new(0.5, 0, 1, 420) })
		task.delay(0.25, function()
			going:Destroy()
		end)
	end
	for i, bar in bars do
		tween(bar, 0.25, { Position = if i == 1 then UDim2.new(0, 0, 0, -70) else UDim2.new(0, 0, 1, 70) })
	end
	setBusy(false)
end

function Talk.leave()
	if open then
		close()
		send("leaveTalk")
	end
end

local function finishTyping()
	if open and not open.typed then
		open.typed = true
		line.MaxVisibleGraphemes = -1
		Actors.hush()
	end
end

local function choose(index: number)
	local current = open
	if not current or current.answered or index > current.count then
		return
	end
	current.answered = true
	Actors.nod(current.model)
	send("choose", { index = index, serial = current.serial })
	-- if the server did not take it, let them press again
	task.delay(1, function()
		current.answered = false
	end)
end

local function picture(kind: any, size: number, parent: Instance)
	if not kind.art or Icons.ready(kind.icon) then
		local icon = Icons.new(kind.icon, size, parent)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		return
	end
	local rows = kind.art
	local cell = math.floor(size * 0.8 / #rows)
	local art = Ui.clear({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(cell * #rows[1], cell * #rows), Parent = parent })
	for y, row in rows do
		for x = 1, #row do
			if string.sub(row, x, x) == "#" then
				Ui.box({ Position = UDim2.fromOffset((x - 1) * cell, (y - 1) * cell), Size = UDim2.fromOffset(cell, cell),
					BackgroundColor3 = C.text, Parent = art })
			end
		end
	end
end

local function drawChoices(choices: { any })
	for _, child in answers:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local height = if compact then 40 else 52
	for i, choice in choices do
		local kind = KINDS[choice.icon] or KINDS.ask
		local face = Theme.Faces[kind.face]
		local holder = Ui.clear({ Size = UDim2.new(1, 0, 0, height), LayoutOrder = i, Parent = answers })
		local button = Ui.make("TextButton", { Name = "Choice" .. i, Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(60, 0), BackgroundColor3 = C.card, AutoButtonColor = false, Text = "", Parent = holder })
		Ui.round(14, button)
		local border = Ui.border(button, 3, face[3])
		-- the key to press: it clicks down with the real key, or with the mouse
		local cap = KeyCap.new({ parent = button, text = tostring(i), size = height - 14, accent = face[3],
			anchor = Vector2.new(0, 0.5), position = UDim2.new(0, 8, 0.5, 0) })
		cap.bind(KEYS[i])
		button.MouseButton1Down:Connect(function()
			cap.press("mouse")
		end)
		button.MouseButton1Up:Connect(function()
			cap.release("mouse")
		end)
		local well = Ui.box({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, height, 0.5, 0),
			Size = UDim2.fromOffset(height - 10, height - 10), BackgroundColor3 = face[1], Parent = button }, 10)
		Ui.border(well, 2)
		picture(kind, height - 16, well)
		Ui.text({ Position = UDim2.fromOffset(height * 2, 0), Size = UDim2.new(1, -height * 2 - 150, 1, 0),
			FontFace = Theme.Fonts.button, TextSize = if compact then 17 else 23, TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Text = choice.label, Parent = button })
		if choice.hint then
			Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0, 140, 1, 0),
				FontFace = Theme.Fonts.button, TextSize = if compact then 17 else 23, TextColor3 = C.gold,
				TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, Text = choice.hint, Parent = button })
		end
		button.MouseEnter:Connect(function()
			border.Color = face[1]
			tween(button, 0.1, { Position = UDim2.fromOffset(8, 0) })
		end)
		button.MouseLeave:Connect(function()
			border.Color = face[3]
			cap.release("mouse")
			tween(button, 0.1, { Position = UDim2.fromOffset(0, 0) })
		end)
		button.Activated:Connect(function()
			choose(i)
		end)
		-- the answers fly in one after another
		task.delay(0.07 * i, function()
			tween(button, 0.25, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Back)
		end)
	end
end

local function buildPanel()
	local width = if compact then 620 else 780
	-- a plain box, not Ui.window: the rim takes each character's color and the box slides itself in
	local frame = Ui.box({ Name = "Talk", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 420),
		Size = UDim2.fromOffset(width, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.window,
		Active = true, Parent = root }, 20)
	panel = frame
	rim = Ui.border(frame, 4, C.pink)
	Theme.glow(frame, C.pink, 40, 0.4)
	Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8), Parent = frame })
	Ui.make("UIPadding", { PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 16),
		PaddingRight = UDim.new(0, 16), Parent = frame })

	local header = Ui.clear({ Size = UDim2.new(1, 0, 0, if compact then 30 else 40), LayoutOrder = 1, Parent = frame })
	plate = Ui.box({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = header }, 12)
	Ui.border(plate, 3)
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), Parent = plate })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), Parent = plate })
	nameLabel = Ui.text({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		FontFace = Theme.Fonts.button, TextSize = if compact then 20 else 27, TextColor3 = C.ink, LayoutOrder = 1,
		Text = "", Parent = plate })
	titleLabel = Ui.text({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		TextSize = if compact then 12 else 16, TextColor3 = C.ink, LayoutOrder = 2, Text = "", Parent = plate })
	local leave = Ui.make("TextButton", { Name = "WalkAway", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, if compact then 120 else 160, 1, 0), BackgroundColor3 = C.well, FontFace = Theme.Fonts.hint,
		TextSize = if compact then 9 else 11, TextColor3 = C.muted, Text = if compact then "LEAVE ✕" else "WALK AWAY [Q]",
		Parent = header })
	Ui.round(10, leave)
	leave.Activated:Connect(Talk.leave)

	local speech = Ui.make("TextButton", { Name = "Speech", Size = UDim2.new(1, 0, 0, if compact then 46 else 62),
		BackgroundTransparency = 1, Text = "", LayoutOrder = 2, Parent = frame })
	line = Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.body, TextSize = if compact then 16 else 22,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, Text = "", Parent = speech })
	speech.Activated:Connect(finishTyping)

	answers = Ui.clear({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3, Parent = frame })
	Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8), Parent = answers })
end

local function resize()
	local size = Workspace.CurrentCamera.ViewportSize
	compact = size.Y < 500
	local factor = if compact then math.min(size.X / 844, size.Y / 390) else math.min(size.X / 1280, size.Y / 720)
	factor = math.clamp(factor, 0.5, 1.6)
	scale.Scale = factor
	root.Size = UDim2.fromScale(1 / factor, 1 / factor)
end

local function begin(data: any)
	setBusy(true)
	resize()
	buildPanel()
	Prompts.setHidden("dialogue", true)
	Actors.setPlates(false)
	for i, bar in bars do
		tween(bar, 0.35, { Position = if i == 1 then UDim2.new(0, 0, 0, 0) else UDim2.new(0, 0, 1, 0) })
	end
	tween(panel :: Frame, 0.35, { Position = UDim2.new(0.5, 0, 1, if compact then -8 else -22) }, Enum.EasingStyle.Back)
	-- swallow the number keys, so they answer instead of switching tools
	local bound = { Enum.KeyCode.Q, Enum.KeyCode.ButtonB }
	for _, keys in KEYS do
		for _, key in keys do
			table.insert(bound, key)
		end
	end
	ContextActionService:BindActionAtPriority("Talk", function(_, state, input)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Sink
		end
		for index, keys in KEYS do
			if table.find(keys, input.KeyCode) then
				finishTyping()
				choose(index)
				return Enum.ContextActionResult.Sink
			end
		end
		Talk.leave()
		return Enum.ContextActionResult.Sink
	end, false, 3100, table.unpack(bound))
end

-- a line from the server
function Talk.show(data: any)
	if not data.model or not data.model.Parent then
		send("leaveTalk")
		return
	end
	local same = open ~= nil and open.model == data.model
	if not open then
		begin(data)
	end
	local me = body()
	open = {
		id = data.id,
		model = data.model,
		serial = data.serial,
		count = #data.choices,
		from = if same then (open :: Open).from else me and me.Position,
		text = data.text,
		shownAt = os.clock(),
		typed = false,
		answered = false,
	}
	if not same then
		frameShot(data.model)
		fadeSelf(1)
	end
	rim.Color = data.color
	plate.BackgroundColor3 = data.color
	nameLabel.Text = data.name
	titleLabel.Text = string.upper(data.title)
	line.Text = data.text
	line.MaxVisibleGraphemes = 0
	drawChoices(data.choices)
	Actors.speak(data.model, #data.text / TYPE_SPEED + 0.2)
end

-- the server ended it
function Talk.finish()
	close()
end

function Talk.update()
	local current = open
	if not current then
		return
	end
	if not current.typed then
		local letters = math.floor((os.clock() - current.shownAt) * TYPE_SPEED)
		if letters >= (utf8.len(current.text) or #current.text) then
			finishTyping()
		else
			line.MaxVisibleGraphemes = letters
		end
	end
	local me = body()
	if not me or not current.model.Parent then
		Talk.leave()
		return
	end
	if current.from and ((me.Position - current.from) * Vector3.new(1, 0, 1)).Magnitude > WALK_AWAY then
		Talk.leave()
	end
end

-- `busy` hides the rest of the screen and holds tools while a conversation is up
function Talk.init(sender: (string, any?) -> (), busy: (boolean) -> ())
	send, setBusy = sender, busy
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	gui = Ui.make("ScreenGui", { Name = "Dialogue", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 5,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = playerGui })
	-- cinema bars, outside the scaled root so they always reach both edges
	for i = 1, 2 do
		bars[i] = Ui.box({ Name = "Bar", AnchorPoint = Vector2.new(0, i - 1), Size = UDim2.new(1, 0, 0, 56),
			Position = if i == 1 then UDim2.new(0, 0, 0, -70) else UDim2.new(0, 0, 1, 70), BackgroundColor3 = C.ink,
			BackgroundTransparency = 0.15, Parent = gui })
	end
	root = Ui.clear({ Name = "Root", Size = UDim2.fromScale(1, 1), Parent = gui })
	scale = Ui.make("UIScale", { Parent = root })
	resize()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
	RunService.RenderStepped:Connect(Talk.update)
end

return Talk
