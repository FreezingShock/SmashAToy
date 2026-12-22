-- The conveyor loop in the hall: four straight runs and four turning corners. An anchored part
-- with a velocity carries whoever stands on it. The moving slats and arrows are the client's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.MapLayout)
local Build = require(script.Parent.Build)

local Belts = {}

local RUBBER = Color3.fromRGB(26, 27, 36)
local RAIL = Color3.fromRGB(255, 232, 90)
local STEEL = Color3.fromRGB(154, 167, 184)
local RAIL_W = 0.5

function Belts.build(parent: Instance): Folder
	local loop = Layout.beltLoop
	local x0, x1, z0, z1 = loop.x0, loop.x1, loop.z0, loop.z1
	local width, speed, half = loop.width, loop.speed, loop.width / 2

	local folder = Instance.new("Folder")
	folder.Name = "Belts"

	local function surface(name: string, x: number, z: number, w: number, d: number, vx: number, vz: number)
		local part = Build.part(folder, {
			Name = name,
			Size = Vector3.new(w, 0.2, d),
			CFrame = CFrame.new(x, 0.1, z),
			Color = RUBBER,
		})
		part.AssemblyLinearVelocity = Vector3.new(vx * speed, 0, vz * speed)
	end

	local midX, midZ = (x0 + x1) / 2, (z0 + z1) / 2
	local runX, runZ = x1 - x0 - width, z1 - z0 - width
	surface("Belt", midX, z0, runX, width, 1, 0)
	surface("Belt", x1, midZ, width, runZ, 0, 1)
	surface("Belt", midX, z1, runX, width, -1, 0)
	surface("Belt", x0, midZ, width, runZ, 0, -1)
	-- a corner pushes diagonally, which takes a rider from one centre line to the next
	surface("Corner", x1, z0, width, width, 1, 1)
	surface("Corner", x1, z1, width, width, -1, 1)
	surface("Corner", x0, z1, width, width, -1, -1)
	surface("Corner", x0, z0, width, width, 1, -1)

	local function rail(x: number, z: number, w: number, d: number)
		Build.part(folder, {
			Name = "Rail",
			Size = Vector3.new(w, 0.35, d),
			CFrame = CFrame.new(x, 0.175, z),
			Color = RAIL,
			Material = Enum.Material.Neon,
			CastShadow = false,
		})
	end
	-- an outer and an inner rail, each one closed rectangle
	for _, out in { 1, -1 } do
		local shift = out * (half + RAIL_W / 2)
		local left, right, north, south = x0 - shift, x1 + shift, z0 - shift, z1 + shift
		rail(midX, north, right - left + RAIL_W, RAIL_W)
		rail(midX, south, right - left + RAIL_W, RAIL_W)
		rail(left, midZ, RAIL_W, south - north - RAIL_W)
		rail(right, midZ, RAIL_W, south - north - RAIL_W)
	end
	-- a steel hub marks each turn
	for _, x in { x0, x1 } do
		for _, z in { z0, z1 } do
			local inward = Vector3.new(if x == x0 then 1 else -1, 0, if z == z0 then 1 else -1)
			local at = Vector3.new(x, 0.45, z) + inward * (half + RAIL_W + 1)
			Build.part(folder, {
				Name = "Hub",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.9, 2, 2),
				CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2),
				Color = STEEL,
				Material = Enum.Material.Metal,
			})
		end
	end

	folder.Parent = parent
	return folder
end

return Belts
