-- The conversation screen: a slim ticket along the bottom with the character's line, the answers as
-- arcade buttons stacked above its right end, and a camera that frames whoever is talking on the left.
-- Keys 1, 2 and 3 answer (A, X and Y on a controller, or tap). Q, B, the Leave button or simply
-- walking off ends it. The lines are in shared/Dialogue.luau, the camera angles in shared/TalkShot.luau.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local Badges = require(Shared:WaitForChild("Badges"))
local Dialogue = require(Shared:WaitForChild("Dialogue"))
local TalkShot = require(Shared:WaitForChild("TalkShot"))

local Actors = require(script.Parent.Actors)
local Anim = require(script.Parent.Anim)
local CombatCam = require(script.Parent.CombatCam)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local Prompts = require(script.Parent.Prompts)
local Rich = require(script.Parent.Rich)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ticket = require(script.Parent.Ticket)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Talk = {}

local WALK_AWAY = 5 -- studs walked from where the conversation began
local TYPE_SPEED = 60 -- letters a second
local PAUSE = { [","] = 0.1, ["."] = 0.22, ["!"] = 0.22, ["?"] = 0.22 } -- seconds more, before the next word
local KEYS = {
	{ Enum.KeyCode.One, Enum.KeyCode.KeypadOne, Enum.KeyCode.ButtonA },
	{ Enum.KeyCode.Two, Enum.KeyCode.KeypadTwo, Enum.KeyCode.ButtonX },
	{ Enum.KeyCode.Three, Enum.KeyCode.KeypadThree, Enum.KeyCode.ButtonY },
}
local PAD = { "A", "X", "Y" }
local LEAVE = { Enum.KeyCode.Q, Enum.KeyCode.ButtonB }

-- sizes in design pixels; everything is scaled together to fit the screen
local BIG = { width = 780, height = 96, seal = 128, bottom = 20, text = 22, name = 20, title = 14, answer = 52,
	answerWidth = 334, leave = 40, leaveWidth = 136, gap = 10, label = 21 }
local SMALL = { width = 480, height = 62, seal = 82, bottom = 8, text = 14, name = 13, title = 10, answer = 38,
	answerWidth = 214, leave = 32, leaveWidth = 84, gap = 7, label = 14 }

type Open = {
	id: string,
	model: Model,
	serial: number,
	count: number,
	from: Vector3?,
	times: { number }, -- when each letter shows, in seconds from shownAt
	shownAt: number,
	typed: boolean,
	answered: boolean,
}
type Bar = { root: Frame, line: TextLabel, seal: Frame, answers: Frame, walked: (number) -> () }

local send: (string, any?) -> () = function() end
local setBusy: (boolean) -> () = function() end

local open: Open? = nil
local bar: Bar? = nil
local size = BIG
local gui: ScreenGui
local scale: UIScale
local root: Frame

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
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = amount
			end
		end
	end
end

-- foreground clutter --------------------------------------------------------------

local hidden: { [Instance]: boolean } = {} -- what the camera hid, and whether a sign was on

local function unhide()
	for thing, was in hidden do
		if thing:IsA("BasePart") then
			thing.LocalTransparencyModifier = 0
		else
			(thing :: any).Enabled = was
		end
	end
	table.clear(hidden)
end

local function hide(part: BasePart)
	part.LocalTransparencyModifier = 1
	hidden[part] = true
	for _, child in part:GetChildren() do
		if (child:IsA("SurfaceGui") or child:IsA("BillboardGui")) and hidden[child] == nil then
			hidden[child] = child.Enabled
			child.Enabled = false
		end
	end
end

local function longest(parts: { BasePart }): number
	local low, high = parts[1].Position, parts[1].Position
	for _, part in parts do
		local reach = part.Size.Magnitude / 2
		low = low:Min(part.Position - Vector3.one * reach)
		high = high:Max(part.Position + Vector3.one * reach)
	end
	local size = high - low
	return math.max(size.X, size.Y, size.Z)
end

