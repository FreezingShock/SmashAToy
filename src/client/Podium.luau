-- The podium an upgradeable thing stands on, and the thing itself, from the parts of
-- UpgradeShow.fit. The UPGRADES window and the gear in an Arcade both build it here, so they look
-- the same. `at` places machine space (see Shared/Morph), and `scale` is studs for each stud of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tiers = require(Shared:WaitForChild("Tiers"))
local UpgradeShow = require(Shared:WaitForChild("UpgradeShow"))

local Podium = {}

local TOP, RIM, FOOT = Color3.fromRGB(66, 54, 118), Color3.new(1, 1, 1), Color3.fromRGB(38, 30, 78)

function Podium.rgb(color: { number }): Color3
	return Color3.fromRGB(color[1], color[2], color[3])
end

function Podium.glow(tier: number): Color3
	return Podium.rgb(Tiers.get(tier).glow)
end

function Podium.piece(parent: Instance?, material: string): Part
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = (Enum.Material :: any)[material]
	part.Parent = parent
	return part
end

-- where a frame of machine space is
function Podium.frame(at: CFrame, scale: number, cf: CFrame): CFrame
	return at * CFrame.new(cf.Position * scale) * cf.Rotation
end

-- three discs; returns the lit one, to be painted in the tier's color
function Podium.build(parent: Instance, at: CFrame, scale: number): Part
	local function disc(wide: number, tall: number, top: number, color: Color3, material: string): Part
		local part = Podium.piece(parent, material)
		part.Name = "Podium"
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(tall, wide, wide) * scale
		part.Color = color
		part.CFrame = Podium.frame(at, scale, CFrame.new(0, top - tall / 2, UpgradeShow.Middle.Z) * CFrame.Angles(0, 0, math.rad(90)))
		return part
	end
	disc(15, 0.8, UpgradeShow.Floor, TOP, "SmoothPlastic")
	local ring = disc(15.6, 0.3, UpgradeShow.Floor - 0.35, RIM, "Neon")
	disc(16.8, 1, UpgradeShow.Floor - 0.8, FOOT, "SmoothPlastic")
	return ring
end

export type Piece = { part: Part, cf: CFrame, y: number } -- cf in machine space

function Podium.stand(parent: Instance, parts: { UpgradeShow.Part }, at: CFrame, scale: number): { Piece }
	local out = {}
	for _, spec in parts do
		if (spec.transparency or 0) >= 1 then
			continue
		end
		local part = Podium.piece(nil, spec.material)
		if spec.shape then
			part.Shape = (Enum.PartType :: any)[spec.shape]
		end
		part.Transparency = spec.transparency or 0
		part.Size = Vector3.new(spec.size[1], spec.size[2], spec.size[3]) * scale
		part.Color = Podium.rgb(spec.color)
		part.CFrame = Podium.frame(at, scale, spec.cf)
		part.Parent = parent
		table.insert(out, { part = part, cf = spec.cf, y = spec.cf.Position.Y })
	end
	return out
end

return Podium
