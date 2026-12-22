-- Client: input, camera, claw animation, guidance beam and feedback. It decides nothing.
local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tools = require(Shared:WaitForChild("Tools"))
local Traits = require(Shared:WaitForChild("Traits"))

local Auras = require(script.Auras)
local Fx = require(script.Fx)
local Hud = require(script.Hud)
local Map = require(script.Map)
local Panorama = require(script.Panorama)
local Settings = require(script.Settings)
local Ui = require(script.Ui)
local WorkerView = require(script.WorkerView)

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera
local toClient = ReplicatedStorage:WaitForChild("ToClient") :: RemoteEvent
local toServer = ReplicatedStorage:WaitForChild("ToServer") :: RemoteEvent

local function send(kind: string, payload: any?)
	toServer:FireServer(kind, payload)
end

local machine: any = nil -- while playing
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
	if not machine then
		equipSelected()
	end
end

-- our tool slots replace Roblox's backpack bar
pcall(function()
	game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)

Settings.init(function(id, value)
	send("setting", { id = id, value = value })
end)
Settings.changed(function(id)
	if id == "shadows" then
		Lighting.GlobalShadows = Settings.on("shadows")
	end
end)
Fx.init()

-- the player stands still while the title screen's camera is away
local function onTitle(showing: boolean)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and not machine then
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
Hud.init(send, useTool)
Map.init()
WorkerView.init()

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

local function leaveMachine()
	if not machine then
		return
	end
	local current = machine
	machine = nil
	ContextActionService:UnbindAction("Qte")
	Hud.hideQte()
	camera.CameraType = Enum.CameraType.Custom
	freeze(false)
	for part, offset in current.parts do
		part.CFrame = current.origin * offset
	end
end

-- claw position relative to the machine: x, and how far it has been lowered
local function placeClaw(x: number, lower: number)
	if not machine then
		return
	end
	machine.x, machine.lower = x, lower
	for part, offset in machine.parts do
		local name = part.Name
		if name == "Cable" then
			part.Size = Vector3.new(0.2, 1 + lower, 0.2)
			part.CFrame = machine.origin * CFrame.new(x, offset.Y - lower / 2, offset.Z)
		elseif name == "Trolley" then
			part.CFrame = machine.origin * CFrame.new(x + offset.X, 0, 0) * offset
		else
			part.CFrame = machine.origin * CFrame.new(x, -lower, 0) * offset
		end
	end
	local prize = machine.prize
	if prize and machine.holding then
		prize.model:PivotTo(prize.pivot + machine.origin:VectorToWorldSpace(Vector3.new(x - prize.slot, math.max(0, 5 - lower), 0)))
	end
end

