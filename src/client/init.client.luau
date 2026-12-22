-- Client: tools, guidance beam and feedback; the claw machine is in ClawGame. It decides nothing.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AttackPose = require(Shared:WaitForChild("AttackPose"))
local Config = require(Shared:WaitForChild("Config"))
local Sounds = require(Shared:WaitForChild("Sounds"))
local Tools = require(Shared:WaitForChild("Tools"))

local Actors = require(script.Actors)
local Attack = require(script.Attack)
local AutoAim = require(script.AutoAim)
local Auras = require(script.Auras)
local BeltQueue = require(script.BeltQueue)
local Book = require(script.Book)
local ClawGame = require(script.ClawGame)
local ClawIdle = require(script.ClawIdle)
local ClawUpgrade = require(script.ClawUpgrade)
local Fx = require(script.Fx)
local Hud = require(script.Hud)
local Map = require(script.Map)
local Meter = require(script.Meter)
local NameTags = require(script.NameTags)
local Pace = require(script.Pace)
local React = require(script.React)
local Panorama = require(script.Panorama)
local Preload = require(script.Preload)
local Prompts = require(script.Prompts)
local Settings = require(script.Settings)
local SoundLab = require(script.SoundLab)
local Sprint = require(script.Sprint)
local Talk = require(script.Talk)
local Teleport = require(script.Teleport)
local TestLabel = require(script.TestLabel)
local Theme = require(script.Theme)
local Ui = require(script.Ui)
local Voxels = require(script.Voxels)
local WorkerView = require(script.WorkerView)

local player = Players.LocalPlayer
local toClient = ReplicatedStorage:WaitForChild("ToClient") :: RemoteEvent
local toServer = ReplicatedStorage:WaitForChild("ToServer") :: RemoteEvent

local function send(kind: string, payload: any?)
	if kind == "goRoom" then
		Teleport.nudge()
	end
	toServer:FireServer(kind, payload)
end

local selected = "hammer" -- the tool to hold again after respawning or playing
local readyAt: { [string]: number } = {} -- tool cooldowns, for the display

local function equipSelected()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChildOfClass("Backpack")
	local info = Tools.get(selected)
	local tool = info and backpack and backpack:FindFirstChild(info.name)
	if humanoid and tool then
		humanoid:EquipTool(tool :: Tool)
	end
end

-- from the tool slots, the number keys and the shop
local function useTool(id: string)
	selected = id
	if not ClawGame.playing() and not ClawUpgrade.watching() then
		equipSelected()
	end
end

-- our tool slots replace Roblox's backpack bar, and its player list would cover the coin counter
for _, part in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.PlayerList } do
	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled(part, false)
	end)
end

Settings.init(function(id, value)
	send("setting", { id = id, value = value })
end)
Settings.changed(function(id)
	if id == "shadows" then
		Lighting.GlobalShadows = Settings.on("shadows")
	end
end)
Fx.init()
TestLabel.start()

-- the player stands still while the title screen's camera is away
local function onTitle(showing: boolean)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and not ClawGame.playing() then
		if showing then
			humanoid.WalkSpeed, humanoid.JumpPower, humanoid.JumpHeight = 0, 0, 0
		else
			local starter = game:GetService("StarterPlayer")
			humanoid.WalkSpeed = starter.CharacterWalkSpeed
			humanoid.JumpPower = starter.CharacterJumpPower
			humanoid.JumpHeight = starter.CharacterJumpHeight
		end
	end
	local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not showing and body then
		Map.face((body :: BasePart).CFrame)
	end
end
Hud.onTitle = onTitle
Ui.onPress = function()
	if not SoundLab.showing() then -- its buttons play the sound being picked
		Fx.play("button")
	end
