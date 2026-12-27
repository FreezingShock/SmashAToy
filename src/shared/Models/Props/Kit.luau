-- Shared colours and building blocks for the props (see Models/Catalog, kind "prop").
-- A prop stands on its origin (floor centre, or the lowest point of a wall or ceiling piece)
-- and faces +Z. Wall pieces have their back at z = 0.
local Spec = require(script.Parent.Parent.Spec)

local Kit = {}

Kit.new = Spec.new

Kit.DARK = { 34, 36, 52 }
Kit.INK = { 22, 22, 34 }
Kit.STEEL = { 154, 167, 184 }
Kit.WOOD = { 170, 118, 76 }
Kit.WOOD_DARK = { 112, 76, 52 }
Kit.SOIL = { 72, 48, 38 }
Kit.CLAY = { 196, 104, 72 }
Kit.PLUM = { 92, 66, 150 }
Kit.WHITE = { 240, 240, 245 }
Kit.RED = { 255, 85, 85 }
Kit.BLUE = { 85, 140, 255 }
Kit.GREEN = { 85, 230, 110 }
Kit.PINK = { 255, 100, 235 }
Kit.AQUA = { 75, 225, 225 }
Kit.YELLOW = { 255, 232, 90 }
Kit.GOLD = { 255, 180, 40 }
Kit.LEAF = { 62, 176, 92 }
Kit.LEAF_DARK = { 38, 126, 82 }
Kit.LEAF_LIGHT = { 126, 214, 96 }
Kit.BLOSSOM = { 255, 150, 205 }

Kit.CANDY = { Kit.RED, Kit.BLUE, Kit.GREEN, Kit.PINK, Kit.AQUA, Kit.YELLOW }

-- trim nothing bumps into
Kit.SOFT = { collide = false }
Kit.NEON = { material = "Neon", collide = false }
Kit.FABRIC = { material = "Fabric" }
Kit.CLOTH = { material = "Fabric", collide = false }
Kit.WOODEN = { material = "WoodPlanks" }
Kit.METAL = { material = "Metal" }

export type Spec = any

-- a flat leaf or frond reaching out from (x, y, z): `turn` is its compass angle, `lift` how
-- far it tips up, both in degrees
function Kit.leaf(spec: Spec, x: number, y: number, z: number, turn: number, lift: number, length: number, width: number, color: { number }, thick: number?)
	local t, l = math.rad(turn), math.rad(lift)
	local out = length / 2 * math.cos(l)
	spec.box("Leaf", x + out * math.cos(t), y + length / 2 * math.sin(l), z - out * math.sin(t),
		length, thick or 0.18, width, color, { collide = false, rot = { 0, turn, lift } })
end

-- a square pot with a lip, soil and a neon band; returns the height of the soil
function Kit.pot(spec: Spec, x: number, z: number, width: number, height: number, color: { number }, band: { number }?): number
	spec.box("PotFoot", x, height * 0.1, z, width * 0.72, height * 0.2, width * 0.72, Kit.DARK)
	spec.box("Pot", x, height * 0.55, z, width * 0.88, height * 0.7, width * 0.88, color)
	spec.box("PotLip", x, height * 0.92, z, width, height * 0.16, width, color)
	spec.box("Soil", x, height + 0.03, z, width * 0.82, 0.08, width * 0.82, Kit.SOIL, Kit.SOFT)
	if band then
		spec.box("PotBand", x, height * 0.5, z, width * 0.9, 0.16, width * 0.9, band, Kit.NEON)
	end
	return height
end

-- a rounded voxel clump: three crossed boxes
function Kit.clump(spec: Spec, x: number, y: number, z: number, size: number, color: { number }, extra: { [string]: any }?)
	local props = extra or Kit.SOFT
	spec.box("Clump", x, y, z, size, size * 0.62, size * 0.62, color, props)
	spec.box("Clump", x, y, z, size * 0.62, size, size * 0.62, color, props)
	spec.box("Clump", x, y, z, size * 0.62, size * 0.62, size, color, props)
end

-- pixel art, one part per run of like pixels. `rows` are strings from the top, `colors` maps
-- a character to a colour ("." is empty). Centred on x, from height `bottom`, in the X/Y plane.
function Kit.pixels(spec: Spec, rows: { string }, colors: { [string]: { number } }, pixel: number, x: number, bottom: number, z: number, depth: number, extra: { [string]: any }?)
	local wide = #rows[1]
	for r, row in rows do
		local i = 1
		while i <= wide do
			local c = string.sub(row, i, i)
			local j = i
			while j < wide and string.sub(row, j + 1, j + 1) == c do
				j += 1
			end
			if colors[c] then
				spec.box("Pixel", x + ((i + j) / 2 - (wide + 1) / 2) * pixel, bottom + (#rows - r + 0.5) * pixel, z,
					(j - i + 1) * pixel, pixel, depth, colors[c], extra or Kit.SOFT)
			end
			i = j + 1
		end
	end
end

-- the same pixel art lying on the floor, its top row toward -Z
function Kit.mosaic(spec: Spec, rows: { string }, colors: { [string]: { number } }, pixel: number, y: number)
	local wide = #rows[1]
	for r, row in rows do
		local i = 1
		while i <= wide do
			local c = string.sub(row, i, i)
			local j = i
			while j < wide and string.sub(row, j + 1, j + 1) == c do
				j += 1
			end
			if colors[c] then
				spec.box("Tile", ((i + j) / 2 - (wide + 1) / 2) * pixel, y, (r - (#rows + 1) / 2) * pixel,
					(j - i + 1) * pixel, 0.06, pixel, colors[c], Kit.SOFT)
			end
			i = j + 1
		end
	end
end

return Kit