-- hides what stands right by the lens, a whole prop at a time; `floor` and below is left alone
local function declutter(eye: Vector3, floor: number, skip: { Instance })
	unhide()
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	for _, part in Workspace:GetPartBoundsInRadius(eye, TalkShot.Clutter, params) do
		local size = part.Size
		if hidden[part] or math.max(size.X, size.Y, size.Z) > TalkShot.ClutterSize or part.Position.Y + size.Y / 2 < floor then
			continue
		end
		local prop = { part }
		local model = part.Parent
		if model and model:IsA("Model") then
			local all = {}
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(all, d)
				end
			end
			if longest(all) <= TalkShot.ClutterSize * 1.5 then
				prop = all
			end
		end
		for _, each in prop do
			hide(each)
		end
	end
end

-- the camera -------------------------------------------------------------------

type Rig = {
	eyes: Vector3,
	shot: TalkShot.Shot,
	front: Vector3,
	side: number,
	distance: number,
	from: CFrame,
	fromFov: number,
	at: number,
}
type Home = { offset: CFrame, fov: number }
type Return = { from: CFrame, fromFov: number, home: Home, at: number, last: CFrame }

local rig: Rig? = nil
local home: Home? = nil -- the player's own view, measured from their body
local returning: Return? = nil
local RETURN = 0.3 -- seconds

