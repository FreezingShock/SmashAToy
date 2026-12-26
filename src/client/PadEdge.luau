-- Keeps a player who swings a close-up weapon off the smash pad. Inside the toy, or right up
-- against it, the character hides the hit; the body jumps to the toy by itself (Attack), so the
-- character slides out to the edge of the pad and swings from there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Layout = require(Shared:WaitForChild("MapLayout")) :: any

local Anim = require(script.Parent.Anim)
local Facing = require(script.Parent.Facing)

local PadEdge = {}

local C = Config.Attack
local EDGE = Layout.smashBay.padSize / 2 + C.Edge -- studs from the middle of the pad to stand at
local pad: CFrame? = nil
local edge = EDGE
local ends = 0
local sliding: Vector3? = nil -- how far out the slide has got, seen from the pad

-- Where someone at this point of the pad has to stand: straight out over the nearest side, and not
-- so near its ends that a swing falls short. Nil if they are off the pad already.
function PadEdge.goal(at: Vector3, from: number?): Vector3?
	local side = from or EDGE
	local x, z = math.abs(at.X), math.abs(at.Z)
	if math.max(x, z) >= side - 0.05 then
		return nil
	end
	local along = math.sqrt(C.Stand ^ 2 - side ^ 2)
	if x > z then
		return Vector3.new(if at.X < 0 then -side else side, at.Y, math.clamp(at.Z, -along, along))
	end
	return Vector3.new(math.clamp(at.X, -along, along), at.Y, if at.Z < 0 then -side else side)
end

-- the part of a speed that goes in over the side of the pad this goal is on
local function inward(goal: Vector3, speed: Vector3): Vector3
	local out = if math.abs(goal.X) > math.abs(goal.Z) then Vector3.new(math.sign(goal.X), 0, 0) else Vector3.new(0, 0, math.sign(goal.Z))
	return out * math.min(0, speed:Dot(out))
end

local function update(dt: number)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not pad or os.clock() >= ends or not root or root.Anchored or not humanoid or humanoid.Sit then
		pad, sliding = nil, nil
		return
	end
	local now = pad:PointToObjectSpace(root.Position)
	-- the slide keeps its own place, so the toy's parts cannot hold the character inside
	local at = if sliding then Vector3.new(sliding.X, now.Y, sliding.Z) else now
	local goal = PadEdge.goal(at, edge)
	if not goal then
		sliding = nil
		return
	end
	local way = goal - at
	local step = C.Slide * dt
	at = if way.Magnitude <= step then goal else at + way.Unit * step
	sliding = if at == goal then nil else at
	root.CFrame = root.CFrame.Rotation + pad * at
	local speed = root.AssemblyLinearVelocity
	-- walking on along the edge still works, walking in does not
	root.AssemblyLinearVelocity = speed - pad:VectorToWorldSpace(inward(goal, pad:VectorToObjectSpace(speed)))
end

-- a close-up weapon swings at this toy: off the pad for that long, turned to the toy if it moved
function PadEdge.keep(toy: Instance, seconds: number)
	local floor = toy:GetAttribute("Floor")
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not floor or not root then
		return
	end
	pad, ends, edge = floor, os.clock() + seconds, EDGE
	if Anim.reduced() then
		-- the body stays with the character, so it only steps out of the toy, near enough to hit it
		local _, size = (toy :: Model):GetBoundingBox()
		edge = math.min(EDGE, math.max(size.X, size.Z) / 2 + C.Room)
	end
	if PadEdge.goal(floor:PointToObjectSpace(root.Position), edge) then
		Facing.look(floor.Position, seconds)
	end
end

function PadEdge.init()
	RunService.PreSimulation:Connect(update)
end

return PadEdge
