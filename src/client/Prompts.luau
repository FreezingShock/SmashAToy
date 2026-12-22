-- The game's own proximity prompts, in three stages. Far away there is nothing. Coming closer, a
-- small beacon with the object's icon pops up. In reach, the beacon opens into a card with the
-- name, the action and the key (or a tap button). Walking away plays it all backwards.
-- What each object looks like is in Shared/PromptStyles.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GlowLooks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GlowLooks"))
local Rarity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rarity"))
local Styles = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PromptStyles"))
local Anim = require(script.Parent.PromptAnim)
local Art = require(script.Parent.Art)
local GuideTrail = require(script.Parent.GuideTrail)
local Icons = require(script.Parent.Icons)
local Highlighter = require(script.Parent.Highlighter)
local KeyCap = require(script.Parent.KeyCap)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Pixel = require(script.Parent.Pixel)
local Ui = require(script.Parent.Ui)
local UiAnim = require(script.Parent.Anim)
local C = Theme.Colors

local Prompts = {}

local MAX_BEACONS = 4 -- the nearest ones only, so a wall of machines stays readable
local OPEN_TIME, CLOSE_TIME = 0.42, 0.24
local CARD_W, CARD_H = 330, 94
local FACE_W = CARD_W - 52 - 80
local BUTTON_TRAVEL = 6 -- how far the action button sinks with its key
local SPARKS = 10

type View = {
	prompt: ProximityPrompt,
	style: any,
	gui: BillboardGui,
	card: Frame,
	cardScale: UIScale,
	hit: TextButton,
	title: TextLabel,
	action: TextLabel,
	face: GuiObject,
	faceGradient: UIGradient,
	lip: GuiObject,
	paintRim: (Color3) -> (),
	setRarity: (spec: any) -> (),
	rarity: Frame,
	iconTile: Frame,
	icon: GuiObject?,
	iconName: string,
	key: KeyCap.KeyCap,
	holdFill: Frame,
	beacon: Frame,
	beaconScale: UIScale,
	beaconIcon: GuiObject?,
	sparks: { { part: Frame, dx: number, dy: number } },
	open: number, -- 0 to 1
	near: number, -- the beacon, 0 to 1
	pose: any,
	holding: number?, -- when the hold began
	punch: number, -- time of the last trigger
	age: number,
}

local tracked: { [ProximityPrompt]: boolean } = {}
local views: { [ProximityPrompt]: View } = {}
local hidden: { [string]: boolean } = {} -- reasons other screens gave for no prompts
local shown: { [ProximityPrompt]: string } = {} -- in reach, with the input type
-- every prompt Roblox is offering, styled or not, so no other control takes its key
local offered: { [ProximityPrompt]: boolean } = {}
local container: Instance
local calm: () -> boolean = function()
	return false
end
local onTrigger: (() -> ())? = nil

-- whose room is it in: "mine" (or the shared hall), "theirs", or "empty" (nobody has claimed it)
local function ownership(prompt: Instance): string
	local node: Instance? = prompt
	while node do
		local owner = node:GetAttribute("Owner")
		if owner ~= nil then
			return if owner == Players.LocalPlayer.UserId then "mine" else "theirs"
		elseif string.match(node.Name, "^Plot%d+$") then
			return "empty"
		end
		node = node.Parent
	end
	return "mine"
end

local function positionOf(prompt: ProximityPrompt): Vector3?
	local parent = prompt.Parent
	if not parent then
		return nil
	elseif parent:IsA("BasePart") then
		return parent.Position
	elseif parent:IsA("Attachment") then
		return parent.WorldPosition
	elseif parent:IsA("Model") then
		return parent:GetPivot().Position
	end
	return nil
end

-- the neon color: the rarity's own when the object has one (PromptRarity), else the style's
local function rimOf(prompt: ProximityPrompt, style: any, faceName: string): Color3
	local info = Rarity.Info[prompt:GetAttribute("PromptRarity") or ""]
	if info then
		return Color3.fromRGB(info.trim[1], info.trim[2], info.trim[3])
	end
	return style.rim or Theme.Faces[faceName][1]
end