local function ease(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

-- how many studs from `from` toward `to` the camera can see through
local function clear(from: Vector3, to: Vector3, skip: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	for _ = 1, 8 do
		params.FilterDescendantsInstances = skip
		local hit = Workspace:Raycast(from, to - from, params)
		if not hit then
			break
		elseif (hit.Instance :: BasePart).Transparency < 0.8 then
			return (hit.Position - from).Magnitude
		end
		-- glass and invisible helpers do not count
		table.insert(skip, hit.Instance)
	end
	return (to - from).Magnitude
end

local function frameShot(model: Model, name: string)
	local shot = TalkShot.List[name] or TalkShot.List.hello
	local stand, me = model.PrimaryPart, body()
	if not stand or not me then
		return
	end
	CombatCam.stop()
	local camera = Workspace.CurrentCamera
	if returning then
		home = returning.home
		returning = nil
	elseif not home then
		home = { offset = CFrame.new(me.Position):ToObjectSpace(camera.CFrame), fov = camera.FieldOfView or 70 }
	end
	camera.CameraType = Enum.CameraType.Scriptable
	-- from where they stand, not from the head: it bobs
	local eyes = (stand.CFrame * CFrame.new(0, 1.6, 0)).Position
	local front = TalkShot.front(stand.CFrame.LookVector, me.Position - eyes)
	local side, distance = TalkShot.place(eyes, front, shot, function(from, to)
		return clear(from, to, { model, me.Parent :: Instance })
	end)
	rig = { eyes = eyes, shot = shot, front = front, side = side, distance = distance, from = camera.CFrame,
		fromFov = camera.FieldOfView or 70, at = os.clock() }
	local eye = TalkShot.eye(eyes, front, shot, side, distance)
	declutter(eye, stand.Position.Y - 2, { model, me.Parent :: Instance })
	Actors.watch(model, eye)
end

local function moveCamera()
	local camera = Workspace.CurrentCamera
	local now = os.clock()
	if rig then
		local r = rig :: Rig
		local still = Anim.reduced()
		local creep = if still then 0 else TalkShot.Push * ease((now - r.at) / TalkShot.PushSeconds)
		local eye = TalkShot.eye(r.eyes, r.front, r.shot, r.side, r.distance)
		local view, fov = TalkShot.view(r.eyes, eye, r.shot, camera.ViewportSize.X / camera.ViewportSize.Y)
		view += (r.eyes - eye) * creep
		local t = if still then 1 else ease((now - r.at) / TalkShot.Seconds)
		camera.CFrame = r.from:Lerp(view, t)
		camera.FieldOfView = r.fromFov + (fov - r.fromFov) * t
	elseif returning then
		local r = returning :: Return
		-- the claw machine or another scene took the camera meanwhile: it is theirs
		if camera.CameraType ~= Enum.CameraType.Scriptable or (camera.CFrame.Position - r.last.Position).Magnitude > 0.05 then
			returning = nil
			return
		end
		local me = body()
		local t = ease((now - r.at) / RETURN)
		if t < 1 and me then
			local goal = CFrame.new(me.Position) * r.home.offset
			camera.CFrame = r.from:Lerp(goal, t)
			camera.FieldOfView = r.fromFov + (r.home.fov - r.fromFov) * t
			r.last = camera.CFrame
			return
		end
		returning = nil
		camera.FieldOfView = r.home.fov
		camera.CameraType = Enum.CameraType.Custom
	end
end

-- back to the player's own view, gliding if they are still nearby
local function releaseShot()
	local camera, back = Workspace.CurrentCamera, home
	rig, home = nil, nil
	unhide()
	Actors.watch(nil)
	if not back then
		return
	end
	local me = body()
	if me and not Anim.reduced() and (camera.CFrame.Position - me.Position).Magnitude < 40 then
		returning = { from = camera.CFrame, fromFov = camera.FieldOfView, home = back, at = os.clock(), last = camera.CFrame }
	else
		camera.FieldOfView = back.fov
		camera.CameraType = Enum.CameraType.Custom
	end
end

-- opening and closing ------------------------------------------------------------

-- closes this side only
local function close()
	if not open then
		return
	end
	open = nil
	Actors.hush()
	Actors.setPlates(true)
	ContextActionService:UnbindAction("Talk")
	Prompts.setHidden("dialogue", false)
	releaseShot()
	fadeSelf(0)
	if bar then
		Anim.close(bar.root)
		bar = nil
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
	if open and bar and not open.typed then
		open.typed = true
		bar.line.MaxVisibleGraphemes = -1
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

-- drawing ------------------------------------------------------------------------

-- "key", "pad" or "touch": what the player is using now
local function device(): KeyCap.Kind
	local last = UserInputService:GetLastInputType()
	if last and string.find(last.Name, "Gamepad") then
		return "pad"
	end
	return if last == Enum.UserInputType.Touch or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) then "touch" else "key"
end

-- An arcade button that reads from the left: its key, its picture, the words, and an amount on the right.
local function wideButton(props: { name: string, position: UDim2, size: Vector2, face: string, text: string, textSize: number, icon: string?,
	hint: string?, key: string, pad: string, codes: { Enum.KeyCode } }, onClick: () -> ()): Ui.Button
	local width, height = props.size.X, props.size.Y
	local button = Ui.button({ parent = (bar :: Bar).answers, face = props.face, size = UDim2.fromOffset(width, height),
		position = props.position, anchor = Vector2.new(0.5, 0.5) }, onClick)
	button.root.Name = props.name
	local face = height - math.max(4, math.floor(height / 10)) -- without the dark lip
	local x = math.floor(height * 0.2)
	local using = device()
	if using ~= "touch" then
		local cap = KeyCap.new({ parent = button.body, text = if using == "pad" then props.pad else props.key, kind = using,
			size = math.floor(height * 0.66), accent = Theme.Faces[props.face][3], anchor = Vector2.new(0, 0.5),
			position = UDim2.fromOffset(x, face / 2), zIndex = 3 })
		cap.bind(props.codes)
		button.root.MouseButton1Down:Connect(function()
			cap.press("mouse")
		end)
		button.root.MouseButton1Up:Connect(function()
			cap.release("mouse")
		end)
		button.root.MouseLeave:Connect(function()
			cap.release("mouse")
		end)
		x += math.floor(height * 0.8)
	end
	if props.icon then
		local art = math.floor(height * 0.8)
		local icon = Icons.new(props.icon, art, button.body)
		icon.Position = UDim2.fromOffset(x, math.floor((face - art) / 2))
		icon.ZIndex = 3
		x += art + math.floor(height * 0.14)
	end
	local label = button.label
	label.Text, label.TextSize = props.text, props.textSize
	local alone = using == "touch" and not props.icon
	x = if alone then 4 else x
	label.TextXAlignment = if alone then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	label.Position = UDim2.fromOffset(x, 0)
	label.Size = UDim2.new(1, -x - 4, 0, face)
	if props.hint then
		local hint = Ui.text({ Name = "Hint", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -math.floor(height * 0.26), 0, label.Position.Y.Offset),
			Size = UDim2.fromOffset(110, face), FontFace = if string.find(props.hint, "%d") then Theme.Fonts.value else Theme.Fonts.button, TextSize = props.textSize, TextColor3 = C.cream,
			TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, Text = props.hint, ZIndex = 2, Parent = button.body })
		Theme.outline(hint, nil, 0.14)
	end
	return button
end

