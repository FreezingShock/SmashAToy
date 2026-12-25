-- Legendary, "Golden Vault": a treasury machine. Marble columns, a vault wheel and a crown;
-- inside, treasure chests on red velvet with coin piles.
local Kit = require(script.Parent.Parent.VendingKit)

local BLACK = { 46, 34, 28 }
local GOLD = { 255, 170, 0 }
local BRIGHT = { 255, 214, 90 }
local MARBLE = { 240, 234, 220 }
local VELVET = { 130, 24, 44 }

local metal = { material = "Metal" }

return Kit.build({
	title = "GOLDEN VAULT",
	body = BLACK,
	trim = GOLD,
	trimMaterial = "Metal",
	accent = BRIGHT,
	liner = VELVET,
	shelf = { color = GOLD, material = "Metal" },
	item = function(spec, x, y, z, i)
		spec.box("Chest", x, y + 0.32, z, 1.15, 0.64, 0.8, { 120, 76, 44 }, { material = "Wood" })
		spec.cyl("ChestLid", "x", x, y + 0.64, z, 1.15, 0.8, { 140, 90, 52 }, { material = "Wood" })
		for _, dx in { -0.42, 0.42 } do
			spec.box("ChestBand", x + dx, y + 0.5, z, 0.14, 1.04, 0.86, GOLD, metal)
		end
		spec.box("ChestLock", x, y + 0.55, z + 0.45, 0.24, 0.3, 0.08, BRIGHT, { material = if i % 2 == 0 then "Neon" else "Metal" })
	end,
	crown = function(spec)
		spec.box("CrownBand", 0, 13.3, 0.1, 4.2, 0.8, 2.6, GOLD, metal)
		for i, x in { -1.8, -0.9, 0, 0.9, 1.8 } do
			local h = if i % 2 == 1 then 1.5 else 0.9
			spec.box("CrownPoint", x, 13.7 + h / 2, 1.2, 0.45, h, 0.3, GOLD, metal)
			spec.ball("CrownJewel", x, 13.7 + h + 0.25, 1.2, 0.5, if i % 2 == 1 then { 255, 60, 80 } else { 85, 170, 255 }, { material = "Neon" })
		end
		spec.ball("CrownStone", 0, 13.3, 1.45, 0.7, { 255, 60, 80 }, { material = "Neon", light = 8 })
	end,
	exterior = function(spec)
		for _, side in { -1, 1 } do
			local x = side * 4.6
			spec.box("Plinth", x, 0.35, 1.9, 1.2, 0.7, 1.2, GOLD, metal)
			spec.cyl("Column", "y", x, 6.5, 1.9, 11.6, 0.8, MARBLE, { material = "Marble" })
			spec.box("Capital", x, 12.55, 1.9, 1.2, 0.5, 1.2, GOLD, metal)
			spec.ball("Lamp", x, 13.25, 1.9, 0.9, BRIGHT, { material = "Neon", light = 10, collide = false })
		end
		-- vault wheel on the left wall
		spec.cyl("VaultDisc", "x", -4.1, 7.4, -0.3, 0.2, 2.6, GOLD, metal)
		spec.cyl("VaultHub", "x", -4.3, 7.4, -0.3, 0.3, 0.8, BRIGHT, metal)
		for i = 0, 2 do
			spec.box("VaultSpoke", -4.35, 7.4, -0.3, 0.12, 2.2, 0.18, BRIGHT, { material = "Metal", rot = { i * 60, 0, 0 } })
		end
		spec.box("Carpet", -0.9, 0.06, 3.25, 4.2, 0.1, 1.5, VELVET, { material = "Fabric", collide = false })
	end,
	interior = function(spec)
		for i = 0, 8 do
			local x = -3.35 + i * 0.6
			spec.cyl("Coin", "y", x, 4.1 + (i % 3) * 0.08, 1.75 - (i % 2) * 0.3, 0.12, 0.45, BRIGHT, metal)
		end
		spec.ball("VaultGem", -0.9, 10.25, -1.7, 0.6, { 120, 255, 230 }, { material = "Neon" })
		for i = -3, 3 do
			spec.box("Sunburst", -0.9 + i * 0.75, 10.3 - math.abs(i) * 0.12, -1.96, 0.18, 0.7, 0.06, GOLD, { material = "Metal", rot = { 0, 0, -i * 16 } })
		end
	end,
})
