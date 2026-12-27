-- What the player's own feet sound like: steps by distance walked, a jump and a landing. Roblox's own
-- sounds for these are muted once ours exist. Other players keep Roblox's, which fade with distance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sounds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sounds"))

local Fx = require(script.Parent.Fx)
local Sprint = require(script.Parent.Sprint)

local Steps = {}

local STRIDE, RUNNING = 5.8, 6.6 -- studs between two steps
local AWAY = 6 -- studs in one frame: they were moved, not walking
local FALL = 0.3 -- seconds in the air before a landing is heard
local RISING = 12 -- studs a second upward: a jump, not a stair
local THEIRS = { Running = true, Jumping = true, Landing = true } -- Roblox's names

local muted: Instance? = nil
local last: Vector3? = nil
local walked, air = 0, 0

local function mute(root: BasePart)
	if muted == root or #Sounds.takes("step") == 0 then
		return
	end
	muted = root
	local function quiet(child: Instance)
		if THEIRS[child.Name] and child:IsA("Sound") then
			child.Volume = 0
		end
	end
	root.ChildAdded:Connect(quiet)
	for _, child in root:GetChildren() do
		quiet(child)
	end
end

function Steps.update(dt: number)
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 then
		last = nil
		return
	end
	mute(root)
	local at, before = root.Position, last
	last = at
	local moved = if before then ((at - before) * Vector3.new(1, 0, 1)).Magnitude else 0
	if not before or moved > AWAY or humanoid.WalkSpeed <= 0 then
		walked, air = 0, 0
		return
	end
	if humanoid.FloorMaterial == Enum.Material.Air then
		if air == 0 and at.Y - before.Y > RISING * dt then
			Fx.play("jump")
		end
		air += dt
		return
	end
	if air > FALL then
		Fx.play("land")
		walked = 0
	end
	air = 0
	walked += moved
	local stride = if Sprint.running() then RUNNING else STRIDE
	if walked >= stride then
		walked %= stride
		Fx.play("step", (if Sprint.running() then 1.06 else 1) + (math.random() - 0.5) * 0.08)
	end
end

return Steps
