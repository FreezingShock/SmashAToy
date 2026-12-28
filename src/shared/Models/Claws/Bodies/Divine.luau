-- Divine, "Sky Claw": a spirit made of cloud. A puff with a halo, then golden rays, a gem on its
-- brow and cloud hands, then turning rings, great wings and the clouds it stands on.
local Face = require(script.Parent.Parent.Face)
local Kit = require(script.Parent.Parent.Kit)

local WHITE, GOLD = Kit.White, Kit.Gold
local SHADE, SKY = { 204, 222, 250 }, { 104, 190, 255 }
local CYAN, SUN, CREAM = { 130, 255, 255 }, { 255, 226, 110 }, { 255, 246, 214 }
local METAL = { material = "Metal" }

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

	-- the spirit: a face in front, puffs of cloud around it
	local wide, high = ({ 6.6, 8.6, 9 })[s], ({ 3.1, 3.7, 3.7 })[s]
	local top = 16.28 + high
	k.span("Head", -wide / 2, wide / 2, 16.28, top - 0.4, -2, Face.Front, WHITE)
	k.span("HeadTop", -wide / 2 + 0.8, wide / 2 - 0.8, top - 0.4, top, -1.6, Face.Front - 0.4, WHITE)
	local size = ({ 2.0, 2.5, 2.6 })[s]
	Face.eyes(k, { x = ({ 1.6, 2.1, 2.2 })[s], y = 16.75 + size / 2 + 0.2, z = Face.Front, w = size, h = size, disc = true, socket = GOLD, white = { 24, 84, 190 }, ring = CYAN, ringSize = size * 0.66, pw = size * 0.4, ph = size * 0.4, pupil = WHITE, cross = 0.1, lid = { 226, 240, 255 }, joy = SUN })
	k.sides(function(side)
		k.box("Cheek", side * (wide / 2 - 0.5), 16.9, Face.Front + 0.05, 0.8, 0.4, 0.3, { 255, 196, 220 })
		for i, c in { { 0.1, 17.2, 2.2 }, { 0.3, 18.5, 2.0 }, { -1.0, top, 2.0 }, { -2.5, top + 0.3, 1.9 } } do
			if s > 1 or i ~= 2 then
				k.ball("Puff", side * (wide / 2 + c[1]), c[2], 0.4 - (i % 2) * 0.6, c[3], if i % 2 == 0 then SHADE else WHITE, { anim = Kit.bob(0.08, 1.2, i / 4) })
			end
		end
	end)
	Face.teeth(k, { gum = SKY, color = WHITE, top = { { 0, 1, 0.6 }, { 1.2, 1, 0.8 }, { 2.4, 1, 0.6 }, { 3.6, 1, 0.8 }, { 4.8, 0.9, 0.6 } }, low = if s > 1 then { { 0.7, 0.9, 0.4 }, { 1.9, 0.9, 0.4 } } else nil })
	if s == 1 then
		halo(k, top + 1.9, 1.5, 10, 0.34, SUN, { material = "Neon", anim = Kit.spin(0, 0, 40, 0.2) })
		return
	end

	-- golden rays behind the head, a gem on the brow
	local rays = if s == 2 then 7 else 9
	for i = 0, rays - 1 do
		local a = math.pi * (0.08 + 0.84 * i / (rays - 1))
		local long = if i % 2 == 0 then 2.6 else 1.8
		local r = 4.6 + long / 2 * 0.5
		k.box("Ray", math.cos(a) * (r + 0.9), math.min(17.4 + math.sin(a) * r, 22.6), -1.9, long, 0.6, 0.5, if i % 2 == 0 then GOLD else SUN, { material = if i % 2 == 0 then "Metal" else "Neon", rot = { 0, 0, math.deg(a) } })
	end
	k.box("BrowGem", 0, top - 0.7, Face.Front + 0.1, 0.9, 0.9, 0.4, CYAN, { material = "Neon", rot = { 0, 0, 45 } })
	k.box("BrowGold", 0, top - 0.7, Face.Front + 0.02, 1.25, 1.25, 0.3, GOLD, { material = "Metal", rot = { 0, 0, 45 } })
	Face.arms(k, { arm = WHITE, joint = GOLD, hand = WHITE, wide = 1.3 })
	if s == 2 then
		k.sides(function(side)
			k.ball("FootCloud", side * 7.8, 0.9, 1.6, 1.8, WHITE)
			k.ball("FootCloud", side * 8.5, 0.8, 0.8, 1.4, SHADE)
		end)
		halo(k, top + 1.7, 1.9, 12, 0.36, SUN, { material = "Neon", anim = Kit.spin(0, 0, 40, 0.2) })
		return
	end

	-- turning rings over its head
	halo(k, top + 1.3, 3.3, 16, 0.34, GOLD, { material = "Metal", anim = Kit.spin(0, 0, 34) })
	halo(k, top + 2.0, 2.3, 12, 0.34, SUN, { material = "Neon", anim = Kit.spin(0, 0, -44, 0.2) })
	k.box("Star", 0, top + 2.1, 0, 1, 1, 1, CREAM, { material = "Neon", rot = { 45, 0, 45 }, anim = Kit.spin(0, 0, 55, 0.2), light = 16 })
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
		-- clouds hold it all up
		for i, c in { { 7.7, 0.9, 3.2, 1.7 }, { 8.4, 1.0, 2.2, 1.6 }, { 8.3, 0.9, 1.0, 1.5 }, { 7.6, 1.2, 0.2, 1.7 } } do
			k.ball("Cloud", side * c[1], c[2], c[3], c[4], if i % 2 == 0 then SHADE else WHITE)
		end
	end)
end
