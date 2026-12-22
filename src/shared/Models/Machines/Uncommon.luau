-- Uncommon, "Sprout Stop": a greenhouse machine. Wooden planter base, leaf crown and vines;
-- inside, seed pods on plank shelves under a grow lamp.
local Kit = require(script.Parent.Parent.VendingKit)

local GREEN = { 58, 140, 84 }
local LEAF = { 85, 214, 90 }
local BRIGHT = { 85, 255, 85 }
local WOOD = { 150, 104, 70 }
local SOIL = { 80, 56, 44 }
local PETAL = { { 255, 214, 90 }, { 255, 140, 160 }, { 250, 250, 240 } }

local function leaf(spec, x: number, y: number, z: number, w: number, tilt: number)
	spec.box("Leaf", x, y, z, w, 0.18, w * 0.5, LEAF, { rot = { 0, 0, tilt }, collide = false })
end

return Kit.build({
	title = "SPROUT STOP",
	body = GREEN,
	trim = WOOD,
	trimMaterial = "Wood",
	accent = BRIGHT,
	liner = { 38, 74, 56 },
	shelf = { color = WOOD, material = "WoodPlanks" },
	item = function(spec, x, y, z, i)
		spec.cyl("Pot", "y", x, y + 0.25, z, 0.5, 0.75, { 196, 110, 72 })
		spec.cyl("PotRim", "y", x, y + 0.52, z, 0.14, 0.9, { 216, 130, 88 })
		spec.ball("SeedPod", x, y + 0.95, z, 0.8, LEAF)
		spec.ball("Bud", x, y + 1.38, z, 0.34, PETAL[(i - 1) % #PETAL + 1])
	end,
	crown = function(spec)
		spec.box("Soil", 0, 13.0, 0, 7.6, 0.25, 4.4, SOIL)
		spec.cyl("Stem", "y", 0, 14.0, 0, 1.9, 0.35, { 70, 160, 70 })
		spec.ball("Bloom", 0, 15.15, 0, 0.9, { 255, 214, 90 })
		leaf(spec, -0.9, 14.4, 0, 1.8, -28)
		leaf(spec, 0.9, 13.9, 0, 1.8, 28)
		for i, x in { -3, -1.8, 1.9, 3.1 } do
			spec.ball("Bush", x, 13.45, if i % 2 == 0 then -0.8 else 0.9, 1.2, if i % 2 == 0 then LEAF else GREEN, Kit.pass)
		end
	end,
	exterior = function(spec)
		spec.box("Planter", 0, 0.9, 2.9, 8.4, 0.9, 0.8, WOOD, { material = "WoodPlanks" })
		for i = 0, 6 do
			spec.ball("Sprig", -3.6 + i * 1.2, 1.55, 2.9, 0.55, if i % 2 == 0 then LEAF else BRIGHT, Kit.pass)
		end
		for i = 0, 6 do -- vine climbing the left edge
			local y = 4.3 + i * 1.05
			spec.box("Vine", -4.25, y, 2.55, 0.14, 1.1, 0.14, { 60, 130, 60 }, { rot = { 0, 0, if i % 2 == 0 then 16 else -16 }, collide = false })
			leaf(spec, if i % 2 == 0 then -4.6 else -4.0, y + 0.2, 2.65, 0.65, if i % 2 == 0 then -30 else 30)
		end
	end,
	interior = function(spec)
		spec.box("GrowLamp", -0.9, 10.35, -0.4, 4.8, 0.14, 0.3, { 255, 120, 220 }, { material = "Neon" })
		for i, x in { -3.3, -1.7, 0, 1.4 } do
			local length = if i % 2 == 0 then 0.9 else 1.4
			spec.box("Hanging", x, 10.55 - length / 2, -1.85, 0.12, length, 0.12, { 60, 130, 60 }, Kit.pass)
			leaf(spec, x + 0.2, 10.55 - length, -1.85, 0.55, 30)
		end
	end,
})