-- what to show right now
local function looks(prompt: ProximityPrompt, style: any): (string, string, string)
	return style.face, style.icon, string.upper(prompt.ActionText)
end

local function keyName(prompt: ProximityPrompt, input: string): string
	if input == "Gamepad" then
		return (string.gsub(prompt.GamepadKeyCode.Name, "^Button", ""))
	elseif input == "Touch" then
		return "TAP"
	end
	return prompt.KeyboardKeyCode.Name
end

local function newIcon(name: string, size: number, parent: Instance): GuiObject
	local icon = Icons.new(name, size, parent)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.ZIndex = 4
	return icon
end

local function build(prompt: ProximityPrompt): View
	local style = Styles.resolve(prompt)
	local faceName, iconName = looks(prompt, style)
	local rimColor = rimOf(prompt, style, faceName)

	-- it lives in PlayerGui: buttons take input there and icons draw reliably
	local gui: BillboardGui = Ui.make("BillboardGui", {
		Name = "Prompt",
		Adornee = prompt.Parent,
		Size = UDim2.fromOffset(440, 260),
		StudsOffsetWorldSpace = Vector3.new(0, style.beaconLift, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Active = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})

	local card = Ui.clear({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(CARD_W, CARD_H),
		Visible = false,
		Parent = gui,
	})
	local cardScale: UIScale = Ui.make("UIScale", { Parent = card })

	-- the little pointer under the card, three blocks getting narrower
	local tail = {}
	for i, width in { 28, 18, 8 } do
		local y = (i - 1) * 5
		Ui.box({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, y),
			Size = UDim2.fromOffset(width + 8, 8),
			BackgroundColor3 = C.ink,
			Parent = card,
		})
		tail[i] = Ui.box({
			Name = "Tail",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, y),
			Size = UDim2.fromOffset(width, 5),
			BackgroundColor3 = rimColor,
			ZIndex = 2,
			Parent = card,
		})
	end

	-- the pixel border every card in the game wears
	local window = Ui.box(
		{ Name = "Window", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, ZIndex = 2, Parent = card },
		9
	)
	local paintWindow = Ui.rim(window, rimColor)
	Theme.glow(window, rimColor, 24, 0.35)

	-- the whole card is the tap target on phones and can be clicked with a mouse
	local hit: TextButton = Ui.make("TextButton", {
		Name = "Hit",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 9,
		Parent = card,
	})

	local iconTile = Ui.box({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(8, CARD_H / 2),
		Size = UDim2.fromOffset(70, 70),
		BackgroundColor3 = C.card,
		Rotation = -6,
		ZIndex = 3,
		Parent = card,
	}, 9)
	local paintTile = Ui.rim(iconTile, rimColor)
	Theme.glow(iconTile, rimColor, 16, 0.4)

	-- the rarity on its own pixel plate, then the name
	local heading = Ui.clear({
		Name = "Heading",
		Position = UDim2.fromOffset(52, 8),
		Size = UDim2.fromOffset(CARD_W - 60, 28),
		ZIndex = 4,
		Parent = card,
	})
	Ui.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 7),
		Parent = heading,
	})
	local rarityPlate, setRarity = Tag.new(heading, nil, 14, 26)
	rarityPlate.Name, rarityPlate.LayoutOrder = "Plate", 1
	rarityPlate.Visible = false
	local title = Ui.text({
		Name = "Title",
		Size = UDim2.fromOffset(0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		TextSize = 21,
		TextWrapped = false,
		LayoutOrder = 2,
		ZIndex = 4,
		Parent = heading,
	})
	Theme.outline(title, nil, 0.11)

	-- the action button stands on a lip, so it can sink when its key does
	local function slab(name: string, y: number): GuiObject
		local props = {
			Name = name,
			Position = UDim2.fromOffset(52, y),
			Size = UDim2.fromOffset(FACE_W, 30),
			ZIndex = 3,
			Parent = card,
		}
		if Art.ready("button") then
			local art = Art.new("button", props, 0.5)
			art.Name = name
			return art
		end
		props.BackgroundColor3 = C.text
		local box = Ui.box(props, 4)
		Ui.border(box, 3)
		return box
	end
	local lip = slab("Lip", 48 + BUTTON_TRAVEL)
	local face = slab("Face", 48)
	local faceGradient = Theme.gradient(face, { C.text, C.text })
	local action = Ui.text({
		Name = "Action",
		Position = UDim2.fromOffset(52, 50),
		Size = UDim2.fromOffset(FACE_W, 30),
		FontFace = Theme.Fonts.button,
		TextSize = 21,
		TextWrapped = false,
		ZIndex = 5,
		Parent = card,
	})
	Theme.outline(action, nil, 0.12)

	local function sink(down: boolean)
		local travel = if down then BUTTON_TRAVEL else 0
		for label, y in { [face] = 48, [action] = 50 } do
			local goal = { Position = UDim2.fromOffset(52, y + travel) }
			if UiAnim.reduced() then
				(label :: GuiObject).Position = goal.Position
			else
				local style = if down then Enum.EasingStyle.Quad else Enum.EasingStyle.Back
				UiAnim.tween(label, if down then UiAnim.Time.press else UiAnim.Time.release, goal, style)
			end
		end
	end
	local key = KeyCap.new({
		parent = card,
		text = "E",
		size = 56,
		position = UDim2.fromOffset(CARD_W - 40, 62),
		anchor = Vector2.new(0.5, 0.5),
		zIndex = 4,
		onDown = sink,
	})

	local holdFill = Ui.box({
		Name = "Hold",
		Position = UDim2.new(0, 52, 1, -6),
		Size = UDim2.fromOffset(0, 4),
		BackgroundColor3 = C.neon,
		ZIndex = 6,
		Parent = card,
	}, 2)

	local sparks = {}
	local colors = { Theme.Colors.pink, Theme.Colors.gold, Theme.Colors.blue, Theme.Colors.green, rimColor }
	for i = 1, SPARKS do
		local angle = i / SPARKS * math.pi * 2
		local part = Ui.box({
			Name = "Spark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = colors[i % #colors + 1],
			Visible = false,
			ZIndex = 8,
			Parent = card,
		}, 2)
		sparks[i] = { part = part, dx = math.cos(angle), dy = math.sin(angle) }
	end

	local beacon = Ui.box({
		Name = "Beacon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(46, 46),
		BackgroundColor3 = C.window,
		Visible = false,
		Parent = gui,
	}, 9)
	local paintBeacon = Ui.rim(beacon, rimColor)
	Theme.glow(beacon, rimColor, 16, 0.35)
	local beaconScale: UIScale = Ui.make("UIScale", { Parent = beacon })

	local function paintRim(color: Color3)
		paintWindow(color)
		paintTile(color)
		paintBeacon(color)
		for _, part in tail do
			part.BackgroundColor3 = color
		end
	end

	gui.Parent = container

	local view: View = {
		prompt = prompt,
		style = style,
		gui = gui,
		card = card,
		cardScale = cardScale,
		hit = hit,
		title = title,
		action = action,
		face = face,
		faceGradient = faceGradient,
		lip = lip,
		paintRim = paintRim,
		setRarity = setRarity,
		rarity = rarityPlate,
		iconTile = iconTile,
		icon = newIcon(iconName, 62, iconTile),
		iconName = iconName,
		key = key,
		holdFill = holdFill,
		beacon = beacon,
		beaconScale = beaconScale,
		beaconIcon = newIcon(iconName, 36, beacon),
		sparks = sparks,
		open = 0,
		near = 0,
		pose = Anim.enter(style.enter, 0),
		holding = nil,
		punch = -10,
		age = 0,
	}

	local function pointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	hit.InputBegan:Connect(function(input)
		if pointer(input) and shown[prompt] and prompt.ClickablePrompt then
			key.press("pointer")
			prompt:InputHoldBegin()
		end
	end)
	hit.InputEnded:Connect(function(input)
		if pointer(input) then
			key.release("pointer")
			prompt:InputHoldEnd()
		end
	end)

	views[prompt] = view
	return view
end

local function drop(prompt: ProximityPrompt)
	local view = views[prompt]
	if view then
		view.gui:Destroy()
		views[prompt] = nil
	end
end

-- two prompts on one object (talk and quick sell) stack instead of covering each other
local function stackIndex(prompt: ProximityPrompt): number
	local index = 0
	for other in shown do
		if other ~= prompt and other.Parent == prompt.Parent and other.Name > prompt.Name then
			index += 1
		end
	end
	return index
end

local function step(view: View, dt: number, wantOpen: boolean, wantNear: boolean)
	local prompt, style = view.prompt, view.style
	view.age += dt
	local before = view.open
	view.open = math.clamp(view.open + if wantOpen then dt / OPEN_TIME else -dt / CLOSE_TIME, 0, 1)
	view.near = math.clamp(view.near + if wantNear then dt / 0.35 else -dt / 0.22, 0, 1)

	view.card.Visible = view.open > 0
	-- a rarity machine can be reskinned while its prompt is on screen
	local faceNow = looks(prompt, style)
	view.paintRim(rimOf(prompt, style, faceNow))
	if view.open > 0 then
		local faceName, iconName, actionText = looks(prompt, style)
		if iconName ~= view.iconName then
			if view.icon then
				view.icon:Destroy()
			end
			if view.beaconIcon then
				view.beaconIcon:Destroy()
			end
			view.icon, view.beaconIcon = newIcon(iconName, 62, view.iconTile), newIcon(iconName, 36, view.beacon)
			view.iconName = iconName
		end
		local faces = Theme.Faces[faceName]
		view.faceGradient.Color = ColorSequence.new(faces[2], faces[1])
		if view.lip:IsA("ImageLabel") then
			view.lip.ImageColor3 = faces[3]
		else
			view.lip.BackgroundColor3 = faces[3]
		end
		local rarity = prompt:GetAttribute("PromptRarity")
		if rarity then
			local spec = if Rarity.Info[rarity] then Tag.rarity(rarity) else { text = rarity }
			spec.color = rimOf(prompt, style, faceName)
			view.setRarity(spec)
		end
		view.rarity.Visible = rarity ~= nil
		view.title.Text = prompt.ObjectText
		view.action.Text = actionText
		local key = keyName(prompt, shown[prompt] or "Keyboard")
		local input = shown[prompt] or "Keyboard"
		view.key.set(
			key,
			if input == "Gamepad" then "pad" elseif input == "Touch" then "touch" else "key",
			rimOf(prompt, style, faceName)
		)

		local target
		if wantOpen then
			target = Anim.enter(style.enter, view.open)
			if view.open >= 1 then
				target = Anim.idle(style.idle, view.age)
			end
		else
			target = Anim.exit(style.enter, view.open)
		end
		local reducedMotion = UiAnim.reduced()
		if reducedMotion then
			target = { x = 0, y = 0, rot = 0, scale = view.open }
		end
		-- turning back half way through an animation glides instead of jumping
		local follow = if before <= 0 then 1 else math.min(1, dt * 22)
		local pose = view.pose
		for _, field in { "x", "y", "scale", "rot" } do
			pose[field] += (target[field] - pose[field]) * follow
		end

		local sincePunch = view.age - view.punch
		local punch = if sincePunch < 0.3 then math.sin(sincePunch / 0.3 * math.pi) else 0
		view.card.Position = UDim2.new(0.5, pose.x + 14, 0.5, pose.y - 100 * stackIndex(prompt))
		view.card.Rotation = pose.rot
		view.cardScale.Scale = pose.scale * (1 - 0.12 * punch) * (if view.holding then 0.95 else 1)
		view.iconTile.Rotation = -6 + math.sin(view.age * 3) * 5 + 360 * math.min(1, sincePunch / 0.3)

		-- a burst when it opens, and another when you use it
		local burst = math.min(if wantOpen then (view.open * OPEN_TIME) / 0.4 else 1, 1)
		if sincePunch < 0.4 then
			burst = sincePunch / 0.4
		end
		for _, spark in view.sparks do
			spark.part.Visible = burst < 1 and not UiAnim.reduced() and not calm()
			spark.part.Position = UDim2.new(0.5, spark.dx * (60 + 110 * burst), 0.5, spark.dy * (20 + 70 * burst))
			spark.part.Size = UDim2.fromOffset(12 * (1 - burst), 12 * (1 - burst))
			spark.part.Rotation = burst * 180
		end

		local held = if view.holding and prompt.HoldDuration > 0
			then math.clamp((os.clock() - view.holding) / prompt.HoldDuration, 0, 1)
			else 0
		view.holdFill.Size = UDim2.fromOffset(FACE_W * held, 4)
	end

	-- the beacon can sit lower than the card, clear of what the object shows off
	local raised = math.min(1, view.open * 2.5)
	local height = style.beaconLift + (style.lift - style.beaconLift) * raised
	view.gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)

	-- the beacon shrinks into the card as it opens
	local beacon = view.near * (1 - math.min(1, view.open * 2.5))
	view.beacon.Visible = beacon > 0
	view.beaconScale.Scale = Anim.enter("pop", beacon).scale * (1 + 0.06 * math.sin(view.age * 4))
	view.beacon.Position = UDim2.new(0.5, 0, 0.5, math.sin(view.age * 2.4) * 5 + 30 * (1 - beacon))
