-- The leaves lying on the skylights. Sunlight.canopy says where each one is, and the client's rays
-- come through the gaps it leaves. In winter they are slabs of snow on frosted limbs. They sit above the glass and hide with the roof.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sunlight = require(ReplicatedStorage.Shared.Sunlight)
local Winter = require(ReplicatedStorage.Shared.Winter)
local Build = require(script.Parent.Build)

local Canopy = {}

local SHADES = { Color3.fromRGB(70, 138, 66), Color3.fromRGB(104, 176, 78), Color3.fromRGB(158, 212, 96) }
local BLOSSOM = Color3.fromRGB(240, 150, 200)
local WOOD = Color3.fromRGB(78, 52, 44)
local FROSTED = Color3.fromRGB(150, 160, 190)

local function piece(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material)
	local part = Build.part(parent, {
		Name = name, Size = size, CFrame = at, Color = color, Material = material,
		CanCollide = false, CanQuery = false, CastShadow = false,
	})
	part:AddTag("Roof")
end

function Canopy.build(parent: Instance, opening: Sunlight.Opening)
	local leaves = Sunlight.canopy(opening)
	local snowy = Winter.enabled
	for i, leaf in leaves do
		local shade = math.clamp(math.ceil(leaf.shade * 3), 1, 3)
		local color = if snowy then Winter.color(Winter.SNOW[shade]) elseif i % 11 == 0 then BLOSSOM else SHADES[shade]
		local at = CFrame.new(leaf.x, leaf.y, leaf.z) * CFrame.Angles(0, math.rad(leaf.yaw), 0)
		piece(parent, "Leaf", Vector3.new(leaf.size, 0.4, leaf.size), at, color, if snowy then Enum.Material.Snow else Enum.Material.LeafyGrass)
	end
	-- the limbs they grow from, just over the leaves
	local x, z = (opening.x0 + opening.x1) / 2, (opening.z0 + opening.z1) / 2
	local wood = if snowy then FROSTED else WOOD
	local long, y = opening.x1 - opening.x0 - 2, opening.leaves + 2.3
	piece(parent, "Limb", Vector3.new(long, 0.9, 0.9), CFrame.new(x, y, z), wood, Enum.Material.Wood)
	for i = -1, 1 do
		local turn = CFrame.Angles(0, math.rad(if i == 0 then 118 else 62), 0)
		piece(parent, "Limb", Vector3.new((opening.z1 - opening.z0) * 0.9, 0.5, 0.5), CFrame.new(x + i * long / 3, y - 0.1, z) * turn, wood, Enum.Material.Wood)
	end
end

return Canopy