-- the answers, bottom up from the bar, with Leave last and smaller
local function drawAnswers(choices: { any })
	local now = bar :: Bar
	now.answers:ClearAllChildren()
	local buttons = {}
	local y = 0
	-- positions are the buttons' middles, counted up from the bottom of the stack
	local function place(width: number, height: number): UDim2
		local at = UDim2.new(1, -width / 2, 1, -y - height / 2)
		y += height + size.gap
		return at
	end
	local leave = wideButton({ name = "Leave", position = place(size.leaveWidth, size.leave), size = Vector2.new(size.leaveWidth, size.leave),
		face = "grey", text = "Leave", textSize = math.floor(size.label * 0.9), key = "Q", pad = "B", codes = LEAVE }, Talk.leave)
	-- fills up as the player walks off
	local fill = Ui.box({ Name = "Walked", Size = UDim2.fromScale(0, 0.86), BackgroundColor3 = C.text, BackgroundTransparency = 0.6,
		Visible = false, ZIndex = 2, Parent = leave.body }, 6)
	now.walked = function(share)
		fill.Visible = share > 0.12
		fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 0.86)
	end
	for i = #choices, 1, -1 do
		local choice = choices[i]
		local button = wideButton({ name = "Choice" .. i, position = place(size.answerWidth, size.answer),
			size = Vector2.new(size.answerWidth, size.answer), face = choice.face or "violet", text = choice.label, textSize = size.label,
			icon = choice.icon, hint = choice.hint, key = tostring(i), pad = PAD[i], codes = KEYS[i] }, function()
			choose(i)
		end)
		table.insert(buttons, 1, button.root)
	end
	table.insert(buttons, leave.root)
	Anim.stagger(buttons, { delay = 0.12 })
end

local function drawBar(data: any)
	local width, height, seal = size.width, size.height, size.seal
	local face = Ticket.face(data.color)
	-- in the middle, so it grows from its middle
	local holder = Ui.clear({ Name = "Talk", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -size.bottom),
		Size = UDim2.fromOffset(width, height), Parent = root })
	local body_ = Ui.clear({ Name = "Ticket", Size = UDim2.fromScale(1, 1), Active = true, Parent = holder })
	Ticket.body(body_, width, height, face)
	-- a dark pane behind the words: they are for reading, so they get the calmest part
	local rim = math.floor(height * 0.14)
	Ui.box({ Name = "Pane", Position = UDim2.fromOffset(rim, rim), Size = UDim2.new(1, -rim * 2, 1, -rim * 2), BackgroundColor3 = C.window,
		BackgroundTransparency = 0.18, Parent = body_ })

	local medal = Ticket.seal(holder, face, seal, Badges.of({ character = data.id }))
	medal.Position = UDim2.new(0, math.floor(seal * 0.36), 0.5, 0)
	local picture = Icons.new(data.icon or "heart", math.floor(seal * 0.6), medal)
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.ZIndex = 3

	-- who is talking, stamped across the top edge
	local left = math.floor(seal * 0.88)
	local names = Ui.clear({ Name = "Names", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(left, 2),
		Size = UDim2.fromOffset(0, size.name + 12), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 5, Parent = holder })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), Parent = names })
	Tag.new(names, { text = data.name, color = data.color }, size.name, size.name + 12).LayoutOrder = 1
	Tag.new(names, if data.job then Tag.job(data.job) else { text = data.title }, size.title, size.title + 12).LayoutOrder = 2

	-- a press on the bar shows the whole line at once
	local speech = Ui.make("TextButton", { Name = "Speech", Position = UDim2.fromOffset(left, 0), Size = UDim2.new(1, -left - rim * 2, 1, 0),
		BackgroundTransparency = 1, Text = "", ZIndex = 4, Parent = holder })
	local line = Ui.text({ Name = "Line", Position = UDim2.fromOffset(0, math.floor(height * 0.23)), Size = UDim2.new(1, 0, 1, -math.floor(height * 0.35)),
		FontFace = Theme.Fonts.talk, TextSize = size.text, RichText = true, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center, Text = "", ZIndex = 4, Parent = speech })
	speech.Activated:Connect(finishTyping)

	local answers = Ui.clear({ Name = "Answers", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 0, -size.gap - 4),
		Size = UDim2.fromOffset(size.answerWidth, size.answer * 3 + size.leave + size.gap * 3), Parent = holder })
	bar = { root = holder, line = line, seal = medal, answers = answers, walked = function() end }
	Anim.open(holder, { from = 0.94, rise = 40 })
	Anim.stamp(medal, 1.5, -25, 0.08)