end
Preload.start(Theme.Fonts)
Hud.init(send, useTool)
Map.init()
SoundLab.init(send)
BeltQueue.init()
Book.warm(game:GetService("UserInputService").TouchEnabled)
Actors.init()
Talk.init(send, function(busy: boolean)
	Hud.setTalking(busy)
end)
Prompts.init(function()
	Fx.play("prompt")
end)
WorkerView.init()
Attack.init()
Voxels.init()
AutoAim.init()
Sprint.init()

-- claw machine --------------------------------------------------------------

local function freeze(frozen: boolean)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if frozen then
		humanoid:UnequipTools()
		humanoid.WalkSpeed, humanoid.JumpPower, humanoid.JumpHeight = 0, 0, 0
	else
		local starter = game:GetService("StarterPlayer")
		humanoid.WalkSpeed = starter.CharacterWalkSpeed
		humanoid.JumpPower = starter.CharacterJumpPower
		humanoid.JumpHeight = starter.CharacterJumpHeight
		equipSelected()
	end
end

ClawGame.init(send, freeze)
ClawUpgrade.init(freeze)

-- tools ---------------------------------------------------------------------

local swinging: Instance? = nil -- the tool whose button is held down
local busyUntil = 0

-- every attack aims itself: the best spot for this weapon (AutoAim), or until that is worked out
-- the side of the toy facing the player
local function targetOf(info: any): Vector3?
	local toy = React.toy()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local floor = toy and toy:GetAttribute("Floor")
	if not toy or not root or not floor or (root.Position - floor.Position).Magnitude > info.reach then
		return nil
	end
	local spot = AutoAim.spot(toy)
	if spot then
		return spot
	end
	local middle, size = (toy :: Model):GetBoundingBox()
	local at = middle:PointToObjectSpace(root.Position)
	local half = size / 2
	return middle * Vector3.new(
		math.clamp(at.X, -half.X, half.X), math.clamp(at.Y, -half.Y, half.Y), math.clamp(at.Z, -half.Z, half.Z)
	)
end

-- how far a blow knocks the toy: away from whoever swung, and down
local function shoveOf(info: any, position: Vector3): Vector3?
	local jolt = AttackPose.get(info.id).jolt
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not jolt or not root then
		return nil
	end
	local away = (position - root.Position) * Vector3.new(1, 0, 1)
	return (if away.Magnitude > 0.1 then away.Unit * jolt[1] else Vector3.zero) - Vector3.yAxis * jolt[2]
end

local function hookTool(tool: Instance)
	local info = Tools.get(tool:GetAttribute("SmashTool"))
	if not tool:IsA("Tool") or not info or tool:GetAttribute("Hooked") then
		return
	end
	tool:SetAttribute("Hooked", true)
	local mouse = player:GetMouse()
	local function swing()
		local now = os.clock()
		if Hud.isPanelOpen() or ClawGame.playing() or ClawUpgrade.watching() or now < busyUntil or now < (readyAt[info.id] or 0) then
			return
		end
		if React.rising(React.toy()) then
			return -- the server takes no hit until the toy is up
		end
		local pace = if Meter.frenzied() then Config.Frenzy.Interval else 1
		busyUntil = now + info.interval * pace
		local target = targetOf(info)
		Attack.play(player.Character, info, target, 1 / pace)
		if info.kind == "swing" and info.interval > 0.25 or info.id == "nunchucks" then
			Fx.play("swing", 0.92 + math.random() * 0.16)
		end
		send("swing", { tool = info.id, aim = target or mouse.Hit.Position })
	end
	tool.Activated:Connect(function()
		swinging = tool
		-- holding the button keeps swinging
		while swinging == tool and tool.Parent == player.Character do
			swing()
			task.wait(0.05)
		end
	end)
	tool.Deactivated:Connect(function()
		swinging = nil
	end)
	tool.Equipped:Connect(function()
		selected = info.id
		Hud.setTool(info)
	end)
	tool.Unequipped:Connect(function()
		swinging = nil
		Hud.setTool(nil)
	end)
end

