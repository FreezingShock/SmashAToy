-- Divine, "Sky Claw": a temple above the clouds. A halo, then marble columns and a sun disc, then
-- turning rings around a star, great wings and floating stairs of cloud.
local Kit = require(script.Parent.Parent.Kit)

local WHITE, GOLD = Kit.White, Kit.Gold
local MARBLE, SHADE, SKY = { 244, 248, 255 }, { 204, 222, 250 }, { 104, 190, 255 }
local CYAN, SUN, CREAM = { 130, 255, 255 }, { 255, 226, 110 }, { 255, 246, 214 }
local METAL, NEON, STONE = { material = "Metal" }, { material = "Neon" }, { material = "Marble" }

local HEAVEN = {
	"bbbbbbbyyybbbbb",
	"bbybbbyyyyybbyb",
	"bbbybbyyyyybybb",
	"bbbbbbyyyyybbbb",
	"byybbbbyyybbyyb",
	"bbbbbbbbbbbbbbb",
	"bbbbwwbbbbbbbbb",
	"bbbwwwwbbbwwbbb",
	"wwbbssssbwwwwbw",
	"wwwwwwwwwwwwwww",
	"sswwwwsswwwwwss",
}

local function column(k: any, x: number, z: number, high: number)
	k.box("ColumnFoot", x, 0.7, z, 1.9, 0.6, 1.9, GOLD, METAL)
	k.cyl("Column", "y", x, 1 + high / 2, z, high, 1.3, MARBLE, STONE)
	for i = -1, 1, 2 do
		k.box("Flute", x + i * 0.3, 1 + high / 2, z + 0.58, 0.16, high, 0.16, SHADE)
	end
	k.box("ColumnHead", x, 1.3 + high, z, 1.9, 0.6, 1.9, GOLD, METAL)
	k.box("ColumnHead", x, 1.7 + high, z, 2.3, 0.3, 2.3, MARBLE)
end

local function halo(k: any, y: number, radius: number, count: number, thick: number, color: any, extra: any)
	for i = 0, count - 1 do
		local a = i / count * math.pi * 2
		k.box("Halo", math.cos(a) * radius, y, math.sin(a) * radius, thick, thick, 2 * math.pi * radius / count * 1.06, color,
			Kit.with(extra, { rot = { 0, -math.deg(a), 0 } }))
	end
end