end

local function resize()
	local view = Workspace.CurrentCamera.ViewportSize
	local small = view.Y < 500
	size = if small then SMALL else BIG
	local factor = if small then math.min(view.X / 844, view.Y / 390) else math.min(view.X / 1280, view.Y / 720)
	factor = math.clamp(factor, 0.5, 1.6)
	scale.Scale = factor
	root.Size = UDim2.fromScale(1 / factor, 1 / factor)
end

-- *stars* become colored words; everything else, a player's name too, is shown as typed
local function colored(text: string): string
	local safe = string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")
	return (string.gsub(safe, "%*(.-)%*", function(word)
		return Rich.paint(word, C.gold)
	end))
end

-- when each letter appears: steady, with a breath after commas and sentences
local function timing(text: string): { number }
	local times, at, held = {}, 0, 0
	for _, code in utf8.codes(text) do
		local letter = utf8.char(code)
		if letter == " " then
			at += held
			held = 0
		else
			held = PAUSE[letter] or 0
		end
		at += 1 / TYPE_SPEED
		table.insert(times, at)
	end
	return times
end

local function begin(data: any)
	setBusy(true)
	resize()
	drawBar(data)
	Prompts.setHidden("dialogue", true)
	Actors.setPlates(false)
	fadeSelf(1)
	-- swallow the keys, so they answer instead of switching tools or jumping
	local bound = table.clone(LEAVE)
	for _, keys in KEYS do
		table.move(keys, 1, #keys, #bound + 1, bound)
	end
	ContextActionService:BindActionAtPriority("Talk", function(_, state, input)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Sink
		end
		for index, keys in KEYS do
			if table.find(keys, input.KeyCode) then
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
	local last = open
	if last and last.model ~= data.model then
		close()
		last = nil
	end
	if not last then
		begin(data)
	end
	local me = body()
	local plain = Dialogue.plain(data.text)
	local times = timing(plain)
	open = {
		id = data.id,
		model = data.model,
		serial = data.serial,
		count = #data.choices,
		from = if last then last.from else me and me.Position,
		times = times,
		shownAt = os.clock(),
		typed = false,
		answered = false,
	}
	frameShot(data.model, data.shot)
	local now = bar :: Bar
	now.line.Text = colored(data.text)
	now.line.MaxVisibleGraphemes = 0
	drawAnswers(data.choices)
	if last then
		Anim.punch(now.seal)
	end
	Actors.speak(data.model, (times[#times] or 0) + 0.2)
end

-- the server ended it
function Talk.finish()
	close()
end

function Talk.update()
	moveCamera()
	local current = open
	if not current or not bar then
		return
	end
	if not current.typed then
		local since, shown = os.clock() - current.shownAt, math.max(0, bar.line.MaxVisibleGraphemes)
		while current.times[shown + 1] and current.times[shown + 1] <= since do
			shown += 1
		end
		bar.line.MaxVisibleGraphemes = shown
		if shown >= #current.times then
			finishTyping()
		end
	end
	local me = body()
	if not me or not current.model.Parent then
		Talk.leave()
		return
	end
	if current.from then
		local walked = ((me.Position - current.from) * Vector3.new(1, 0, 1)).Magnitude
		bar.walked(walked / WALK_AWAY)
		if walked > WALK_AWAY then
			Talk.leave()
		end
	end
end

-- `busy` hides the rest of the screen and holds tools while a conversation is up
function Talk.init(sender: (string, any?) -> (), busy: (boolean) -> ())
	send, setBusy = sender, busy
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	gui = Ui.make("ScreenGui", { Name = "Dialogue", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 5,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = playerGui })
	root = Ui.clear({ Name = "Root", Size = UDim2.fromScale(1, 1), Parent = gui })
	scale = Ui.make("UIScale", { Parent = root })
	resize()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		-- a conversation keeps the sizes it was drawn with until it ends
		if not open then
			resize()
		end
	end)
	-- after the character animation, so the shot never trails a frame
	RunService.RenderStepped:Connect(FrameCost.wrap("talk", Talk.update))
end

return Talk
