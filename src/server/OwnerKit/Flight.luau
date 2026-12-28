-- Flying and walking through walls, on the owner's own body: a player's body is moved by their own computer.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Flight = {}

local flying: (() -> ())? = nil -- what ends it
local passing: RBXScriptConnection? = nil

local function body(): (Model?, BasePart?, Humanoid?)
	local model = Players.LocalPlayer.Character
	if not model then
		return nil, nil, nil
	end
	return model, model:FindFirstChild("HumanoidRootPart") :: BasePart?, model:FindFirstChildOfClass("Humanoid")
end

local function key(code: Enum.KeyCode): number
	return if UserInputService:IsKeyDown(code) and not UserInputService:GetFocusedTextBox() then 1 else 0
end

function Flight.stop()
	if flying then
		flying()
		flying = nil
	end
	if passing then
		passing:Disconnect()
		passing = nil
	end
end

-- on, or off again
function Flight.fly(speed: number)
	if flying then
		flying()
		flying = nil
		return
	end
	local _, root, humanoid = body()
	if not root or not humanoid then
		return
	end
	local hook = Instance.new("Attachment")
	hook.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0, push.MaxForce, push.VectorVelocity = hook, math.huge, Vector3.zero
	push.Parent = hook
	local turn = Instance.new("AlignOrientation")
	turn.Mode, turn.Attachment0, turn.RigidityEnabled = Enum.OrientationAlignmentMode.OneAttachment, hook, true
	turn.Parent = hook
	humanoid.PlatformStand = true
	local loop = RunService.Heartbeat:Connect(function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		-- MoveDirection is flat, from keys, thumbstick or finger; forward and back also follow where you look
		local look, side = camera.CFrame.LookVector, camera.CFrame.RightVector
		local flat = Vector3.new(look.X, 0, look.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
		local move = humanoid.MoveDirection
		local way = look * move:Dot(flat) + side * move:Dot(side) + Vector3.yAxis * (key(Enum.KeyCode.Space) - key(Enum.KeyCode.Q))
		push.VectorVelocity = if way.Magnitude > 1 then way.Unit * speed else way * speed
		turn.CFrame = CFrame.lookAlong(Vector3.zero, flat)
	end)
	flying = function()
		loop:Disconnect()
		hook:Destroy()
		humanoid.PlatformStand = false
	end
end

-- Roblox makes the body solid again by itself every step, so stopping is enough
function Flight.noclip()
	if passing then
		passing:Disconnect()
		passing = nil
		return
	end
	passing = RunService.Stepped:Connect(function()
		local model = body()
		for _, part in model and model:GetDescendants() or {} do
			if part:IsA("BasePart") then
				part.CanCollide = false
			end
		end
	end)
end

return Flight