return function(k: any, s: number)
	Kit.cabinet(k, { button = SUN, wall = "Marble" })
	Kit.emblem(k, { "#..#..#", ".#.#.#.", "..###..", "#######", "..###..", ".#.#.#.", "#..#..#" }, GOLD)
	k.pixels("Heaven", 0, 4.2, -3.82, 0.755, 0.08, HEAVEN, { b = SKY, y = { SUN, { material = "Neon", transparency = 0.1 } }, w = WHITE, s = SHADE })
	-- gold key pattern on the sides
	k.sides(function(side)
		for i = 0, 3 do
			k.box("Key", side * 6.04, 2.6, -2.7 + i * 1.8, 0.16, 0.3, 1.2, GOLD, METAL)
			k.box("Key", side * 6.04, 1.4, -2.7 + i * 1.8, 0.16, 0.3, 1.2, GOLD, METAL)
			k.box("Key", side * 6.04, 2, -3.2 + i * 1.8, 0.16, 1.4, 0.3, GOLD, METAL)
		end
	end)

	if s == 1 then
		-- a cloud with a halo
		for i, c in { { 0, 17.2, 2.2 }, { -1.5, 16.9, 1.7 }, { 1.5, 16.9, 1.7 } } do
			k.ball("Cloud", c[1], c[2], 0, c[3], if i == 1 then WHITE else SHADE)
		end
		halo(k, 19.1, 1.3, 10, 0.3, SUN, { material = "Neon", anim = Kit.spin(0, 0, 40, 0.2) })
		return
	end

	-- a temple front: columns and a stepped roof
	k.sides(function(side)
		column(k, side * 7.15, 2.7, if s == 2 then 11 else 13.4)
	end)

	if s == 2 then
		for i, w in { 11.6, 9, 6.4, 3.8 } do
			k.box("Pediment", 0, 16.2 + i * 0.42, 0, w, 0.44, 7.4 - i * 0.6, if i % 2 == 0 then SHADE else MARBLE, STONE)
		end
		-- a sun disc turns above it
		local roll = Kit.roll(0, 19.9, 30)
		k.cyl("SunDisc", "z", 0, 19.9, 0, 0.6, 2.2, SUN, NEON)
		for i = 0, 7 do
			local a = i * math.pi / 4
			k.box("Ray", math.cos(a) * 1.75, 19.9 + math.sin(a) * 1.75, 0, 0.9, 0.34, 0.4, GOLD, { material = "Metal", rot = { 0, 0, math.deg(a) }, anim = roll })
		end
		k.sides(function(side)
			for i = 0, 2 do
				k.box("Feather", side * (2.6 + i * 0.35), 18.5 + i * 0.55, 0, 2.2 + i * 0.5, 0.44, 0.5, if i % 2 == 0 then WHITE else SHADE,
					{ rot = { 0, 0, side * (12 + i * 9) }, anim = Kit.sway(side * 1.4, 18.6, side * 6, 1.5) })
			end
			k.ball("FootCloud", side * 7.4, 0.9, 4.0, 1.4, WHITE)
			k.ball("FootCloud", side * 8.1, 0.8, 3.4, 1.1, SHADE)
		end)
		return
	end

	-- a star in turning rings
	k.box("Altar", 0, 16.5, 0, 8, 0.5, 6, MARBLE, STONE)
	k.box("Altar", 0, 16.95, 0, 5.4, 0.44, 4.4, SHADE, STONE)
	local star = Kit.spin(0, 0, 55, 0.25)
	k.box("Star", 0, 19.4, 0, 1.5, 1.5, 1.5, CREAM, { material = "Neon", rot = { 45, 0, 45 }, anim = star, light = 16 })
	for _, d in { { 0, 1.5, 0 }, { 0, -1.5, 0 }, { 1.5, 0, 0 }, { -1.5, 0, 0 } } do
		k.box("StarPoint", d[1], 19.4 + d[2], d[3], 0.6 + math.abs(d[1]) * 0.6, 0.6 + math.abs(d[2]) * 0.6, 0.6, SUN, { material = "Neon", anim = star })
	end
	halo(k, 18.2, 3.1, 16, 0.36, GOLD, { material = "Metal", anim = Kit.spin(0, 0, 34) })
	halo(k, 19.4, 3.9, 16, 0.3, CYAN, { material = "Neon", anim = Kit.spin(0, 0, -24, 0.3) })
	halo(k, 20.8, 2.6, 12, 0.3, SUN, { material = "Neon", anim = Kit.spin(0, 0, 44) })
	-- great wings behind the machine
	k.sides(function(side)
		local beat = Kit.sway(side * 5.6, 13, side * 4, 1.3)
		for i = 0, 6 do
			local long = 4.6 - math.abs(i - 4) * 0.55
			k.box("Feather", side * (5.4 + long / 2), 9.4 + i * 1.35, -2.6 + (i % 2) * 0.16, long, 1.1, 0.44, if i % 2 == 0 then WHITE else SHADE,
				{ rot = { 0, 0, side * (-16 + i * 9) }, anim = beat })
		end
		for i = 0, 2 do
			k.box("FeatherTip", side * (9.0 - i * 0.2), 12.3 + i * 1.9, -2.45, 0.9, 0.5, 0.5, CYAN, { material = "Neon", rot = { 0, 0, side * (8 + i * 16) }, anim = beat })
		end
		-- fire bowls on the columns
		k.box("Bowl", side * 7.15, 15.5, 2.7, 1.6, 0.6, 1.6, GOLD, METAL)
		k.box("SkyFire", side * 7.15, 16.2, 2.7, 0.9, 1, 0.9, CYAN, { material = "Neon", rot = { 0, 45, 0 }, anim = Kit.bob(0.12, 5) })
		k.box("SkyFire", side * 7.15, 16.9, 2.7, 0.5, 0.8, 0.5, WHITE, { material = "Neon", rot = { 0, 45, 0 }, anim = Kit.bob(0.18, 6, 0.3) })
		-- clouds hold it all up
		for i, c in { { 7.3, 0.9, 4.2, 1.7 }, { 8.3, 1.0, 3.2, 1.6 }, { 8.3, 0.9, 1.4, 1.5 }, { 7.6, 1.2, 0.2, 1.7 }, { 6.6, 0.8, 4.6, 1.1 } } do
			k.ball("Cloud", side * c[1], c[2], c[3], c[4], if i % 2 == 0 then SHADE else WHITE)
		end
		k.box("Gem", side * 7.9, 5.4, 0.2, 0.7, 1.3, 0.7, CYAN, { material = "Neon", rot = { 0, 45, 0 }, anim = Kit.bob(0.5, 1.5, side / 4) })
	end)
end
