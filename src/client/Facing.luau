-- Turns the player's character to face what it is shooting at, and keeps it facing that way for a
-- moment while it walks. Everyone sees it, because a player's own screen moves their character.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Facing = {}

local C = Config.Attack
local target: Vector3? = nil
local ends = 0
local body: Humanoid? = nil -- whose own turning is switched off

local function release()
	if body then
		body.AutoRotate = true
	end
	target, body = nil, nil
end

local function update(dt: number)
	if not target then
		return
	end
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	-- in first person and with shift lock the camera already turns the character
	if os.clock() >= ends or not humanoid or humanoid ~= body or not root or root.Anchored or humanoid.Sit
		or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		release()
		return
	end
	local at = root.CFrame:PointToObjectSpace(target)
	if Vector3.new(at.X, 0, at.Z).Magnitude > 1 then
		local off = math.atan2(-at.X, -at.Z)
		root.CFrame *= CFrame.Angles(0, off * (1 - math.exp(-C.Turn * dt)), 0)
	end
end

function Facing.look(at: Vector3, seconds: number)
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Sit or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		return
	end
	if body ~= humanoid then
		release()
		body = humanoid
		humanoid.AutoRotate = false
	end
	target, ends = at, os.clock() + seconds
end

function Facing.stop()
	release()
end

function Facing.init()
	RunService.PreSimulation:Connect(update)
end

return Facing
