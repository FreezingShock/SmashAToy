-- What the claw machine and Toy Drop share while they are played: finding and hiding parts of the
-- machine, keeping characters out of the picture, and the camera. `g` is the running game: its `origin`
-- is the machine's place, and `eye`, `look`, `fov`, `shake`, `want` and `hiddenCharacters` are kept here.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Motion = require(script.Parent.Motion)
local Settings = require(script.Parent.Settings)

local PlayStage = {}

function PlayStage.partsOf(model: Instance, name: string): { BasePart }
	local out = {}
	local group = model:FindFirstChild(name)
	for _, part in if group then group:GetDescendants() else {} do
		if part:IsA("BasePart") then
			table.insert(out, part)
		end
	end
	return out
end

-- hidden for this player only, so the camera can look into the machine
function PlayStage.hide(objects: { Instance }, hidden: boolean)
	for _, object in objects do
		if object:IsA("BasePart") or object:IsA("Decal") then
			(object :: any).LocalTransparencyModifier = if hidden then 1 else 0
		elseif object:IsA("SurfaceGui") then
			object.Enabled = not hidden
		end
	end
end

function PlayStage.hideCharacters(g: any)
	for _, other in Players:GetPlayers() do
		local model = other.Character
		local root = model and model:FindFirstChild("HumanoidRootPart")
		if model and root and (root.Position - g.origin.Position).Magnitude < 24 then
			g.hiddenCharacters[model] = true
			PlayStage.hide(model:GetDescendants(), true)
		end
	end
end

function PlayStage.showCharacters(g: any)
	for model in g.hiddenCharacters do
		if model.Parent then
			PlayStage.hide(model:GetDescendants(), false)
		end
	end
end

-- moves toward a view given in the machine's space; quick to follow and safe to interrupt
function PlayStage.view(g: any, eye: Vector3, look: Vector3, fov: number, rate: number)
	g.want = { eye = eye, look = look, fov = fov, rate = rate }
end

function PlayStage.stepCamera(g: any, dt: number)
	local camera = Workspace.CurrentCamera
	local want = g.want
	local f = Motion.follow(want.rate, dt)
	g.eye, g.look = g.eye:Lerp(want.eye, f), g.look:Lerp(want.look, f)
	g.fov = Motion.lerp(g.fov, want.fov, f)
	g.shake *= math.exp(-9 * dt)
	local jolt = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * g.shake * Settings.get("shake")
	camera.CFrame = CFrame.lookAt(g.origin * (g.eye + jolt), g.origin * (g.look + jolt))
	camera.FieldOfView = g.fov
end

return PlayStage
