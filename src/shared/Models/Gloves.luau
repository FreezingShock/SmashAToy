-- The gloves a player's fists wear, one design for each tier (shared/Tiers) of the Fists. Tier 0 is
-- bare hands. Each list is one hand, written as in ToolModels, about the middle of a hand 1 stud
-- wide: the arm runs up (+Y), the knuckles are at the bottom (-Y) and -Z is the front. server/GloveView
-- puts them on the hands; the book and UPGRADES show a pair side by side.
local Gloves = {}

Gloves.Names = { "Bare Fists", "Iron Wraps", "Neon Boxers", "Gold Gauntlets", "Crystal Crushers", "Cosmic Mitts" }

function Gloves.name(tier: number): string
	return Gloves.Names[tier + 1]
end

local SKIN, SKIN_DARK = { 255, 204, 160 }, { 222, 164, 122 }

local List: { { any } } = {}

-- bare: a clenched fist with four knuckles
do
	local specs: { any } = {
		{ { 0.9, 0.6, 0.85 }, { 0, -0.1, 0 }, SKIN, "SmoothPlastic" },
		{ { 0.28, 0.4, 0.3 }, { 0.5, -0.05, -0.28 }, SKIN, "SmoothPlastic" },
		{ { 0.6, 0.2, 0.6 }, { 0, 0.3, 0 }, SKIN_DARK, "SmoothPlastic" },
	}
	for i = -1.5, 1.5 do
		table.insert(specs, { { 0.2, 0.18, 0.7 }, { i * 0.23, -0.46, -0.02 }, SKIN, "SmoothPlastic" })
	end
	List[1] = specs
end

-- tier 1: cloth wraps with iron plates over the knuckles
do
	local wrap, band, iron = { 92, 100, 126 }, { 160, 172, 200 }, { 214, 226, 242 }
	local specs: { any } = {
		{ { 1.14, 0.62, 1.1 }, { 0, -0.12, 0 }, wrap, "Fabric" },
		{ { 1.2, 0.14, 1.16 }, { 0, 0.02, 0 }, band, "Fabric" },
		{ { 1.06, 0.34, 1.02 }, { 0, 0.36, 0 }, band, "Fabric" },
		{ { 1.12, 0.1, 1.08 }, { 0, 0.4, 0 }, wrap, "Fabric" },
		{ { 0.32, 0.4, 0.32 }, { 0.62, -0.04, -0.34 }, wrap, "Fabric" },
		{ { 1.18, 0.2, 0.34 }, { 0, -0.4, -0.42 }, iron, "Metal" },
	}
	for i = -1.5, 1.5 do
		table.insert(specs, { { 0.22, 0.22, 0.26 }, { i * 0.28, -0.52, -0.42 }, iron, "Metal" })
	end
	List[2] = specs
end

-- tier 2: big round boxing gloves with glowing stripes
do
	local main, deep, white, glow = { 62, 190, 80 }, { 36, 122, 62 }, { 240, 246, 255 }, { 124, 255, 91 }
	List[3] = {
		{ { 1.5, 1.0, 1.44 }, { 0, -0.34, -0.04 }, main, "SmoothPlastic" },
		{ { 1.26, 1.24, 1.2 }, { 0, -0.34, -0.04 }, main, "SmoothPlastic" },
		{ { 1.66, 0.72, 1.16 }, { 0, -0.36, -0.04 }, main, "SmoothPlastic" },
		{ { 0.46, 0.66, 0.54 }, { 0.86, -0.12, -0.34 }, deep, "SmoothPlastic" },
		{ { 1.14, 0.42, 1.1 }, { 0, 0.42, 0 }, white, "Fabric" },
		{ { 1.2, 0.12, 1.16 }, { 0, 0.42, 0 }, glow, "Neon" },
		{ { 0.22, 0.1, 1.48 }, { 0, -0.96, -0.04 }, glow, "Neon" },
		{ { 0.22, 0.86, 0.1 }, { 0, -0.4, -0.78 }, glow, "Neon" },
		{ { 0.34, 0.34, 0.1 }, { -0.44, -0.3, -0.78 }, white, "SmoothPlastic" },
	}
end

