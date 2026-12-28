-- One claw of the ceiling line: a trolley on the rail, a cable, and a head with four fingers round a
-- toy. The line, its arm (BeltQueue) and whoever else hangs a toy from it use this same one.
local LineClaw = {}

local YELLOW, RED = Color3.fromRGB(255, 196, 61), Color3.fromRGB(255, 77, 94)
local STEEL, CYAN = Color3.fromRGB(154, 167, 184), Color3.fromRGB(95, 230, 255)

export type Claw = { parts: { Part }, sizes: { Vector3 }, scale: number }

function LineClaw.piece(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Size, part.Color, part.Material = size, color, material
	if shape then
		part.Shape = shape
	end
	part.Parent = parent
	return part
end

local UP = CFrame.Angles(0, 0, math.pi / 2) -- stands a cylinder on end

-- `scale` 1 fits a toy on the line; a bigger toy needs a bigger claw
function LineClaw.new(parent: Instance, scale: number?): Claw
	local function piece(...): Part
		return LineClaw.piece(parent, ...)
	end
	local Metal, Plastic, Neon = Enum.Material.Metal, Enum.Material.SmoothPlastic, Enum.Material.Neon
	local parts = {
		piece("Trolley", Vector3.new(1.5, 0.7, 1.9), YELLOW, Metal),
		piece("Cable", Vector3.new(1, 0.22, 0.22), STEEL, Metal, Enum.PartType.Cylinder),
		piece("Head", Vector3.new(0.7, 1.9, 1.9), RED, Plastic, Enum.PartType.Cylinder),
		piece("HeadGlow", Vector3.new(0.16, 2.05, 2.05), CYAN, Neon, Enum.PartType.Cylinder),
	}
	for _ = 1, 4 do
		table.insert(parts, piece("Shoulder", Vector3.new(2, 0.34, 0.5), STEEL, Metal))
		table.insert(parts, piece("Finger", Vector3.new(0.34, 2.8, 0.46), STEEL, Metal))
	end
	local claw = { parts = parts, sizes = {}, scale = 1 }
	for i, part in parts do
		claw.sizes[i] = part.Size
	end
	LineClaw.resize(claw, scale or 1)
	return claw
end

function LineClaw.resize(claw: Claw, scale: number)
	claw.scale = scale
	for i, part in claw.parts do
		part.Size = claw.sizes[i] * scale
	end
end

-- `rail` is the point of the rail it hangs from, `head` the height of its head; open 0 to 1
function LineClaw.pose(claw: Claw, rail: CFrame, head: number, open: number)
	local p, k = claw.parts, claw.scale
	p[1].CFrame = rail * CFrame.new(0, -0.9 * k, 0)
	local at = CFrame.new(rail.X, head, rail.Z) * rail.Rotation
	local from, to = rail.Y - 1.2 * k, head + 0.35 * k
	local long = math.max(0.05, from - to)
	p[2].Size = Vector3.new(long, 0.22 * k, 0.22 * k)
	p[2].CFrame = CFrame.new(rail.X, (from + to) / 2, rail.Z) * UP
	p[3].CFrame = at * UP
	p[4].CFrame = at * CFrame.new(0, -0.3 * k, 0) * UP
	for i = 0, 3 do
		local hinge = at * CFrame.Angles(0, i * math.pi / 2 + math.pi / 4, 0) * CFrame.new(0.7 * k, 0, 0) * CFrame.Angles(0, 0, open * 0.7)
		local elbow = hinge * CFrame.Angles(0, 0, -0.45)
		p[5 + i * 2].CFrame = elbow * CFrame.new(k, 0, 0)
		p[6 + i * 2].CFrame = hinge * CFrame.new(1.8 * k, -2.2 * k, 0)
	end
end

function LineClaw.destroy(claw: Claw)
	for _, part in claw.parts do
		part:Destroy()
	end
end

return LineClaw
