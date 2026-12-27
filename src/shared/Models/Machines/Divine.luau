-- Divine, "Sky Shrine": a marble temple machine on clouds. Wings and a halo outside;
-- inside, star relics hover above white pedestals in a shaft of light.
local Kit = require(script.Parent.Parent.VendingKit)

local MARBLE = { 244, 247, 252 }
local GOLD = { 255, 206, 100 }
local AQUA = { 85, 255, 255 }
local SKY = { 34, 96, 140 }
local CLOUD = { 232, 242, 255 }

local metal = { material = "Metal" }

return Kit.build({
	title = "SKY SHRINE",
	body = MARBLE,
	bodyMaterial = "Marble",
	trim = GOLD,
	trimMaterial = "Metal",
	accent = AQUA,
	liner = SKY,
	shelf = { color = AQUA, material = "Glass", transparency = 0.6 },
	item = function(spec, x, y, z, i)
		spec.cyl("Pedestal", "y", x, y + 0.1, z, 0.2, 0.9, GOLD, metal)
		spec.cyl("PedestalTop", "y", x, y + 0.28, z, 0.16, 0.7, MARBLE, { material = "Marble" })
		local cy = y + 1.0 + (i % 2) * 0.12
		spec.box("Relic", x, cy, z, 0.55, 0.55, 0.55, AQUA, { material = "Neon", rot = { 45, 0, 45 } })
		spec.box("RelicRay", x, cy, z, 0.12, 1.05, 0.12, MARBLE, { material = "Neon", collide = false })
		spec.box("RelicRay", x, cy, z, 1.05, 0.12, 0.12, MARBLE, { material = "Neon", collide = false })
	end,
	crown = function(spec)
		spec.box("Frieze", 0, 13.15, 0.1, 7.4, 0.5, 4.2, MARBLE, { material = "Marble" })
		for _, side in { -1, 1 } do
			spec.bar("Pediment", side * 3.7, 13.4, 0, 14.9, 2.0, 0.35, GOLD, metal)
		end
		spec.cyl("Sun", "z", 0, 14.0, 2.0, 0.2, 0.9, AQUA, { material = "Neon" })
		for i = 0, 19 do
			local a = i / 20 * 2 * math.pi
			spec.box("Halo", math.cos(a) * 2.2, 17.0 + math.sin(a) * 0.35, math.sin(a) * 2.2, 0.75, 0.24, 0.24, GOLD, { material = "Neon", rot = { 0, 90 - math.deg(a), 0 }, collide = false })
		end
		spec.ball("HaloStar", 0, 17.0, 0, 0.7, AQUA, { material = "Neon", light = 16, collide = false })
	end,
	exterior = function(spec)
		for _, side in { -1, 1 } do
			for i = 0, 4 do -- layered wing feathers, longest on top
				local length = 2.3 - i * 0.25
				local angle = 52 - i * 16
				local rad = math.rad(angle)
				spec.box("Feather", side * (4.15 + math.cos(rad) * length / 2), 9.6 - i * 0.55 + math.sin(rad) * length / 2, -1.2 - i * 0.06, length, 0.55, 0.18, if i % 2 == 0 then MARBLE else CLOUD, { rot = { 0, 0, side * angle }, collide = false })
			end
			spec.ball("WingJoint", side * 4.25, 9.4, -1.2, 0.8, GOLD, metal)
			spec.cyl("Pillar", "y", side * 4.35, 3.2, 2.2, 5.4, 0.6, MARBLE, { material = "Marble" })
			spec.ball("PillarOrb", side * 4.35, 6.2, 2.2, 0.7, AQUA, { material = "Neon", collide = false })
		end
		for i, c in { { -4.2, 2.2, 1.9 }, { -2.8, 3.0, 1.4 }, { 2.9, 3.0, 1.5 }, { 4.3, 2.0, 1.8 }, { -4.7, -1.4, 1.6 }, { 4.6, -1.5, 1.7 }, { 1.4, 3.3, 1.0 } } do
			spec.ball("Cloud", c[1], c[3] / 2 - 0.25 + (i % 2) * 0.1, c[2], c[3], CLOUD, Kit.pass)
		end
	end,
	interior = function(spec)
		for _, x in { -2.6, -0.9, 0.8 } do
			spec.box("LightShaft", x, 7.3, -1.9, 0.5, 6.6, 0.06, CLOUD, { material = "Neon", transparency = 0.7 })
		end
		spec.ball("InnerStar", -0.9, 10.25, -0.2, 0.55, MARBLE, { material = "Neon", light = 8, collide = false })
	end,
})
