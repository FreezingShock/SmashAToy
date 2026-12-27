-- The weapon in the player's hand: equipping it, aiming, and swinging while the button is held.
-- What a hit does is decided by the server; how it looks is in Attack.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AttackPose = require(Shared:WaitForChild("AttackPose"))
local Config = require(Shared:WaitForChild("Config"))
local Tools = require(Shared:WaitForChild("Tools"))

local Attack = require(script.Parent.Attack)
local AutoAim = require(script.Parent.AutoAim)
local ClawGame = require(script.Parent.ClawGame)
local ClawUpgrade = require(script.Parent.ClawUpgrade)
local CollectionArrows = require(script.Parent.CollectionArrows)
local CombatCam = require(script.Parent.CombatCam)
local Coop = require(script.Parent.Coop)
local Combos = require(script.Parent.Combos)
local Delivery = require(script.Parent.Delivery)
local Facing = require(script.Parent.Facing)
local FreeAim = require(script.Parent.FreeAim)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Meter = require(script.Parent.Meter)
local PadEdge = require(script.Parent.PadEdge)
local React = require(script.Parent.React)

local player = Players.LocalPlayer

local Weapons = {}

local send: (string, any?) -> () = function() end
local selected = "hammer" -- the tool to hold again after respawning or playing
local readyAt: { [string]: number } = {} -- tool cooldowns, for the display
local resting: { [string]: boolean } = {} -- too weak for the hotbar (shared/Loadout), from the server
local chosen: { [string]: boolean } = {}
local strongest: string? = nil
local waiting = false -- a weak weapon is in hand, and will be swapped between hits
local swinging: Instance? = nil -- the tool whose button is held down
local busyUntil = 0

function Weapons.equipSelected()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local bare = Tools.get(selected)
	if humanoid and bare and bare.bare then
		humanoid:UnequipTools() -- the fists are what is left
		Hud.setTool(bare)
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	local info = Tools.get(selected)
	local tool = info and backpack and backpack:FindFirstChild(info.name)
	if backpack and not tool and not (player.Character and player.Character:FindFirstChildOfClass("Tool")) then
		tool = backpack:FindFirstChildOfClass("Tool") -- the one picked last is in a worker's hands
	end
	if humanoid and tool then
		humanoid:EquipTool(tool :: Tool)
	end
end

-- puts a weapon the player owns in their hand: from the tool slots, the number keys and the shop
function Weapons.use(id: string)
	if id ~= selected then
		Fx.play("weapon_out", 0.95 + math.random() * 0.1)
	end
	if resting[id] then
		chosen[id] = true -- taken back out by hand: do not swap it away again
	end
	selected = id
	if not ClawGame.playing() and not ClawUpgrade.watching() then
		Weapons.equipSelected()
	end
end

-- What the server says is too weak now, and what to hold instead. A weak weapon in hand is swapped
-- once the button is up and its blow is done, never in the middle of one.
function Weapons.rest(rested: { [string]: boolean }?, instead: string?)
	resting, strongest = rested or {}, instead
	local function weak(): boolean
		return resting[selected] == true and not chosen[selected] and strongest ~= nil and strongest ~= selected
	end
	if waiting or not weak() then
		return
	end
	waiting = true
	task.spawn(function()
		while weak() do
			if not swinging and os.clock() > busyUntil + 0.3 and not ClawGame.playing() and not ClawUpgrade.watching() then
				Weapons.use(strongest :: string)
			else
				task.wait(0.2)
			end
		end
		waiting = false
	end)
end

function Weapons.selected(): string
	return selected
end

function Weapons.setCooldown(id: string, seconds: number)
	readyAt[id] = if seconds > 0 then os.clock() + seconds else nil
	Hud.setCooldown(id, seconds)
end

local freeAt = 0 -- the same, for uses with no toy to hit

