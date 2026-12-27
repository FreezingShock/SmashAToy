-- Epic, "Hex Cabinet": a wizard's curio machine. Crystal spires and a floating orb on top;
-- inside, potion bottles on dark stone under a rune circle.
local Kit = require(script.Parent.Parent.VendingKit)

local PLUM = { 66, 26, 86 }
local PURPLE = { 170, 0, 170 }
local VIOLET = { 206, 110, 255 }
local STONE = { 74, 66, 90 }
local BREW = { { 120, 255, 190 }, { 255, 90, 200 }, { 120, 190, 255 } }

local function crystal(spec, x: number, y: number, z: number, h: number, tilt: number)
	spec.box("Crystal", x, y + h / 2, z, 0.6, h, 0.6, VIOLET, { material = "Glass", transparency = 0.2, rot = { 0, 45, tilt } })
	spec.box("CrystalCore", x, y + h / 2, z, 0.2, h * 0.8, 0.2, VIOLET, { material = "Neon", rot = { 0, 45, tilt } })
end

return Kit.build({
	title = "HEX CABINET",
	body = PLUM,
	trim = PURPLE,
	accent = VIOLET,
	liner = { 34, 14, 50 },
	shelf = { color = STONE, material = "Slate" },
	item = function(spec, x, y, z, i)
		local brew = BREW[(i - 1) % #BREW + 1]
		spec.ball("Flask", x, y + 0.48, z, 0.95, brew, { material = "Glass", transparency = 0.25 })
		spec.ball("Brew", x, y + 0.42, z, 0.55, brew, { material = "Neon" })
		spec.cyl("Neck", "y", x, y + 1.08, z, 0.4, 0.34, { 200, 232, 255 }, { material = "Glass", transparency = 0.4 })
		spec.cyl("Cork", "y", x, y + 1.35, z, 0.2, 0.42, { 176, 130, 80 }, { material = "Wood" })
	end,
	crown = function(spec)
		for _, side in { -1, 1 } do
			spec.bar("Arch", side * 3.9, 12.9, side * 2.0, 14.6, 0.1, 0.45, PURPLE)
			spec.bar("Arch", side * 2.0, 14.6, side * 0.55, 15.1, 0.1, 0.45, PURPLE)
			crystal(spec, side * 3.6, 12.9, 0.1, 2.4, side * -14)
			crystal(spec, side * 2.6, 12.9, -0.9, 1.5, side * -8)
		end
		spec.ball("Orb", 0, 16.1, 0.1, 1.5, VIOLET, { material = "Neon", light = 14, collide = false })
		spec.ball("OrbShell", 0, 16.1, 0.1, 2.1, { 200, 160, 255 }, { material = "Glass", transparency = 0.7, collide = false })
	end,
	exterior = function(spec)
		for _, side in { -1, 1 } do
			crystal(spec, side * 4.55, 0, 2.0, 2.2, side * -18)
			crystal(spec, side * 4.9, 0, 0.9, 1.3, side * -30)
			for i = 0, 2 do
				spec.box("Rune", side * 4.02, 5.5 + i * 1.6, 0, 0.08, 0.7, 0.7, VIOLET, { material = "Neon", rot = { 45, 0, 0 } })
			end
		end
	end,
	interior = function(spec)
		for i = 0, 11 do -- rune circle on the back wall
			local a = i / 12 * 2 * math.pi
			spec.box("RuneRing", -0.9 + math.cos(a) * 2.4, 7.4 + math.sin(a) * 2.4, -1.96, 0.3, 0.3, 0.08, VIOLET, { material = "Neon", rot = { 0, 0, math.deg(a) } })
		end
		for _, x in { -3.3, 1.45 } do
			spec.cyl("Candle", "y", x, 4.55, 0.9, 1.1, 0.3, { 240, 232, 210 })
			spec.ball("Flame", x, 5.3, 0.9, 0.26, { 255, 170, 80 }, { material = "Neon", collide = false })
		end
	end,
})