local function moveClaw(x: number, lower: number, seconds: number)
	local current = machine
	if not current then
		return
	end
	current.token += 1
	local token = current.token
	local fromX, fromLower, started = current.x, current.lower, os.clock()
	task.spawn(function()
		while machine == current and current.token == token do
			local alpha = math.min(1, (os.clock() - started) / seconds)
			local eased = TweenService:GetValue(alpha, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			placeClaw(fromX + (x - fromX) * eased, fromLower + (lower - fromLower) * eased)
			if alpha >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
	end)
end

local function bindPress()
	ContextActionService:BindActionAtPriority("Qte", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			Hud.press()
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
end

local function startAim(data: any)
	Hud.closePanel()
	local origin: CFrame = data.origin
	local claw: Model = data.claw
	if not claw then
		return
	end
	local parts = {}
	claw:WaitForChild("Hub", 5)
	for _, part in claw:GetChildren() do
		if part:IsA("BasePart") then
			parts[part] = origin:ToObjectSpace(part.CFrame)
		end
	end
	machine = { origin = origin, parts = parts, start = data.start, x = 0, lower = 0, token = 0, aiming = true, claw = claw }
	freeze(true)
	camera.CameraType = Enum.CameraType.Scriptable
	local eye = origin * Vector3.new(0, 12, 21)
	TweenService:Create(camera, TweenInfo.new(0.5), { CFrame = CFrame.lookAt(eye, origin * Vector3.new(0, 7, 0)) }):Play()
	bindPress()
	Hud.showAim(data.duration, function()
		local now = Workspace:GetServerTimeNow()
		if machine then
			machine.aiming = false
		end
		send("drop", now)
	end)
end

local function onDropped(data: any)
	if not machine then
		return
	end
	machine.aiming = false
	machine.slot, machine.beats = data.slot, data.beats
	local plot = machine.claw.Parent.Parent
	local prizes = plot and plot:FindFirstChild("Prizes")
	local model = prizes and prizes:FindFirstChild("Slot" .. data.index)
	if model then
		machine.prize = { model = model, pivot = model:GetPivot(), slot = data.slot }
	end
	Hud.hideQte()
	placeClaw(data.x, 0)
	moveClaw(data.slot, 5, Config.Qte.Intro * 0.9)
	Hud.banner(data.name, Ui.Colors.text, Config.Qte.Intro)
end

local function onBeat(data: any)
	if not machine then
		return
	end
	Hud.showBeat(data, function()
		send("press", { index = data.index, time = Workspace:GetServerTimeNow() })
	end)
end

local function onJudge(data: any)
	Hud.judge(data.result)
	Fx.play(if data.result == "Miss" then "smash" else "ping", if data.result == "Perfect" then 1.4 else 1)
	if not machine then
		return
	end
	-- each beat shows the claw closing, then carrying the prize toward the chute
	if data.index == 1 then
		moveClaw(machine.slot, 5, 0.2)
	else
		machine.holding = true
		local progress = (data.index - 1) / math.max(1, machine.beats - 1)
		moveClaw(machine.slot + (-3.5 - machine.slot) * progress, 2.5 - 2 * progress, 0.6)
	end
end

local GRADE_COLORS = { Mint = Ui.Colors.gold, Clean = Ui.Colors.blue, Win = Ui.Colors.green, Slip = Ui.Colors.red }

local function onResult(data: any)
	if data.won then
		local special = Traits.color(data.trait, data.size)
		local color = if special then Color3.fromRGB(special[1], special[2], special[3]) else GRADE_COLORS[data.grade]
		Hud.banner(`{string.upper(data.grade)}!  You won {data.name}  (x{math.round(data.mult * 100) / 100})`, color, 2.4)
		Fx.play("ping", if special then 1.6 else 1.2)
	else
		Hud.banner(`It slipped! Scrap bag worth {Ui.number(data.scrap)} coins`, Ui.Colors.red, 2.4)
		if machine and machine.prize then
			machine.holding = false
			machine.prize.model:PivotTo(machine.prize.pivot)
		end
	end
	local current = machine
	task.delay(1.6, function()
		if machine == current then
			leaveMachine()
		end
	end)
end

-- tools ---------------------------------------------------------------------

local swinging: Instance? = nil -- the tool whose button is held down
local busyUntil = 0

local function hookTool(tool: Instance)
	local info = Tools.get(tool:GetAttribute("SmashTool"))
	if not tool:IsA("Tool") or not info or tool:GetAttribute("Hooked") then
		return
	end
	tool:SetAttribute("Hooked", true)
	local mouse = player:GetMouse()
	local function swing()
		local now = os.clock()
		if Hud.isPanelOpen() or machine or now < busyUntil or now < (readyAt[info.id] or 0) then
			return
		end
		busyUntil = now + info.interval
		-- the default Animate script plays the swing when it sees this value
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = "Slash"
		anim.Parent = tool
		send("swing", { tool = info.id, aim = mouse.Hit.Position })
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
			if not machine and tool.Parent == backpack and tool:GetAttribute("SmashTool") == selected then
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
player.CharacterAdded:Connect(leaveMachine)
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

-- other players' machines and counters should not offer prompts
ProximityPromptService.PromptShown:Connect(function(prompt)
	local node: Instance? = prompt
	while node and node:GetAttribute("Owner") == nil do
		node = node.Parent
	end
	if node and node:GetAttribute("Owner") ~= player.UserId then
		prompt.Enabled = false
	end
end)

-- messages ------------------------------------------------------------------

local handlers: { [string]: (any) -> () } = {
	state = function(data)
		Settings.load(data.settings)
		target = Hud.setState(data)
		if target then
			goal.WorldPosition = target
		end
	end,
	openMachine = function()
		Hud.open("machine")
	end,
	openShop = function()
		Hud.open("shop")
	end,
	face = Map.face,
	openBags = function()
		Hud.open("bags")
	end,
	openTools = function()
		Hud.open("tools")
	end,
	aim = startAim,
	dropped = onDropped,
	beat = onBeat,
	judge = onJudge,
	result = onResult,
	cancel = leaveMachine,
	toast = function(data)
		Hud.toast(data.text, data.tone)
	end,
	cooldown = function(data)
		readyAt[data.tool] = os.clock() + data.seconds
		Hud.setCooldown(data.tool, data.seconds)
	end,
	launch = function(data)
		Fx.launch(Tools.get(data.tool), data.from, data.to, data.delay)
	end,
	hit = function(data)
		local info = Tools.get(data.tool) :: any
		Fx.burst(data.position, data.color, data.count)
		Fx.explode(info, data.position)
		Fx.shake(info.shake)
		Fx.play("smash", 0.55 + math.random() * 0.2)
	end,
	pickup = function()
		Fx.play("pickup", 1.6 + math.random() * 0.4)
	end,
	core = function(data)
		Fx.burst(data.position, data.color, 30)
		Fx.shake(1.2)
		Fx.play("ping", 0.7)
		Hud.banner("CORE!", data.color, 1.4)
	end,
	sold = function(data)
		Hud.banner(`+{Ui.number(data.coins)} coins`, Ui.Colors.gold, 1.4)
		Fx.play("ping", 1.6)
	end,
	bought = function(data)
		Fx.play("ping", 1.1)
		if data.key == "tool" then
			task.defer(useTool, data.tool)
		end
	end,
}

toClient.OnClientEvent:Connect(function(kind, payload)
	local handler = handlers[kind]
	if handler then
		handler(payload)
	end
end)

RunService.RenderStepped:Connect(function()
	if machine and machine.aiming then
		placeClaw(Rules.clawX(Workspace:GetServerTimeNow() - machine.start, Config.Qte.ClawRange, Config.Qte.ClawPeriod), 0)
	end
	Hud.update()
	Map.update()
	WorkerView.update()
	Auras.update()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local show = Settings.on("guide") and not machine and not Panorama.active() and target ~= nil and root ~= nil and (root.Position - target).Magnitude > 9
	beam.Enabled = show
	if show then
		local attachment = root:FindFirstChild("RootAttachment")
		beam.Attachment0 = attachment
	end
end)

send("ready")
