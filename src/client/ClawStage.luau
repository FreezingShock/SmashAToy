-- What stands behind the toy while it hangs before the camera: the machine goes dark, and a glow in the toy's color with
-- slowly turning rays stands behind it, so the toy and the dice are all there is to see. Every die that hits lights the rays up;
-- the glow right behind the toy hardly changes, or the toy washes out in its bloom.
--
-- For the reveal it becomes the prize chamber's wall (client/Reveal): lamps of the seven rarities up both sides, a ring of
-- light round a dark plate, thin beams turning against the rays, and blocks circling behind the toy.
local Workspace = game:GetService("Workspace")

local Rarity = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local Particles = require(script.Parent.Particles)
local Theme = require(script.Parent.Theme)
local C = Theme.Colors

local ClawStage = {}

local FAR = 10 -- studs from the camera to the dark, about
local BEHIND = 4 -- and from the toy to the light on it: behind the claw, which stands behind the toy
-- the dark itself lies on the machine's back wall and both sides, in the machine's space: turned with the camera, the wall
-- came through it in a corner
local BACK, SIDE, LONG = -3.6, 5.6, 6.4
local WIDE = FAR / 8.4 -- everything on it is drawn this much larger
local RAYS, REACH = 12, 9 * WIDE
local SHOW = 0.22 -- seconds it takes to come up
local FLASH = 5 -- how fast a hit's light fades
local RING, TICKS, BEAMS, CUBES = 2.75 * WIDE, 16, 9, 10
local LADDER, STEP = 4 * WIDE, 0.74 * WIDE -- how far out the lamps stand, and from one up to the next