local function watchBackpack(backpack: Instance)
	local function added(tool: Instance)
		if not tool:IsA("Tool") or tool:GetAttribute("Hooked") then
			return -- only auto-equip a new tool, so putting it away stays put away
		end
		hookTool(tool)
		task.defer(function()
			if not ClawGame.playing() and tool.Parent == backpack and tool:GetAttribute("SmashTool") == selected then
				equipSelected()
			end
		end)
	end
	backpack.ChildAdded:Connect(added)
	for _, tool in backpack:GetChildren() do
		added(tool)
	end
end

-- every respawn brings a new Backpack
player.ChildAdded:Connect(function(child)
	if child:IsA("Backpack") then
		watchBackpack(child)
	end
end)
local existing = player:FindFirstChildOfClass("Backpack")
if existing then
	watchBackpack(existing)
end
player.CharacterAdded:Connect(Talk.leave)
player.CharacterAdded:Connect(ClawGame.leave)
player.CharacterAdded:Connect(ClawUpgrade.leave)
player.CharacterAdded:Connect(function(character)
	character:WaitForChild("Humanoid", 10)
	if Panorama.active() then
		onTitle(true)
	end
end)

-- guidance beam to the next thing to do -----------------------------------

local goal = Instance.new("Attachment")
goal.Parent = Workspace.Terrain
local beam = Instance.new("Beam")
beam.Color = ColorSequence.new(Ui.Colors.gold)
beam.Width0, beam.Width1 = 0.5, 0.5
beam.FaceCamera = true
beam.Transparency = NumberSequence.new(0.35)
beam.Segments = 1
beam.Attachment1 = goal
beam.Enabled = false
beam.Parent = Workspace.Terrain
local target: Vector3? = nil

-- the guide card's SHOW ME: the trail swells and the camera turns that way
local SHOW_SECONDS, TURN_SECONDS = 2.5, 0.5
local shownAt = -math.huge
local turnTo: Vector3? = nil
Hud.onShow = function(spot: Vector3?)
	shownAt, turnTo = os.clock(), spot
end

local function stepShow()
	local age = os.clock() - shownAt
	local swell = if age < SHOW_SECONDS then 1.5 + math.sin(age * 10) else 0.5
	beam.Width0, beam.Width1 = swell, swell
	local camera = Workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if turnTo and root and age < TURN_SECONDS and camera.CameraType == Enum.CameraType.Custom then
		-- turn about the player, keeping the camera's distance and height
		local look = camera.CFrame.LookVector
		local to = turnTo - (root :: BasePart).Position
		local flat = Vector3.new(to.X, 0, to.Z)
		if flat.Magnitude > 1 then
			local heading = flat.Unit * math.sqrt(1 - look.Y * look.Y)
			local wanted = look:Lerp(Vector3.new(heading.X, look.Y, heading.Z), 0.2).Unit
			local focus = camera.Focus.Position
			camera.CFrame = CFrame.lookAt(focus - wanted * (camera.CFrame.Position - focus).Magnitude, focus)
		end
	end
end

-- messages ------------------------------------------------------------------

