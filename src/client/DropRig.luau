-- The places and moving parts of a Toy Drop, for whoever plays it (DropGame) and for the others who watch
-- (Shows/Drop). `g` holds the machine's `origin`, its `rig` and the capsule's `ball`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Drop = require(Shared:WaitForChild("Drop"))

local PlayStage = require(script.Parent.PlayStage)

local K = Config.Drop
local BIGGER = 1.4 -- a gold peg against a plain one
local HOP = 0.34 -- how high the capsule jumps off a peg

local DropRig = {}

export type Painted = { [BasePart]: { color: Color3, size: Vector3 } }

DropRig.Gold = Color3.fromRGB(255, 205, 50)

-- places in the machine's space --------------------------------------------------------------------

function DropRig.columnX(column: number): number
	return (column - Drop.Edge / 2) * K.Step
end

function DropRig.cupX(cup: number): number
	return DropRig.columnX((cup - 1) * 2)
end

function DropRig.rowY(row: number): number
	return K.LastRow + (Drop.Rows - row) * K.Row
end

-- the capsule's middle as it touches a peg of that row
function DropRig.restY(row: number): number
	return DropRig.rowY(row) + (K.Peg + K.Ball) / 2 - 0.04
end

function DropRig.bounceAt(row: number): number
	return K.First + (row - 1) * K.Beat
end

DropRig.Lands = DropRig.bounceAt(Drop.Rows) + K.Last

-- Where the capsule is `t` seconds into its fall, on its way to `row` (one past the last is the cup). `columns` is
-- where it goes by row, `chuteX` where it hung, `landY` how high it stops over the cup's toy.
function DropRig.along(columns: { number }, row: number, t: number, chuteX: number, landY: number): (number, number)
	local x1 = DropRig.columnX(columns[row])
	if row == 1 then
		local s = t / K.First
		-- it leaves the chute wherever that hangs, and slants a little toward the nearest peg or wall
		return chuteX + (x1 - chuteX) * s, K.Mouth + (DropRig.restY(1) - K.Mouth) * s * s
	end
	local last = row > Drop.Rows
	local s = (t - DropRig.bounceAt(row - 1)) / (if last then K.Last else K.Beat)
	local x0, y0 = DropRig.columnX(columns[row - 1]), DropRig.restY(row - 1)
	local y1 = if last then landY else DropRig.restY(row)
	return x0 + (x1 - x0) * s, y0 + (y1 - y0) * (if last then s * s else s) + 4 * HOP * s * (1 - s)
end

-- turns those pegs gold; `painted` keeps how they were, for `unpaint`
function DropRig.gild(machine: Model, pegs: { [string]: boolean }, painted: Painted)
	local group = machine:FindFirstChild("Pegs")
	for peg in pegs do
		local part = group and group:FindFirstChild("Peg_" .. peg) :: BasePart?
		if part and not painted[part] then
			painted[part] = { color = part.Color, size = part.Size }
			part.Color, part.Size = DropRig.Gold, part.Size * Vector3.new(1, BIGGER, BIGGER)
		end
	end
end

-- the machine's moving parts --------------------------------------------------------------------------

function DropRig.new(machine: Model, origin: CFrame): any
	local out: any = { chute = {}, doors = {}, cards = {}, pegs = {}, rest = {} }
	local function take(list: { any }, part: BasePart, more: any?)
		local entry = more or {}
		entry.part, entry.offset = part, origin:ToObjectSpace(part.CFrame)
		out.rest[part] = part.CFrame
		table.insert(list, entry)
	end
	for _, part in PlayStage.partsOf(machine, "Chute") do
		take(out.chute, part)
	end
	for _, part in PlayStage.partsOf(machine, "Doors") do
		local cup, side = string.match(part.Name, "^Door(%d)([LR])$")
		if cup then
			take(out.doors, part, { cup = tonumber(cup), side = if side == "L" then -1 else 1 })
		end
	end
	for _, part in PlayStage.partsOf(machine, "Cards") do
		local cup = tonumber(string.match(part.Name, "^Card(%d)$") or "")
		if cup then
			take(out.cards, part, { cup = cup })
		end
	end
	for _, part in PlayStage.partsOf(machine, "Pegs") do
		out.pegs[string.gsub(part.Name, "^Peg_", "")] = part
	end
	return out
end

function DropRig.chute(g: any, column: number)
	g.chuteX = DropRig.columnX(column)
	local at = g.origin * CFrame.new(g.chuteX, 0, 0)
	for i, item in g.rig.chute do
		g.chuteParts[i], g.chuteFrames[i] = item.part, at * item.offset
	end
	Workspace:BulkMoveTo(g.chuteParts, g.chuteFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- `open` 0 to 1: the two halves of a cup's floor swing down from its walls
function DropRig.doors(g: any, cup: number, open: number)
	for _, item in g.rig.doors do
		if item.cup == cup then
			local hinge = CFrame.new(DropRig.cupX(cup) + item.side * (K.Step - 0.03), K.Floor - 0.02, 0)
			item.part.CFrame = g.origin * hinge * CFrame.Angles(0, 0, item.side * open * math.rad(94)) * hinge:Inverse() * item.offset
		end
	end
end

-- a capsule: two half-sunk balls and a band
function DropRig.capsule(parent: Instance, color: Color3, glow: Color3): any
	local out: any = { parts = {}, offsets = {} }
	local model = Instance.new("Model")
	model.Name = "Capsule"
	local function part(shape: Enum.PartType, size: Vector3, offset: CFrame, tint: Color3, material: Enum.Material)
		local made = Instance.new("Part")
		made.Shape, made.Size, made.Color, made.Material = shape, size, tint, material
		made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch, made.CastShadow = true, false, false, false, false
		made.Parent = model
		table.insert(out.parts, made)
		table.insert(out.offsets, offset)
	end
	local d = K.Ball
	part(Enum.PartType.Ball, Vector3.one * d * 0.95, CFrame.new(0, 0.045, 0), color, Enum.Material.SmoothPlastic)
	part(Enum.PartType.Ball, Vector3.one * d * 0.95, CFrame.new(0, -0.045, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	part(Enum.PartType.Cylinder, Vector3.new(0.12, d * 1.02, d * 1.02), CFrame.Angles(0, 0, math.pi / 2), glow, Enum.Material.Neon)
	-- a ribbon behind it, for the fall
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(-d * 0.36, 0, 0), Vector3.new(d * 0.36, 0, 0)
	a.Parent, b.Parent = out.parts[1], out.parts[1]
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Lifetime, trail.LightEmission, trail.FaceCamera = 0.18, 0.7, true
	trail.Color = ColorSequence.new(glow, color)
	trail.Transparency = NumberSequence.new(0.45, 1)
	trail.Enabled = false
	trail.Parent = out.parts[1]
	out.trail = trail
	model.Parent = parent
	out.model = model
	return out
end

function DropRig.ball(g: any, x: number, y: number, turn: number)
	g.ballAt = Vector3.new(x, y, K.Deep)
	local at = g.origin * CFrame.new(g.ballAt) * CFrame.Angles(0.35, 0, turn)
	for i, part in g.ball.parts do
		part.CFrame = at * g.ball.offsets[i]
	end
end

function DropRig.unpaint(painted: Painted)
	for part, was in painted do
		part.Color, part.Size = was.color, was.size
	end
	table.clear(painted)
end

function DropRig.rest(g: any)
	for part, cframe in g.rig.rest do
		part.CFrame = cframe
	end
end

return DropRig