-- every attack aims itself: the best spot for this weapon (AutoAim), or until that is worked out
-- the side of the toy facing the player. For a combo, also where round the toy to hit it from. Pointing right at the toy works from further away.
local function targetOf(info: any): (Vector3?, Vector3?)
	local toy = React.toy()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local floor = toy and toy:GetAttribute("Floor")
	if not toy or not root or not floor then
		return nil
	end
	local far = (root.Position - floor.Position).Magnitude
	if far > Tools.reach(info) then
		local on = if far <= Tools.reach(info, true) then FreeAim.pointed(true) else nil
		if not on or not on:IsDescendantOf(toy) then
			return nil
		end
	end
	local spot, from = AutoAim.spot(toy)
	if spot then
		return spot, from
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
	local from = Attack.from(player.Character) -- a combo comes from any side
	if not jolt or not from then
		return nil
	end
	local away = (position - from) * Vector3.new(1, 0, 1)
	return (if away.Magnitude > 0.1 then away.Unit * jolt[1] else Vector3.zero) - Vector3.yAxis * jolt[2]
end

-- A drill or a saw is one motor while the button is held, and not a row of bites. It runs on a little past
-- each bite, so the next one keeps it going, and winds down when none comes.
local MOTORS = { drill = true, saw = true }
local motor: Fx.Held? = nil
local motorOf, motorUntil = "", 0

local function runMotor(info: any, pace: number, biting: boolean)
	motorUntil = os.clock() + info.interval * pace + 0.12
	if motor and motorOf ~= info.id then
		motor.stop()
		motor = nil
	end
	if not motor then
		motor, motorOf = Fx.hold(info.id), info.id
		local mine = motor
		if not mine then
			return -- not uploaded yet: every bite plays by itself
		end
		task.spawn(function()
			while motor == mine and os.clock() < motorUntil do
				task.wait()
			end
			if motor == mine then
				mine.stop()
				motor = nil
			end
		end)
	end
	-- faster in a frenzy; free of the toy it spins up and is quieter
	(motor :: Fx.Held).set((if biting then 1 else 1.08) / (0.6 + 0.4 * pace), if biting then 1 else 0.6)
end

local function swing(info: any)
	local now = os.clock()
	if Hud.isPanelOpen() or ClawGame.playing() or ClawUpgrade.watching() then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local target, from = targetOf(info)
	if CombatCam.trace and not target then
		CombatCam.trace("no target", { toy = React.toy() ~= nil, root = root.Position })
	end
	local far = AttackPose.get(info.id).far
	if target and not far then
		PadEdge.keep(React.toy() :: Instance, info.interval + 0.3) -- off the pad, also as a toy comes up
	end
	if target and not far and React.rising(React.toy()) then
		target, from = nil, nil -- swing at the air until the toy is up
	end
	if target and far then
		Facing.look(target, Config.Attack.Face) -- also while it recharges with the button held
	end
	if now < busyUntil or now < (readyAt[info.id] or 0) then
		return
	end
	if target and React.rising(React.toy()) then
		return -- the server takes no hit until the toy is up
	end
	local free = target == nil
	if free and now < freeAt then
		return
	end
	local pace = if Meter.frenzied() then Config.Frenzy.Interval else 1
	if free then
		-- no toy near: it still fires, at whatever was clicked
		pace = 1
		freeAt = now + Tools.freeGap(info)
	end
	busyUntil = now + info.interval * pace
	local aim = target or FreeAim.target(info, root)
	if far then
		Facing.look(aim, AttackPose.get(info.id).hit * pace + Config.Attack.Face)
	end
	-- a swung weapon does not dart at thin air
	local strike = Combos.take(info)
	Attack.play(player.Character, info, if free and not far then nil else aim, 1 / pace, from, strike)
	if target then
		CombatCam.strike(info, target, from, strike, pace)
	end
	if info.kind == "swing" and info.interval > 0.25 or info.id == "nunchucks" then
		Fx.play(if info.id == "nunchucks" then "swing_light" else "swing", 0.92 + math.random() * 0.16)
	elseif info.id == "fists" then
		Fx.play("punch_air", 0.92 + math.random() * 0.16)
	elseif MOTORS[info.id] then
		runMotor(info, pace, target ~= nil)
	end
	send("swing", { tool = info.id, aim = aim, free = free, from = from, strike = strike, host = Coop.owner() })