end

-- Lets another screen (a conversation, a cutscene) put every prompt away. Each caller uses its
-- own key, so closing one screen does not bring prompts back under another.
-- true while a prompt in reach answers to `key`
function Prompts.holds(key: Enum.KeyCode): boolean
	for prompt in offered do
		if prompt.KeyboardKeyCode == key then
			return true
		end
	end
	return false
end

function Prompts.setHidden(key: string, hide: boolean)
	hidden[key] = hide or nil
end

-- what a prompt belongs to: the model its point sits in, unless that is a whole room or the hall
local function thingOf(prompt: ProximityPrompt): Instance?
	local model = prompt:FindFirstAncestorOfClass("Model")
	if not model or model.Name == "Hall" or string.match(model.Name, "^Plot%d+$") then
		return nil
	end
	return model
end

-- the thing you can use right now wears an outline: dark to light in its rarity, or in its card's color
local function outline(quiet: boolean)
	local best: View?, nearest = nil, math.huge
	local eye = Workspace.CurrentCamera.CFrame.Position
	for prompt in shown do
		local view, at = views[prompt], positionOf(prompt)
		if view and at and not quiet and (at - eye).Magnitude < nearest then
			best, nearest = view, (at - eye).Magnitude
		end
	end
	local model = best and thingOf(best.prompt)
	if not best or not model then
		Highlighter.set("prompt", nil)
		return
	end
	local colors = Highlighter.rarity(model) or GlowLooks.of(rimOf(best.prompt, best.style, best.style.face))
	Highlighter.set("prompt", { model = model, colors = colors, priority = Highlighter.Priority.prompt, strength = 0.85 })