local handlers: { [string]: (any) -> () } = {
	state = function(data)
		Settings.load(data.settings)
		SoundLab.load(data.settings)
		target = Hud.setState(data)
		Voxels.setState(data)
		if target then
			goal.WorldPosition = target
		end
	end,
	openMachine = function()
		Hud.open("machine")
	end,
	openClawPath = function()
		Hud.open("clawpath")
	end,
	openUpgrades = function()
		Hud.open("upgrades", { tab = "gear" })
	end,
	face = Map.face,
	warp = Teleport.leave,
	warped = Teleport.arrive,
	openBook = function()
		Hud.open("book")
	end,
	talk = Talk.show,
	talkEnd = Talk.finish,
	openBags = function()
		Hud.open("bags")
	end,
	openTools = function(data)
		Hud.open("upgrades", { tab = "tools", item = data and data.item })
	end,
	pit = ClawGame.setPit,
	aim = ClawGame.start,
	drift = ClawGame.onDrift,
	grab = ClawGame.onGrab,
	empty = ClawGame.onEmpty,
	result = ClawGame.onResult,
	cancel = ClawGame.leave,
	clawUpgrade = ClawUpgrade.start,
	toast = function(data)
		Hud.toast(data.text, data.tone, data.info)
	end,
	cooldown = function(data)
		readyAt[data.tool] = os.clock() + data.seconds
		Hud.setCooldown(data.tool, data.seconds)
	end,
	-- somebody else's swing; your own starts the moment you press
	attack = function(data)
		Attack.play(data.who and data.who.Character, Tools.get(data.tool), data.to, data.speed)
	end,
	launch = function(data)
		local info = Tools.get(data.tool)
		local character = (data.who or player).Character
		Attack.launch(character, info, data.to, data.delay)
	end,
	hit = function(data)
		local info = Tools.get(data.tool) :: any
		Fx.burst(data.position, data.color, data.count)
		if not data.who then
			AutoAim.hit(data.count)
		end
		Attack.hit((data.who or player).Character, info, data.position)
		if data.who then
			return -- no shaking for somebody else's hits
		end
		Fx.shake(info.shake)
		React.hit(info.shake, shoveOf(info, data.position))
		Fx.play(if Sounds.get("hit_" .. info.id) then "hit_" .. info.id else "hit_toy", 0.92 + math.random() * 0.16)
	end,
	frenzy = function(data)
		Meter.set(data)
		if data.seconds > 0 then
			for _, tool in Tools.List do
				readyAt[tool.id] = nil
				Hud.setCooldown(tool.id, 0)
			end
			Hud.banner({ kind = "frenzy", sub = "Smash faster!" })
		end
	end,
	loose = Voxels.loose,
	taken = Voxels.taken,
	toss = Voxels.toss,
	shift = Voxels.shift,
	clear = Voxels.clear,
	core = function(data)
		Fx.burst(data.position, data.color, 30)
		Fx.shake(1.2)
		Fx.play("core")
		Hud.banner({ kind = "smashed", toy = data.toy, trait = data.trait, rarity = data.rarity, sub = `{data.name}: grab the Core` })
	end,
	sold = function(data)
		Hud.banner({ kind = "sold", amount = data.coins, sub = "coins for your parts" })
		Hud.sale(data.coins, data.total)
	end,
	purchased = function(data)
		Hud.toast(`{data.name} is yours!`, "good", { kind = "bought", item = data.id })
	end,
	bought = function(data)
		Fx.play("bought", 1 + 0.06 * (data.tier or 0))
		if data.key == "tool" then
			task.defer(useTool, data.tool)
		elseif data.key == "weapon" and data.tier > data.from and selected == data.id then
			task.defer(useTool, data.id) -- the server built it again in its new look
		end
	end,
}

toClient.OnClientEvent:Connect(function(kind, payload)
	local handler = handlers[kind]
	if handler then
		handler(payload)
	end
end)

RunService.RenderStepped:Connect(function(dt)
	ClawGame.update(dt)
	Sprint.update(dt)
	Pace.update(dt)
	ClawIdle.update()
	ClawUpgrade.update()
	Hud.update()
	React.update()
	Meter.update()
	Map.update()
	BeltQueue.update()
	WorkerView.update()
	NameTags.update()
	Auras.update()
	Prompts.update(dt, ClawGame.playing() or Hud.isPanelOpen() or Panorama.active())
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local show = Settings.on("guide") and not Talk.isOpen() and not ClawGame.playing() and not ClawUpgrade.watching() and not Panorama.active() and target ~= nil and root ~= nil and (root.Position - target).Magnitude > 9
	beam.Enabled = show
	stepShow()
	Teleport.update(dt) -- after everything that moves the camera
	if show then
		local attachment = root:FindFirstChild("RootAttachment")
		beam.Attachment0 = attachment
	end
end)

send("ready")
