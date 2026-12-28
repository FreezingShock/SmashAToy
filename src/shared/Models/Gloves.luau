-- The gloves a player's fists wear, one design for each tier (shared/Tiers) of the Fists. Tier 0 is
-- bare hands. Each list is one hand, written as in ToolModels, about the middle of a hand 1 stud
-- wide: the arm runs up (+Y), the knuckles are at the bottom (-Y) and -Z is the front. server/GloveView
-- puts them on the hands; the book and UPGRADES show a pair side by side.
local Gloves = {}

Gloves.Names = { "Bare Fists", "Iron Wraps", "Neon Boxers", "Gold Gauntlets", "Crystal Crushers", "Cosmic Mitts" }

function Gloves.name(tier: number): string
	return Gloves.Names[tier + 1]
end

local Kit = require(script.Parent.ToolKit)

local List: { { any } } = {}

-- bare: a clenched fist with four knuckles
do
	local skin, deep = { 255, 204, 160 }, { 222, 164, 122 }
	local k = Kit.new(0, {})
	k:box({ 0, -0.1, 0 }, { 0.9, 0.6, 0.85 }, skin)
	k:box({ 0.5, -0.05, -0.28 }, { 0.28, 0.4, 0.3 }, skin)
	k:box({ 0, 0.3, 0 }, { 0.6, 0.2, 0.6 }, deep)
	for i = -1.5, 1.5 do
		k:box({ i * 0.23, -0.46, -0.02 }, { 0.2, 0.18, 0.7 }, skin)
	end
	List[1] = k.list
end

-- a fat round glove: `across` wide, with a thumb and a cuff that goes round the arm
local function mitt(k: any, across: number, thumb: any)
	k:ball({ 0, -0.42, -0.04 }, across, "body")
	k:ball({ 0, -0.66, -0.12 }, across * 0.86, "body")
	k:ball({ across * 0.44, -0.2, -0.36 }, across * 0.42, thumb)
	k:tube({ 0, -0.02, 0 }, "y", 0.7, 1.46, "body")
	k:tube({ 0, 0.3, 0 }, "y", 0.36, 1.54, "trim")
	k:tube({ 0, 0.52, 0 }, "y", 0.14, 1.62, "dark")
	k:tube({ 0, 0.18, 0 }, "y", 0.12, 1.58, "glow")
end

-- tier 1: strapped steel with round knuckles and a dial on the back
do
	local k = Kit.new(1)
	mitt(k, 1.5, "dark")
	k:tube({ 0, -0.3, 0 }, "y", 0.16, 1.54, "dark")
	for i = -1.5, 1.5 do
		k:ball({ i * 0.34, -1.02 + math.abs(i) * 0.07, -0.34 }, 0.38, "trim")
	end
	k:tube({ 0, -0.42, -0.76 }, "z", 0.14, 0.62, "dark")
	k:tube({ 0, -0.42, -0.8 }, "z", 0.14, 0.42, "glow")
	List[2] = k.list
end

-- tier 2: big boxing gloves with stripes of light
do
	local k = Kit.new(2)
	mitt(k, 1.72, "trim")
	k:tube({ 0, -0.5, -0.06 }, "x", 0.16, 1.72, "glow")
	k:tube({ 0.32, -0.5, -0.06 }, "x", 0.1, 1.64, "glow2")
	k:tube({ -0.32, -0.5, -0.06 }, "x", 0.1, 1.64, "glow2")
	k:tube({ 0, 0.4, 0 }, "y", 0.08, 1.58, "glow2")
	List[3] = k.list
end

-- tier 3: golden gauntlets: a crown for a cuff, ruby knuckles
do
	local k = Kit.new(3)
	mitt(k, 1.62, "trim")
	for i = -1.5, 1.5 do
		k:ball({ i * 0.36, -1.12 + math.abs(i) * 0.08, -0.3 }, 0.4, "trim")
		k:ball({ i * 0.36, -1.22 + math.abs(i) * 0.08, -0.42 }, 0.24, "glow2")
	end
	k:around({ 0, 0.7, 0 }, "y", 8, 0.74, { 0.24, 0.1, 0.34 }, "trim")
	k:star({ 0, -0.4, -0.86 }, "z", 0.5, 0.12, "glow2")
	List[4] = k.list
end

-- tier 4: crystal growing from the knuckles of a lit glove
do
	local k = Kit.new(4)
	mitt(k, 1.56, "glow")
	for i = -1.5, 1.5 do
		k:shard({ i * 0.34, -1.02, -0.2 }, { i * 0.3, -1, -0.25 }, if math.abs(i) < 1 then 0.6 else 0.44, 0.27, if i % 2 == 0.5 then "glow2" else "glow", nil, true)
		k:shard({ i * 0.3, -0.98, 0.24 }, { i * 0.35, -1, 0.35 }, 0.3, 0.2, "trim", "Glass")
	end
	for _, side in { -1, 1 } do
		k:shard({ side * 0.68, 0.4, 0.2 }, { side, 0.8, 0.2 }, 0.4, 0.22, "glow2", nil, true)
	end
	k:star({ 0, -0.4, -0.82 }, "z", 0.44, 0.12, "glow2")
	List[5] = k.list
end

-- tier 5: two small planets with rings and moons
do
	local k = Kit.new(5)
	mitt(k, 1.78, "glow")
	k:tube({ 0, -0.62, -0.06 }, "y", 0.12, 1.76, "glow2")
	k:tube({ 0, -0.34, -0.04 }, "y", 0.1, 1.8, "glow")
	k:star({ 0, -0.44, -0.94 }, "z", 0.6, 0.12, "star")
	for _, at in { { -0.5, -1.1, -0.3 }, { 0.05, -1.4, -0.14 }, { 0.5, -1.06, -0.42 }, { 0.3, -1.14, 0.4 } } do
		k:ball(at, 0.24, "star")
	end
	k.name = "Tier"
	k:around({ 0, -0.46, 0 }, "y", 12, 1.24, { 0.5, 0.16, 0.08 }, { "glow2", "glow" })
	k:ball({ 1.24, -0.46, 0 }, 0.3, "star")
	List[6] = k.list
end

-- the right hand's pieces
function Gloves.get(tier: number): { any }
	return List[math.clamp(tier, 0, #List - 1) + 1]
end

-- the left hand's: the same, mirrored
function Gloves.mirrored(tier: number): { any }
	local out = {}
	for i, spec in Gloves.get(tier) do
		local new = table.clone(spec)
		new[2] = { -spec[2][1], spec[2][2], spec[2][3] }
		if spec.rot then
			new.rot = { spec.rot[1], -spec.rot[2], -spec.rot[3] }
		end
		out[i] = new
	end
	return out
end

-- both hands side by side, standing on their wrists with the knuckles up, for pictures of them
function Gloves.pair(tier: number): { any }
	local out = {}
	for side, list in { Gloves.mirrored(tier), Gloves.get(tier) } do
		local across = if side == 1 then -1.1 else 1.1
		for _, spec in list do
			local new = table.clone(spec)
			new[2] = { spec[2][1] + across, -spec[2][2], spec[2][3] }
			if spec.rot then
				new.rot = { -spec.rot[1], spec.rot[2], -spec.rot[3] }
			end
			table.insert(out, new)
		end
	end
	return out
end

return Gloves