end

-- Beacons and cards draw over the world so they can always be read, which leaves it to this to keep a
-- beacon from showing through a wall or the goal trail's big arrow. A card is what the player is using, so it stays.
local WALL = 20 -- studs along its longest side; anything smaller is furniture
local LOOK = 0.3 -- seconds between looks
local walled: { [ProximityPrompt]: { at: number, hidden: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local function behindWall(prompt: ProximityPrompt, position: Vector3): boolean
	local seen = walled[prompt]
	if seen and os.clock() - seen.at < LOOK then
		return seen.hidden
	end
	local skip: { Instance } = { Players.LocalPlayer.Character :: any }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local eye, blocked = Workspace.CurrentCamera.CFrame.Position, false
	for _ = 1, 6 do
		params.FilterDescendantsInstances = skip
		local hit = Workspace:Raycast(eye, position - eye, params)
		if not hit then
			break
		end
		local size = hit.Instance.Size
		if math.max(size.X, size.Y, size.Z) >= WALL and hit.Instance.Transparency < 0.5 then
			blocked = true
			break
		end
		table.insert(skip, hit.Instance)
	end
	walled[prompt] = { at = os.clock(), hidden = blocked }
	return blocked
end

-- called every frame. `quiet` is true while a window or the claw game has the screen
function Prompts.update(dt: number, quiet: boolean)
	quiet = quiet or next(hidden) ~= nil
	ProximityPromptService.Enabled = not quiet
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")

	local nearby = {}
	if root and not quiet then
		for prompt in tracked do
			local position = positionOf(prompt)
			if position and prompt.Enabled and not shown[prompt] and ownership(prompt) == "mine" then
				local view = views[prompt]
				local notice = if view then view.style.notice else Styles.resolve(prompt).notice
				local distance = ((root :: BasePart).Position - position).Magnitude
				-- a little slack on the way out, so the beacon does not flicker at the edge
				if distance <= notice + (if view then 2 else 0) then
					table.insert(nearby, { prompt = prompt, distance = distance, at = position })
				end
			end
		end
		table.sort(nearby, function(a, b)
			return a.distance < b.distance
		end)
	end
	-- one beacon per object, however many prompts it has, and none on an object already open
	local taken, count = {}, 0
	for prompt in shown do
		if prompt.Parent then
			taken[prompt.Parent] = true
		end
	end
	local wantNear = {}
	for _, entry in nearby do
		local prompt = entry.prompt
		if count < MAX_BEACONS and prompt.Parent and not taken[prompt.Parent] and not GuideTrail.covers(entry.at) and not behindWall(prompt, entry.at) then
			taken[prompt.Parent] = true
			count += 1
			wantNear[prompt] = true
			if not views[prompt] then
				build(prompt)
			end
		end
	end

	for prompt, view in views do
		local wantOpen = shown[prompt] ~= nil and not quiet
		step(view, dt, wantOpen, wantNear[prompt] == true)
		if not wantOpen and not wantNear[prompt] and view.open <= 0 and view.near <= 0 then
			drop(prompt)
		end
	end
	outline(quiet)
end

function Prompts.init(triggered: (() -> ())?)
	onTrigger = triggered
	container = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- the settings screen's "calm" switch turns the confetti off
	local settings = script.Parent:FindFirstChild("Settings")
	if settings then
		local Settings = require(settings) :: any
		calm = function()
			return Settings.on("calm")
		end
	end

	local function add(prompt: Instance)
		if prompt:IsA("ProximityPrompt") then
			tracked[prompt] = true
		end
	end
	local function remove(prompt: any)
		tracked[prompt] = nil
		shown[prompt], offered[prompt] = nil, nil
		drop(prompt)
	end
	CollectionService:GetInstanceAddedSignal(Styles.Tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Styles.Tag):Connect(remove)
	for _, prompt in CollectionService:GetTagged(Styles.Tag) do
		add(prompt)
	end

	-- the cap goes down with the real key. Not the "processed" flag: the prompt itself may claim it.
	UserInputService.InputBegan:Connect(function(input)
		if UserInputService:GetFocusedTextBox() then
			return
		end
		for prompt in shown do
			local view = views[prompt]
			if view and (input.KeyCode == prompt.KeyboardKeyCode or input.KeyCode == prompt.GamepadKeyCode) then
				view.key.press("key")
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		-- every card, so one that left while the key was held is let go too
		for prompt, view in views do
			if input.KeyCode == prompt.KeyboardKeyCode or input.KeyCode == prompt.GamepadKeyCode then
				view.key.release("key")
			end
		end
	end)

	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		-- another player's room offers you nothing
		local whose = ownership(prompt)
		if whose == "theirs" then
			prompt.Enabled = false
		end
		if whose ~= "mine" then
			return
		end
		offered[prompt] = true
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			return
		end
		tracked[prompt] = true
		shown[prompt] = if inputType then inputType.Name else "Keyboard"
		if not views[prompt] then
			build(prompt)
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		shown[prompt], offered[prompt] = nil, nil
		local view = views[prompt]
		if view then
			view.holding = nil
			view.key.release("hold")
			view.key.release("pointer")
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
		local view = views[prompt]
		if view then
			view.holding = os.clock()
			view.key.press("hold")
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt)
		local view = views[prompt]
		if view then
			view.holding = nil
			view.key.release("hold")
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local view = views[prompt]
		if view then
			view.punch = view.age
			view.holding = nil
			view.key.tap()
			if onTrigger then
				onTrigger()
			end
		end
	end)
end

return Prompts
