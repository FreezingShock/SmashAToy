-- Mythic, "Dream Bloom": a candy-sky machine. A heart halo, ribbon bow and drifting petals;
-- inside, heart lockets float over tiered pink cushions among stars.
local Kit = require(script.Parent.Parent.VendingKit)

local PINK = { 255, 196, 232 }
local MAGENTA = { 255, 85, 255 }
local ROSE = { 255, 130, 190 }
local CREAM = { 255, 244, 232 }
local DUSK = { 70, 28, 92 }

local function heart(spec, x: number, y: number, z: number, s: number, color: { number }, material: string)
	local extra = { material = material, collide = false }
	spec.ball("Heart", x - 0.27 * s, y + 0.2 * s, z, 0.62 * s, color, extra)
	spec.ball("Heart", x + 0.27 * s, y + 0.2 * s, z, 0.62 * s, color, extra)
	spec.box("Heart", x, y - 0.06 * s, z, 0.56 * s, 0.56 * s, 0.4 * s, color, { material = material, collide = false, rot = { 0, 0, 45 } })
end

return Kit.build({
	title = "DREAM BLOOM",
	body = PINK,
	trim = MAGENTA,
	accent = MAGENTA,
	liner = DUSK,
	shelf = { color = CREAM, material = "Glass", transparency = 0.35 },
	item = function(spec, x, y, z, i)
		spec.cyl("Cushion", "y", x, y + 0.14, z, 0.28, 1.1, if i % 2 == 0 then ROSE else CREAM, { material = "Fabric" })
		heart(spec, x, y + 0.82, z, 0.95, if i % 2 == 0 then MAGENTA else ROSE, "Neon")
		spec.ball("Sparkle", x + 0.5, y + 1.35, z, 0.16, CREAM, { material = "Neon", collide = false })
	end,
	crown = function(spec)
		for i = 0, 17 do -- heart-shaped halo
			local t = i / 18 * 2 * math.pi
			local x = 16 * math.sin(t) ^ 3 / 6.5
			local y = (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 6.5
			spec.ball("HaloBead", x, 15.6 + y, -0.2, 0.55, if i % 2 == 0 then MAGENTA else CREAM, { material = "Neon", collide = false })
		end
		heart(spec, 0, 15.5, -0.2, 2, ROSE, "SmoothPlastic")
		for _, side in { -1, 1 } do
			spec.ball("Puff", side * 3.2, 13.2, 0.4, 1.8, CREAM, Kit.pass)
			spec.ball("Puff", side * 2.1, 13.0, 0.9, 1.2, CREAM, Kit.pass)
		end
	end,
	exterior = function(spec)
		for _, side in { -1, 1 } do
			spec.box("BowWing", side * 0.75 - 0.9, 10.95, 2.85, 1.3, 0.75, 0.25, ROSE, { rot = { 0, 0, side * 22 }, collide = false })
			spec.box("BowTail", side * 0.45 - 0.9, 10.45, 2.8, 0.35, 0.9, 0.15, MAGENTA, { rot = { 0, 0, side * 28 }, collide = false })
			spec.cyl("Tower", "y", side * 4.55, 3.6, 0, 6.2, 1.1, CREAM)
			spec.ball("TowerCap", side * 4.55, 6.9, 0, 1.5, ROSE)
			spec.ball("TowerTip", side * 4.55, 7.85, 0, 0.45, MAGENTA, { material = "Neon", collide = false })
		end
		spec.ball("BowKnot", -0.9, 10.95, 2.95, 0.6, MAGENTA, Kit.pass)
		for i, p in { { -5.2, 9.4 }, { 5.0, 10.6 }, { -4.9, 13.8 }, { 5.3, 14.6 }, { 4.9, 8.6 }, { -5.4, 11.9 } } do
			spec.box("Petal", p[1], p[2], if i % 2 == 0 then 1.4 else -0.6, 0.55, 0.12, 0.35, ROSE, { rot = { 20 * i, 30 * i, 15 * i }, collide = false })
		end
	end,
	interior = function(spec)
		for i, p in { { -3.3, 9.9 }, { -2.0, 5.7 }, { -0.1, 7.9 }, { 1.4, 10.1 }, { -1.7, 10.2 }, { 1.5, 5.5 }, { -3.2, 7.4 }, { -0.1, 5.4 } } do
			spec.box("Star", p[1], p[2], -1.95, 0.3, 0.3, 0.06, CREAM, { material = "Neon", rot = { 0, 0, 45 + i * 7 } })
		end
		for _, x in { -3.45, 1.65 } do
			for i = 0, 5 do
				spec.ball("Garland", x, 4.6 + i * 1.1, 1.95, 0.3, if i % 2 == 0 then MAGENTA else CREAM, { material = "Neon", collide = false })
			end
		end
	end,
})