end

-- For the film kit (Film.luau): the attack button held down, or let go, with whatever is in hand.
local filming = 0
function Weapons.hold(on: boolean)
	filming += 1
	local mine = filming
	if not on then
		return
	end
	task.spawn(function()
		while filming == mine do
			local info = Tools.get(selected)
			if info then
				swing(info)
			end
			task.wait(math.clamp(busyUntil - os.clock(), 0, 0.05))
		end
	end)
end

local function hookTool(tool: Instance)
	local info = Tools.get(tool:GetAttribute("SmashTool"))
	if not tool:IsA("Tool") or not info or tool:GetAttribute("Hooked") then
		return
	end
	tool:SetAttribute("Hooked", true)
	tool.Activated:Connect(function()
		if Delivery.spent() then
			return -- the tap that ended a claw game would hit the toy just won
		end
		if CollectionArrows.taken() then
			return -- that click turned the collection's page
		end
		swinging = tool
		-- holding the button keeps swinging
		while swinging == tool and tool.Parent == player.Character do
			swing(info)
			-- wake as soon as the weapon is ready: a flat 0.05 lands late on frame steps and can slow a fast one
			task.wait(math.clamp(busyUntil - os.clock(), 0, 0.05))
		end
	end)
	tool.Deactivated:Connect(function()
		if CombatCam.trace then
			CombatCam.trace("button released")
		end
		swinging = nil
	end)
	tool.Equipped:Connect(function()
		selected = info.id
		Hud.setTool(info)
	end)
	tool.Unequipped:Connect(function()
		swinging = nil
		Facing.stop()
		Hud.setTool(nil)
		task.defer(Weapons.bareHands)
	end)
end

-- true while the character holds nothing, which is when the fists are out
local function emptyHanded(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and character:FindFirstChildOfClass("Tool") == nil
end

-- shows the fists as the weapon in hand, if nothing else is
function Weapons.bareHands()
	if emptyHanded() then
		Hud.setTool(Tools.get("fists"))
	end
end

-- Punching. There is no Tool to press, so the pointer is read here; presses on the screen's own
-- buttons never get this far. A finger that drags is turning the camera, not punching.
local DRAG = 14 -- pixels
local TAP = 0.12 -- seconds a finger rests before the punches start

local function watchFists()
	local press: InputObject? = nil
	local from = Vector2.zero
	UserInputService.InputBegan:Connect(function(input, processed)
		local kind = input.UserInputType
		local touch = kind == Enum.UserInputType.Touch
		local pressed = touch or kind == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2
		if processed or not pressed or not emptyHanded() or Delivery.spent() then
			return
		end
		press, from = input, if touch then Vector2.new(input.Position.X, input.Position.Y) else Vector2.zero
		local info = Tools.get("fists")
		task.spawn(function()
			if touch then
				task.wait(TAP)
				if press ~= input then -- let go already: a tap is one punch
					if (Vector2.new(input.Position.X, input.Position.Y) - from).Magnitude <= DRAG and emptyHanded() then
						swing(info)
					end
					return
				end
			end
			while press == input and emptyHanded() do
				if touch and (Vector2.new(input.Position.X, input.Position.Y) - from).Magnitude > DRAG then
					return
				end
				swing(info)
				task.wait(math.clamp(busyUntil - os.clock(), 0, 0.05))
			end
		end)
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == press then
			press = nil
		end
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
	Facing.init()
	PadEdge.init()
	watchFists()
	-- every respawn brings a new Backpack
	player.ChildAdded:Connect(function(child)
		if child:IsA("Backpack") then
			watchBackpack(child)
			local info = Tools.get(selected)
			if info and info.bare then
				task.delay(1, Weapons.bareHands)
			end
		end
	end)
	local existing = player:FindFirstChildOfClass("Backpack")
	if existing then
		watchBackpack(existing)
	end
end

return Weapons
