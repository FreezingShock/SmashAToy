-- What stands behind the toy while it hangs before the camera: the machine goes dark, and a glow in the toy's color with
-- slowly turning rays stands behind it, so the toy and the dice are all there is to see. Every die that hits lights the rays up;
-- the glow right behind the toy hardly changes, or the toy washes out in its bloom.
local Workspace = game:GetService("Workspace")

local Anim = require(script.Parent.Anim)
local Particles = require(script.Parent.Particles)
local Theme = require(script.Parent.Theme)
local C = Theme.Colors

local ClawStage = {}

local FAR = 8.4 -- studs from the camera to the dark: behind the claw's prongs, before the other toys
local RAYS, REACH = 12, 9
local SHOW = 0.22 -- seconds it takes to come up
local FLASH = 5 -- how fast a hit's light fades

export type Stage = {
	step: (at: Vector3) -> (), -- once a frame, with the toy's middle
	hit: (color: Color3) -> (),
	destroy: () -> (),
}

local function part(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local one = Instance.new("Part")
	one.Name, one.Size, one.Color, one.Material = name, size, color, material
	one.Anchored, one.CanCollide, one.CanTouch, one.CanQuery, one.CastShadow = true, false, false, false, false
	one.Transparency = 1
	one.Parent = parent
	return one
end

function ClawStage.new(color: Color3): Stage
	local folder = Instance.new("Folder")
	folder.Name = "ClawStage"
	folder.Parent = Workspace
	local dark = part(folder, "Dark", Vector3.new(60, 40, 0.1), C.well, Enum.Material.SmoothPlastic)
	local discs = {}
	for i, wide in { 7.4, 5.2, 3.4 } do
		discs[i] = part(folder, "Glow", Vector3.new(0.05, wide, wide), color, Enum.Material.Neon)
		discs[i].Shape = Enum.PartType.Cylinder
	end
	local rays = {}
	for i = 1, if Particles.phone() then RAYS // 2 else RAYS do
		rays[i] = part(folder, "Ray", Vector3.new(if i % 2 == 0 then 0.9 else 0.5, REACH, 0.05), color, Enum.Material.Neon)
	end
	local began, last, flash, tint = os.clock(), os.clock(), 0, color
	local self = {}
	function self.step(at: Vector3)
		local clock = os.clock()
		local f = math.min(1, (clock - began) / SHOW)
		flash *= math.exp(-FLASH * (clock - last))
		last = clock
		local camera = Workspace.CurrentCamera.CFrame
		dark.CFrame = camera * CFrame.new(0, 0, -FAR)
		dark.Transparency = 1 - 0.96 * f
		-- right behind the toy as the camera sees it
		local seen = camera:PointToObjectSpace(at)
		local k = (FAR - 0.1) / math.max(-seen.Z, 0.1)
		local middle = camera * CFrame.new(seen.X * k, seen.Y * k, -FAR + 0.1)
		local now = color:Lerp(tint, math.min(flash, 1))
		for i, disc in discs do
			disc.CFrame = middle * CFrame.new(0, 0, 0.02 * i) * CFrame.Angles(0, math.pi / 2, 0)
			disc.Color = now
			disc.Transparency = 1 - f * (0.1 + 0.05 * i + 0.05 * flash)
		end
		local turn = if Anim.reduced() then 0 else clock * 0.35
		for i, ray in rays do
			ray.CFrame = middle * CFrame.Angles(0, 0, turn + i / #rays * 2 * math.pi) * CFrame.new(0, REACH / 2 + 1.2, 0)
			ray.Color = now
			ray.Transparency = 1 - f * (0.09 + 0.12 * flash)
		end
	end
	function self.hit(with: Color3)
		flash, tint = 1, with
	end
	function self.destroy()
		folder:Destroy()
	end
	return self :: any
end

return ClawStage
