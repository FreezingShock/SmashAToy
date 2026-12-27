-- What the claw machine, Toy Drop and the Toy Cannon share while they are played: finding and hiding parts of the
-- machine, keeping characters out of the picture, and the camera. `g` is the running game: its `origin`
-- is the machine's place, and `eye`, `look`, `fov`, `shake`, `want` and `hiddenCharacters` are kept here.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Anim = require(script.Parent.Anim)
local Motion = require(script.Parent.Motion)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)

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

-- The player turns to the machine they play at. Their own camera never shows it, but the others see them stand there.
function PlayStage.face(origin: CFrame)
	local body = Players.LocalPlayer.Character
	local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local to = (origin.Position - root.Position) * Vector3.new(1, 0, 1)
		if to.Magnitude > 1 and to.Magnitude < 24 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + to)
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

-- lines of wind across the machine, `speed` studs a second to the right. `area` is in its space.
local STREAKS = 9

function PlayStage.stepWind(g: any, parent: Instance, dt: number, speed: number, area: { wide: number, low: number, high: number, z: number })
	if not g.wind then
		g.wind = {}
		for i = 1, STREAKS do
			local part = Instance.new("Part")
			part.Name = "Wind"
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			part.Material, part.Color, part.Transparency = Enum.Material.Neon, Theme.Colors.blue, 0.45
			part.Size = Vector3.new(0.9 + i % 3 * 0.4, 0.05, 0.05)
			part.Parent = parent
			g.wind[i] = { part = part, x = ((i * 37 % STREAKS) / STREAKS * 2 - 1) * area.wide, y = area.low + (i * 53 % STREAKS) / STREAKS * (area.high - area.low) }
		end
	end
	speed *= if Anim.reduced() then 1 / 3 else 1
	for _, line in g.wind do
		line.x = (line.x + speed * dt + area.wide) % (area.wide * 2) - area.wide
		line.part.CFrame = g.origin * CFrame.new(line.x, line.y, area.z)
	end
end

function PlayStage.clearWind(g: any)
	for _, line in g.wind or {} do
		line.part:Destroy()
	end
	g.wind = nil
end

return PlayStage