export type Stage = {
	step: (at: Vector3) -> (), -- once a frame, with the toy's middle
	hit: (color: Color3) -> (),
	climb: (step: number, power: number) -> (), -- the lamps are lit up to this rarity, 0 dark to 1 full
	hush: () -> (), -- everything dark, just before it goes off
	burst: (color: Color3, accent: Color3) -> (), -- and it goes off, in the toy's colors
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

-- `origin` is the machine's
function ClawStage.new(color: Color3, origin: CFrame): Stage
	local folder = Instance.new("Folder")
	folder.Name = "ClawStage"
	folder.Parent = Workspace
	local dark = part(folder, "Dark", Vector3.new(SIDE * 2, 14, 0.06), C.well, Enum.Material.SmoothPlastic)
	local sides = {}
	for i = 1, 2 do
		sides[i] = part(folder, "Dark", Vector3.new(0.06, 14, LONG), C.well, Enum.Material.SmoothPlastic)
	end
	local discs = {}
	for i, wide in { 7.4, 5.2, 3.4 } do
		discs[i] = part(folder, "Glow", Vector3.new(0.05, wide * WIDE, wide * WIDE), color, Enum.Material.Neon)
		discs[i].Shape = Enum.PartType.Cylinder
	end
	local rays = {}
	for i = 1, if Particles.phone() then RAYS // 2 else RAYS do
		rays[i] = part(folder, "Ray", Vector3.new(if i % 2 == 0 then 0.9 else 0.5, REACH, 0.05), color, Enum.Material.Neon)
	end
	local began, last, flash, tint = os.clock(), os.clock(), 0, color
	-- the chamber, built when the reveal starts
	local wall: any = nil
	local rung, power, open, wide, second, glow = 0, 0, 0, 0, color, 1
	local function chamber()
		if wall then
			return
		end
		wall = { lamps = {}, ticks = {}, beams = {}, cubes = {} }
		wall.halo = part(folder, "Halo", Vector3.new(0.05, RING * 2, RING * 2), color, Enum.Material.Neon)
		wall.plate = part(folder, "Plate", Vector3.new(0.05, RING * 1.86, RING * 1.86), C.well, Enum.Material.SmoothPlastic)
		wall.halo.Shape, wall.plate.Shape = Enum.PartType.Cylinder, Enum.PartType.Cylinder
		for i, rarity in Rarity.Order do
			local trim = Rarity.Info[rarity].trim
			for _, side in { -1, 1 } do
				table.insert(wall.lamps, { step = i, side = side, color = Color3.fromRGB(trim[1], trim[2], trim[3]),
					part = part(folder, "Lamp", Vector3.new(0.9, 0.4, 0.06), C.well, Enum.Material.Neon) })
			end
		end
		for i = 1, TICKS do
			local size = if i % 4 == 0 then 0.3 else 0.16
			wall.ticks[i] = part(folder, "Tick", Vector3.new(size, size, 0.05), color, Enum.Material.Neon)
		end
		for i = 1, if Particles.phone() then 0 else BEAMS do
			wall.beams[i] = part(folder, "Beam", Vector3.new(0.14, REACH, 0.04), color, Enum.Material.Neon)
		end
		for i = 1, CUBES do
			local size = 0.14 + i % 3 * 0.06
			wall.cubes[i] = part(folder, "Cube", Vector3.new(size, size, size), color, Enum.Material.Neon)
		end
	end
	local self = {}
	function self.step(at: Vector3)
		local clock = os.clock()
		local f = math.min(1, (clock - began) / SHOW)
		local dt = clock - last
		flash *= math.exp(-FLASH * dt)
		last = clock
		local camera = Workspace.CurrentCamera.CFrame
		local seen = camera:PointToObjectSpace(at)
		local far = BEHIND - seen.Z
		dark.CFrame = origin * CFrame.new(0, 8, BACK)
		dark.Transparency = 1 - f -- solid once it is up: one clear thing before another hides wrongly
		for i, side in sides do
			side.CFrame = origin * CFrame.new(if i == 1 then -SIDE else SIDE, 8, BACK + LONG / 2)
			side.Transparency = dark.Transparency
		end
		-- right behind the toy as the camera sees it
		local k = (far - 0.1) / math.max(-seen.Z, 0.1)
		local middle = camera * CFrame.new(seen.X * k, seen.Y * k, -far + 0.1)
		local now = color:Lerp(tint, math.min(flash, 1))
		for i, disc in discs do
			disc.CFrame = middle * CFrame.new(0, 0, 0.02 * i) * CFrame.Angles(0, math.pi / 2, 0)
			disc.Color = now
			disc.Transparency = 1 - f * (0.1 + 0.05 * i + 0.05 * flash) * glow
		end
		local turn = if Anim.reduced() then 0 else clock * 0.35
		if wall then
			local ease = 1 - math.exp(-9 * dt)
			wide += (open - wide) * ease
			local round = middle * CFrame.new(0, 0, 0.12)
			local flat = CFrame.Angles(0, math.pi / 2, 0)
			wall.halo.CFrame, wall.plate.CFrame = round * flat, round * CFrame.new(0, 0, 0.06) * flat
			wall.halo.Color, wall.plate.Color = now, now:Lerp(C.well, 0.9)
			wall.halo.Transparency, wall.plate.Transparency = 1 - 0.85 * wide, 1 - 0.97 * wide
			for _, lamp in wall.lamps do
				lamp.part.CFrame = camera * CFrame.new(lamp.side * LADDER, (lamp.step - 3.4) * STEP, -far + 0.2)
				lamp.part.Color = if lamp.step <= rung then C.well:Lerp(lamp.color, 0.12 + 0.88 * power) else C.well:Lerp(lamp.color, 0.12)
				lamp.part.Transparency = math.max(open, wide) -- the plate under the toy has steps of its own then
			end
			for i, tick in wall.ticks do
				tick.CFrame = round * CFrame.Angles(0, 0, -turn * 2.4 + i / TICKS * 2 * math.pi) * CFrame.new(0, RING + 0.28, 0.02)
				tick.Color = if i % 4 == 0 then C.text else second
				tick.Transparency = 1 - 0.9 * wide
			end
			for i, beam in wall.beams do
				beam.CFrame = middle * CFrame.Angles(0, 0, -turn * 1.7 + i / BEAMS * 2 * math.pi) * CFrame.new(0, REACH / 2 + RING * wide, 0.03)
				beam.Color = second
				beam.Transparency = 1 - 0.5 * wide
			end
			-- they pass behind the toy, never in front of it
			for i, cube in wall.cubes do
				local a = turn * 2 + i / CUBES * 2 * math.pi
				local far = RING * (1.25 + 0.5 * (1 - wide)) + i % 2 * 0.2
				cube.CFrame = round * CFrame.new(math.cos(a) * far, math.sin(a) * far * 0.45 - 0.5, 0.2) * CFrame.Angles(a * 2, a, i)
				cube.Color = if i % 3 == 0 then now else second
				cube.Transparency = 1 - wide
			end
		end
		for i, ray in rays do
			ray.CFrame = middle * CFrame.Angles(0, 0, turn + i / #rays * 2 * math.pi) * CFrame.new(0, REACH / 2 + 1.2, 0)
			ray.Color = now
			ray.Transparency = 1 - f * (0.09 + 0.12 * flash + 0.3 * wide) * glow
		end
	end
	function self.hit(with: Color3)
		flash, tint = 1, with
	end
	function self.climb(step: number, bright: number)
		chamber()
		rung, power = step, bright
		local trim = Rarity.Info[Rarity.All[step]].trim
		tint, flash = Color3.fromRGB(trim[1], trim[2], trim[3]), 1
	end
	function self.hush()
		chamber()
		power, glow, flash = 0.1, 0, 0
	end
	function self.burst(with: Color3, accent: Color3)
		chamber()
		color, tint, second = with, with, accent
		power, glow, flash, open = 0.5, 1, 1, 1
	end
	function self.destroy()
		folder:Destroy()
	end
	return self :: any
end

return ClawStage
