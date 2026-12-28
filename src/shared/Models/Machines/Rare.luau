-- Rare, "Tide Tank": a diving-bell machine. Portholes, rivets and a periscope outside;
-- inside, bubbles drift past pearl shells on glass shelves.
local Kit = require(script.Parent.Parent.VendingKit)

local NAVY = { 40, 56, 140 }
local BLUE = { 85, 85, 255 }
local AQUA = { 120, 220, 255 }
local BRASS = { 214, 170, 90 }
local CORAL = { 255, 112, 110 }

return Kit.build({
	title = "TIDE TANK",
	body = NAVY,
	trim = BRASS,
	trimMaterial = "Metal",
	bodyMaterial = "Metal",
	accent = AQUA,
	liner = { 24, 60, 110 },
	shelf = { color = AQUA, material = "Glass", transparency = 0.5 },
	item = function(spec, x, y, z, i)
		spec.cyl("ShellBase", "y", x, y + 0.14, z, 0.28, 1.05, if i % 2 == 0 then CORAL else BLUE)
		spec.ball("Pearl", x, y + 0.62, z, 0.7, { 238, 244, 255 })
		spec.box("ShellLid", x, y + 0.85, z - 0.45, 1, 0.14, 0.85, if i % 2 == 0 then CORAL else BLUE, { rot = { 55, 0, 0 } })
	end,
	crown = function(spec)
		spec.cyl("Dome", "y", 0, 13.15, 0, 0.5, 4.4, BLUE, { material = "Metal" })
		spec.ball("DomeTop", 0, 13.3, 0, 2.6, BLUE, { material = "Metal" })
		spec.cyl("Periscope", "y", 0, 15.1, 0, 1.5, 0.45, BRASS, { material = "Metal" })
		spec.cyl("PeriscopeHead", "z", 0, 15.9, 0.25, 1, 0.6, BRASS, { material = "Metal" })
		spec.cyl("PeriscopeLens", "z", 0, 15.9, 0.8, 0.1, 0.45, AQUA, { material = "Neon" })
	end,
	exterior = function(spec)
		for _, side in { -1, 1 } do
			spec.cyl("PortholeRing", "x", side * 4.1, 7.6, 0, 0.3, 2.4, BRASS, { material = "Metal" })
			spec.cyl("PortholeGlass", "x", side * 4.24, 7.6, 0, 0.1, 1.8, AQUA, { material = "Neon", transparency = 0.25 })
			spec.box("PortholeBar", side * 4.32, 7.6, 0, 0.08, 1.8, 0.14, BRASS, { material = "Metal" })
			spec.cyl("Tank", "y", side * 4.55, 3.0, -1.2, 3.6, 0.9, CORAL, { material = "Metal" })
			spec.cyl("Valve", "y", side * 4.55, 5.0, -1.2, 0.3, 0.5, BRASS, { material = "Metal" })
		end
		for i = 0, 7 do
			spec.ball("Rivet", -3.5 + i, 0.75, 2.55, 0.28, BRASS, { material = "Metal" })
		end
		for _, y in { 5.3, 6.9 } do
			spec.ball("Rivet", 3.85, y, 2.5, 0.28, BRASS, { material = "Metal" })
		end
	end,
	interior = function(spec)
		for i, b in { { -3.2, 5.3, 0.3 }, { -3.3, 8.0, 0.45 }, { -1.75, 7.6, 0.24 }, { -0.05, 5.6, 0.3 }, { 1.45, 7.9, 0.4 }, { 1.5, 9.9, 0.26 }, { -1.8, 10.1, 0.34 }, { -0.1, 9.8, 0.2 } } do
			spec.ball("Bubble", b[1], b[2], if i % 2 == 0 then -0.9 else 1.3, b[3], AQUA, { material = "Glass", transparency = 0.45, collide = false })
		end
		for i, x in { -3.3, -1.75, -0.05, 1.45 } do
			local h = if i % 2 == 0 then 2.6 else 1.7
			spec.box("Kelp", x, 4 + h / 2, -1.5, 0.2, h, 0.1, { 60, 170, 120 }, { rot = { 0, 0, if i % 2 == 0 then 8 else -8 }, collide = false })
		end
	end,
})
