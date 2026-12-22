-- What a hired worker wears and carries on top of its Cast character. It grows with the worker's
-- tier (shared/Tiers), so a good crew can be seen from across the room.
local Cast = require(script.Parent.Cast)
local TierLook = require(script.Parent.Models.TierLook)
local Tiers = require(script.Parent.Tiers)

local Flush = require(script.Parent.Flush)

local Outfit = {}

type Piece = { on: string, size: Vector3, at: CFrame, color: { number }, lit: boolean?, raw: boolean?, halo: boolean? }

-- what is held in the right hand
local WOOD = { 160, 110, 70 }
local DOWN = CFrame.new(0, -0.9, 0) * CFrame.Angles(math.rad(-45), 0, 0)
local HELD: { [string]: { Piece } } = {
	worker_collector = { -- a broom that reaches the floor
		{ on = "Right Arm", size = Vector3.new(0.18, 0.18, 2.5), at = DOWN * CFrame.new(0, 0, -1.1), color = WOOD },
		{ on = "Right Arm", size = Vector3.new(1.1, 0.5, 0.45), at = DOWN * CFrame.new(0, 0, -2.45), color = { 255, 204, 60 } },
	},
	worker_smasher = { -- a mallet
		{ on = "Right Arm", size = Vector3.new(0.22, 0.22, 1.9), at = CFrame.new(0, -0.9, -0.8), color = WOOD },
		{ on = "Right Arm", size = Vector3.new(1.1, 0.75, 0.65), at = CFrame.new(0, -0.9, -1.85), color = { 120, 126, 148 } },
	},
}

local function pieces(id: string, tier: number): { Piece }
	local out = {}
	for _, piece in HELD[id] or {} do
		table.insert(out, piece)
	end
	local look = Tiers.get(tier)
	local function add(on: string, size: Vector3, at: CFrame, color: { number }, lit: boolean?, halo: boolean?)
		table.insert(out, { on = on, size = size, at = at, color = color, lit = lit, raw = true, halo = halo })
	end
	for _, side in { -1, 1 } do
		local arm = if side < 0 then "Left Arm" else "Right Arm"
		local leg = if side < 0 then "Left Leg" else "Right Leg"
		if tier >= 1 then -- shoulder plates
			add(arm, Vector3.new(1.2, 0.42, 1.2), CFrame.new(0.08 * side, 1.02, 0), look.main)
			add(arm, Vector3.new(1.24, 0.12, 1.24), CFrame.new(0.08 * side, 0.8, 0), look.trim)
		end
		if tier >= 2 then -- lit wrists and boots
			add(arm, Vector3.new(1.18, 0.16, 1.18), CFrame.new(0, -0.3, 0), look.glow, true)
			add(leg, Vector3.new(1.2, 0.14, 1.34), CFrame.new(0, -0.48, -0.06), look.glow, true)
		end
		if tier >= 3 then -- a spike on each shoulder
			add(arm, Vector3.new(0.34, 0.5, 0.34), CFrame.new(0.16 * side, 1.4, 0) * CFrame.Angles(0, math.rad(45), math.rad(-14 * side)), look.trim)
		end
		if tier >= 4 then -- crystal fins on the back
			add("Torso", Vector3.new(0.3, 1.3, 0.3), CFrame.new(0.95 * side, 0.8, 0.95) * CFrame.Angles(0, 0, math.rad(-35 * side)), look.glow, true)
			add("Torso", Vector3.new(0.24, 0.9, 0.24), CFrame.new(1.2 * side, 0.1, 0.95) * CFrame.Angles(0, 0, math.rad(-65 * side)), look.trim)
		end
	end
	if tier >= 3 then -- a medal
		add("Torso", Vector3.new(0.46, 0.46, 0.1), CFrame.new(-0.5, 0.35, -0.66) * CFrame.Angles(0, 0, math.rad(45)), look.glow, true)
	end
	if tier >= 5 then -- a halo of cubes
		for i = 1, 8 do
			local turn = i / 8 * math.pi * 2
			add("Head", Vector3.one * 0.24, CFrame.new(math.cos(turn) * 1.15, 1.75, math.sin(turn) * 1.15) * CFrame.Angles(0, -turn, 0),
				if i % 2 == 0 then look.glow else look.trim, true, true)
		end
	end
	return out
end

-- puts it all on a character that Cast.build made
function Outfit.wear(model: Model, id: string, tier: number)
	for _, piece in pieces(id, tier) do
		local limb = model:FindFirstChild(piece.on) :: BasePart?
		if not limb then
			continue
		end
		local color = if piece.raw then piece.color else TierLook.paint(piece.color, false, tier)
		local part = Instance.new("Part")
		part.Name = if piece.halo then "Halo" else "Held"
		part.Size = piece.size
		part.Color = Color3.fromRGB(color[1], color[2], color[3])
		part.Material = if piece.lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CollisionGroup = "Extras"
		part.CastShadow = false
		part.CFrame = limb.CFrame * piece.at
		part.Parent = model
		local motor = Instance.new("Motor6D")
		motor.Name = "HeldJoint"
		motor.Part0 = limb
		motor.Part1 = part
		motor.C0, motor.C1 = piece.at, CFrame.identity
		motor.Parent = limb
	end
	Flush.character(model)
end

-- a whole worker, dressed for a tier
function Outfit.build(id: string, tier: number, floor: CFrame): Model
	local model = Cast.build(id, nil, floor)
	Outfit.wear(model, id, tier)
	return model
end

return Outfit