-- tier 3: plated golden gauntlets with a ruby
do
	local gold, light, dark, ruby = { 255, 190, 40 }, { 255, 232, 130 }, { 168, 112, 30 }, { 255, 76, 96 }
	local specs: { any } = {
		{ { 1.34, 0.72, 1.28 }, { 0, -0.18, 0 }, gold, "Metal" },
		{ { 1.2, 0.3, 1.16 }, { 0, 0.3, 0 }, dark, "Metal" },
		{ { 1.42, 0.3, 1.38 }, { 0, 0.54, 0 }, gold, "Metal" },
		{ { 1.56, 0.12, 1.52 }, { 0, 0.72, 0 }, light, "Metal" },
		{ { 0.4, 0.56, 0.44 }, { 0.76, -0.14, -0.3 }, gold, "Metal" },
		{ { 0.92, 0.5, 0.14 }, { 0, -0.1, -0.68 }, light, "Metal" },
		{ { 0.34, 0.34, 0.14 }, { 0, -0.1, -0.74 }, ruby, "Neon", rot = { 0, 0, 45 } },
	}
	for i = -1.5, 1.5 do
		table.insert(specs, { { 0.3, 0.34, 1.2 }, { i * 0.33, -0.66, -0.04 }, light, "Metal" })
		table.insert(specs, { { 0.24, 0.24, 0.26 }, { i * 0.33, -0.72, -0.62 }, gold, "Metal" })
	end
	List[4] = specs
end

-- tier 4: crystal fists with spikes growing from the knuckles
do
	local base, plate, shard, ice = { 150, 80, 190 }, { 240, 130, 240 }, { 255, 140, 232 }, { 170, 246, 255 }
	local specs: { any } = {
		{ { 1.4, 0.8, 1.34 }, { 0, -0.18, 0 }, base, "SmoothPlastic" },
		{ { 1.52, 0.26, 1.46 }, { 0, 0.34, 0 }, plate, "Neon" },
		{ { 1.2, 0.3, 1.16 }, { 0, 0.58, 0 }, base, "SmoothPlastic" },
		{ { 0.42, 0.58, 0.46 }, { 0.8, -0.16, -0.3 }, plate, "Glass" },
		{ { 0.5, 0.5, 0.16 }, { 0, -0.14, -0.74 }, ice, "Neon", rot = { 0, 0, 45 } },
		{ { 1.5, 0.24, 1.42 }, { 0, -0.62, 0 }, plate, "Glass" },
	}
	for i = -1.5, 1.5 do
		local tall = if math.abs(i) < 1 then 0.62 else 0.46
		table.insert(specs, { { 0.26, tall, 0.3 }, { i * 0.36, -0.72 - tall / 2, -0.34 }, if i % 1 == 0.5 and i > 0 then ice else shard, "Neon",
			rot = { -14, 0, i * 9 } })
		table.insert(specs, { { 0.2, 0.36, 0.22 }, { i * 0.36, -0.88, 0.32 }, ice, "Glass", rot = { 14, 0, i * 9 } })
	end
	for _, side in { -1, 1 } do
		table.insert(specs, { { 0.18, 0.6, 0.22 }, { side * 0.82, 0.42, 0.2 }, shard, "Neon", rot = { 0, 0, -side * 32 } })
	end
	List[5] = specs
end

-- tier 5: huge starry mitts with a glowing core and cubes in orbit
do
	local night, violet, cyan, glow = { 40, 20, 100 }, { 112, 70, 214 }, { 90, 235, 255 }, { 200, 130, 255 }
	local specs: { any } = {
		{ { 1.72, 1.2, 1.64 }, { 0, -0.36, 0 }, night, "SmoothPlastic" },
		{ { 1.5, 1.42, 1.42 }, { 0, -0.36, 0 }, night, "SmoothPlastic" },
		{ { 1.84, 0.3, 1.76 }, { 0, -0.36, 0 }, violet, "Metal" },
		{ { 0.5, 0.74, 0.6 }, { 0.98, -0.16, -0.34 }, violet, "Metal" },
		{ { 1.28, 0.34, 1.24 }, { 0, 0.44, 0 }, violet, "Metal" },
		{ { 1.4, 0.12, 1.36 }, { 0, 0.62, 0 }, cyan, "Neon" },
		{ { 0.62, 0.62, 0.14 }, { 0, -0.36, -0.9 }, glow, "Neon", rot = { 0, 0, 45 } },
		{ { 0.3, 0.3, 0.18 }, { 0, -0.36, -0.94 }, { 255, 255, 255 }, "Neon" },
	}
	for i = -1.5, 1.5 do
		table.insert(specs, { { 0.3, 0.3, 0.34 }, { i * 0.4, -1.14, -0.42 }, cyan, "Neon" })
	end
	for _, at in { { -0.6, -0.1 }, { 0.62, -0.7 }, { 0.5, 0.0 }, { -0.5, -0.75 } } do
		table.insert(specs, { { 0.12, 0.12, 0.1 }, { at[1], at[2], -0.84 }, { 255, 255, 255 }, "Neon" })
	end
	for i = 1, 6 do
		local turn = i / 6 * math.pi * 2
		table.insert(specs, { { 0.2, 0.2, 0.2 }, { math.cos(turn) * 1.35, -0.3 + math.sin(turn * 2) * 0.22, math.sin(turn) * 1.3 },
			if i % 2 == 0 then cyan else glow, "Neon", rot = { i * 30, i * 45, 0 } })
	end
	List[6] = specs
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
