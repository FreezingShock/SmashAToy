-- The places and moving parts of a Toy Cannon, for whoever plays it (CannonGame) and for the others who watch
-- (Shows/Cannon). `g` holds the machine's `origin`, its `rig`, where the barrel points, and the lists of a frame's moves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Booth = require(Shared:WaitForChild("Models"):WaitForChild("Cannons"):WaitForChild("Booth"))
local Cannon = require(Shared:WaitForChild("Cannon"))
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))

local PlayStage = require(script.Parent.PlayStage)
local Theme = require(script.Parent.Theme)

local K = Config.Cannon
local SCALE = Vector3.new(K.Scale[1], K.Scale[2], -K.Scale[3])
local GOLD = Theme.Colors.gold

local CannonRig = {}

CannonRig.Scale = SCALE

-- a place of the rules, in the machine's space
function CannonRig.place(at: Vector3): Vector3
	return Vector3.new(0, K.Deck, K.Mouth) + at * SCALE
end

-- where a toy stands on its shelf `seconds` into the round; `rules` are the round's, once its dice have rolled
function CannonRig.standing(origin: CFrame, toy: Cannon.Toy, seconds: number, rules: any?): CFrame
	local at = CannonRig.place(Cannon.toyAt(rules or Economy, toy, seconds))
	return origin * CFrame.new(at.X, Booth.shelf(Economy.Cannon.rows[toy.row]), at.Z)
end

-- the machine's moving parts --------------------------------------------------------------------------

function CannonRig.new(machine: Model, origin: CFrame): any
	local out: any = { rest = {} }
	for _, name in { "Barrel", "Ring", "Bumper", "Doors" } do
		out[name] = {}
		for _, part in PlayStage.partsOf(machine, name) do
			out.rest[part] = part.CFrame
			table.insert(out[name], { part = part, offset = origin:ToObjectSpace(part.CFrame), side = if part.Name == "DoorL" then -1 else 1 })
		end
	end
	return out
end

-- the way the barrel points on screen: the machine is squeezed, so it is not the rules' own angle
local function facing(yaw: number): number
	return math.atan2(math.sin(yaw) * K.Scale[1], math.cos(yaw) * K.Scale[3])
end

-- Everything that moves in a frame is collected here and moved in one go: a full machine of rich toys is
-- thousands of parts.
function CannonRig.push(g: any, part: BasePart, cframe: CFrame)
	g.count += 1
	g.parts[g.count], g.frames[g.count] = part, cframe
end

function CannonRig.moveAll(g: any)
	for i = #g.parts, g.count + 1, -1 do
		g.parts[i], g.frames[i] = nil, nil
	end
	if g.count > 0 then
		Workspace:BulkMoveTo(g.parts, g.frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	g.count = 0
end

function CannonRig.barrel(g: any)
	local at = CFrame.new(Booth.Pivot) * CFrame.Angles(0, -facing(g.yaw), 0)
	local tremble = if g.held then g.power * 0.035 else 0
	local kick = CFrame.new((math.random() - 0.5) * tremble, -0.12 * g.kick + (math.random() - 0.5) * tremble, 0.75 * g.kick) * CFrame.Angles(0.22 * g.kick, 0, 0)
	local whole = g.origin * at * kick * CFrame.new(-Booth.Pivot)
	for _, item in g.rig.Barrel do
		CannonRig.push(g, item.part, whole * item.offset)
	end
	local up, out = math.sin(math.rad(Booth.Rise)), math.cos(math.rad(Booth.Rise))
	g.tip = (at * kick * CFrame.new(0, up * Booth.Reach, -out * Booth.Reach)).Position
end

function CannonRig.sweepers(g: any, seconds: number)
	for name, at in { Ring = Cannon.ringAt(seconds), Bumper = Cannon.bumperAt(seconds) } do
		local shift = g.origin * CFrame.new(at.X * SCALE.X, 0, 0)
		for _, item in g.rig[name] do
			CannonRig.push(g, item.part, shift * item.offset)
		end
	end
end

-- `open` 0 to 1: the two halves of the trapdoor swing down
function CannonRig.doors(g: any, open: number)
	for _, item in g.rig.Doors do
		local hinge = CFrame.new(item.side * K.Hatch.w / 2, K.Deck, K.Hatch.z)
		item.part.CFrame = g.origin * hinge * CFrame.Angles(0, 0, item.side * open * math.rad(94)) * hinge:Inverse() * item.offset
	end
end

function CannonRig.round(parent: Instance?, name: string, size: number, color: Color3): BasePart
	local part = Instance.new("Part")
	part.Name, part.Shape, part.Size = name, Enum.PartType.Ball, Vector3.one * size
	part.Color, part.Material = color, Enum.Material.Neon
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Parent = parent
	return part
end

-- a glowing ball with a ribbon behind it
function CannonRig.ball(parent: Instance?, color: Color3): any
	local part = CannonRig.round(parent, "Cannonball", K.Ball, GOLD)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, K.Ball * 0.4, 0), Vector3.new(0, -K.Ball * 0.4, 0)
	a.Parent, b.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Lifetime, trail.LightEmission, trail.FaceCamera = 0.3, 0.8, true
	trail.Color = ColorSequence.new(GOLD, color)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Enabled = false
	trail.Parent = part
	return { part = part, trail = trail }
end

function CannonRig.rest(g: any)
	for part, cframe in g.rig.rest do
		part.CFrame = cframe
	end
end

return CannonRig
