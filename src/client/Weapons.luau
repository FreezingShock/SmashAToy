-- The weapon in the player's hand: equipping it, aiming, and swinging while the button is held.
-- What a hit does is decided by the server; how it looks is in Attack.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AttackPose = require(Shared:WaitForChild("AttackPose"))
local Config = require(Shared:WaitForChild("Config"))
local Tools = require(Shared:WaitForChild("Tools"))

local Attack = require(script.Parent.Attack)
local AutoAim = require(script.Parent.AutoAim)
local ClawGame = require(script.Parent.ClawGame)
local ClawUpgrade = require(script.Parent.ClawUpgrade)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Meter = require(script.Parent.Meter)
local React = require(script.Parent.React)

local player = Players.LocalPlayer

local Weapons = {}

local send: (string, any?) -> () = function() end
local selected = "hammer" -- the tool to hold again after respawning or playing
local readyAt: { [string]: number } = {} -- tool cooldowns, for the display

function Weapons.equipSelected()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChildOfClass("Backpack")
	local info = Tools.get(selected)
	local tool = info and backpack and backpack:FindFirstChild(info.name)
	if humanoid and tool then
		humanoid:EquipTool(tool :: Tool)
	end
end

-- puts a weapon the player owns in their hand: from the tool slots, the number keys and the shop
function Weapons.use(id: string)
	selected = id
	if not ClawGame.playing() and not ClawUpgrade.watching() then
		Weapons.equipSelected()
	end
end

function Weapons.selected(): string
	return selected
end

function Weapons.setCooldown(id: string, seconds: number)
	readyAt[id] = if seconds > 0 then os.clock() + seconds else nil
	Hud.setCooldown(id, seconds)
end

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
function Weapons.shoveOf(info: any, position: Vector3): Vector3?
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
				Weapons.equipSelected()
			end
		end)
	end
	backpack.ChildAdded:Connect(added)
	for _, tool in backpack:GetChildren() do
		added(tool)
	end
end

function Weapons.init(sender: (string, any?) -> ())
	send = sender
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
end

return Weapons
