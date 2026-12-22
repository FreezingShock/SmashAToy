-- Mythic, "Dream Claw": a candy fairground. A cotton candy cloud, then a striped tent with lollipop
-- lamps, then a turning carousel with ponies under a rainbow.
local Kit = require(script.Parent.Parent.Kit)

local WHITE, GOLD, DARK = Kit.White, Kit.Gold, Kit.Dark
local PINK, ROSE, HOT = { 255, 176, 220 }, { 255, 110, 180 }, { 214, 32, 138 }
local MINT, SKY, LEMON, LILAC = { 150, 246, 214 }, { 150, 220, 255 }, { 255, 238, 130 }, { 190, 146, 255 }
local METAL, NEON = { material = "Metal" }, { material = "Neon" }

local DREAM = {
	"vvvvvvvvvvvvvvv",
	"vvvvrrrrrrrvvvv",
	"vvrrooooooorrvv",
	"vrooyyyyyyyoorv",
	"vroyygggggyyorv",
	"royygbbbbbgyyor",
	"royygbvvvbgyyor",
	"royygbvvvbgyyor",
	"wwyygbvvvbgyyww",
	"wwwwwbvvvbwwwww",
	"wwwwwwvvvwwwwww",
}
local HEART = {
	".##.##.",
	"#######",
	"#######",
	".#####.",
	"..###..",
	"...#...",
}

local function lollipop(k: any, x: number, y: number, z: number, high: number, size: number, a: any, b: any)
	k.cyl("LolliStick", "y", x, y + high / 2, z, high, 0.4, WHITE)
	local top = y + high + size * 0.4
	local roll = Kit.roll(x, top, 70)
	k.cyl("Lolli", "z", x, top, z, 0.6, size, a)
	for i = 0, 1 do
		k.box("LolliSwirl", x, top, z, size * 0.86, size * 0.2, 0.7, b, { rot = { 0, 0, i * 90 }, anim = roll })
	end
	k.cyl("LolliDot", "z", x, top, z, 0.8, size * 0.36, LEMON, NEON)
end

local function pony(k: any, x: number, y: number, z: number, facing: number, color: any, mane: any, anim: any)
	-- facing: +1 looks along +X, -1 along -X
	k.box("Pony", x, y, z, 1.5, 0.8, 0.7, color, { anim = anim })
	k.box("Pony", x + facing * 0.8, y + 0.7, z, 0.6, 1, 0.6, color, { anim = anim })
	k.box("Pony", x + facing * 1.15, y + 0.9, z, 0.6, 0.46, 0.5, color, { anim = anim })
	k.box("Mane", x + facing * 0.45, y + 0.85, z, 0.3, 1.0, 0.4, mane, { anim = anim })
	k.box("PonyTail", x - facing * 0.95, y + 0.1, z, 0.4, 0.8, 0.36, mane, { anim = anim })
	k.box("PonyHorn", x + facing * 0.9, y + 1.45, z, 0.18, 0.6, 0.18, GOLD, { material = "Neon", anim = anim })
	for _, dx in { -0.5, 0.5 } do
		k.box("PonyLeg", x + dx, y - 0.65, z, 0.3, 0.6, 0.5, color, { anim = anim })
	end
end

return function(k: any, s: number)
	Kit.cabinet(k, { button = { 255, 70, 150 }, back = LILAC })
	Kit.emblem(k, HEART, PINK)
	local rainbow = { r = { 255, 104, 130 }, o = { 255, 172, 92 }, y = { 255, 236, 120 }, g = { 140, 236, 150 }, b = { 120, 196, 255 }, v = { 172, 118, 236 }, w = WHITE }
	k.pixels("Dream", 0, 4.2, -3.82, 0.755, 0.08, DREAM, rainbow)
	-- candy stripes on the sides, icing over the roof edge
	k.sides(function(side)
		for i = 0, 6 do
			k.box("Candy", side * 6.04, 2, -3.3 + i * 1.1, 0.18, 2.8, 0.6, if i % 2 == 0 then WHITE else PINK)
		end
	end)
	for i = -4, 4 do
		k.box("Icing", i * 1.36, 16.2, 4.15, 1.3, 0.46 + (i % 2) * 0.22, 0.5, WHITE)
	end

	if s == 1 then
		local bob = Kit.bob(0.2, 1.3)
		for i, c in { { 0, 17.4, 2.4 }, { -1.5, 17.1, 1.9 }, { 1.5, 17.1, 1.9 }, { 0.5, 18.3, 1.7 }, { -0.7, 18.1, 1.5 } } do
			k.ball("Floss", c[1], c[2], 0, c[3], if i % 2 == 0 then PINK else ROSE, { anim = bob })
		end
		k.pixels("Heart", 0, 16.9, 1.2, 0.2, 0.5, HEART, { ["#"] = { HOT, NEON } }, { anim = bob })
		return
	end

	-- lollipop lamps
	k.sides(function(side)
		lollipop(k, side * 7.2, 0.3, 2.6, if s == 2 then 7.4 else 9.4, if s == 2 then 2.4 else 2.9, if side < 0 then ROSE else SKY, WHITE)
		k.cyl("Gumdrop", "y", side * 7.2, 0.7, 2.6, 0.9, 1.6, if side < 0 then MINT else LEMON)
	end)

	if s == 2 then
		-- a striped tent roof
		for i, size in { 11, 8.6, 6, 3.4 } do
			for j = -2, 2 do
				k.box("Tent", j * size / 5, 16.5 + i * 0.62, 0, size / 5, 0.64, size * 0.62, if (j % 2 == 0) == (i > 0) then ROSE else WHITE)
			end
		end
		k.cyl("TentPole", "y", 0, 19.8, 0, 1.4, 0.3, GOLD, METAL)
		k.pixels("Heart", 0, 20.1, 0, 0.3, 0.6, HEART, { ["#"] = { { 255, 60, 140 }, NEON } }, { anim = Kit.spin(0, 0, 60) })
		for _, x in { -4.4, 4.4 } do
			k.box("Flag", x + 0.5, 18.2, 0, 1, 0.6, 0.1, if x < 0 then MINT else LEMON, { anim = Kit.sway(x, 18.2, 10, 3) })
			k.cyl("FlagPole", "y", x, 17.8, 0, 1.8, 0.16, WHITE)
		end
		return
	end

	-- the carousel on the roof
	local turn = Kit.spin(0, 0, 30)
	k.cyl("Ring", "y", 0, 16.5, 0, 0.5, 8, WHITE)
	k.cyl("RingGlow", "y", 0, 16.7, 0, 0.2, 8.14, { 255, 96, 255 }, NEON)
	k.cyl("Deck2", "y", 0, 16.85, 0, 0.16, 7.7, ROSE)
	k.cyl("Mast", "y", 0, 18.5, 0, 3.2, 1.3, GOLD, METAL)
	local coats = { { WHITE, ROSE }, { SKY, LILAC }, { LEMON, MINT }, { PINK, SKY } }
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		local x, z = math.cos(a) * 2.75, math.sin(a) * 2.75
		local ride = Kit.spin(0, 0, 30, 0.3)
		ride.phase = i / 4
		k.cyl("PonyPole", "y", x, 18.5, z, 3, 0.18, GOLD, { material = "Metal", anim = turn })
		pony(k, x, 18.2, z, if z > 0 then 1 else -1, coats[i + 1][1], coats[i + 1][2], ride)
	end
	for i, size in { 7.8, 5.8, 3.8, 1.8 } do
		k.cyl("Canopy", "y", 0, 20.0 + i * 0.38, 0, 0.4, size, if i % 2 == 1 then ROSE else WHITE)
	end
	for i = 0, 11 do
		local a = i * math.pi / 6
		k.box("Scallop", math.cos(a) * 3.7, 20.1, math.sin(a) * 3.7, 0.3, 0.6, 1.9, if i % 2 == 0 then WHITE else LEMON, { rot = { 0, -math.deg(a), 0 }, anim = turn })
	end
	k.ball("Finial", 0, 21.9, 0, 0.8, LEMON, NEON)
	-- clouds and candy canes at the ground
	k.sides(function(side)
		for i, c in { { 7.4, 1.0, 0, 1.9 }, { 8.4, 0.9, 0.7, 1.5 }, { 7.9, 1.6, -0.6, 1.5 } } do
			k.ball("Cloud", side * c[1], c[2], c[3], c[4], if i == 2 then { 226, 240, 255 } else WHITE)
		end
		for i = 0, 6 do
			k.box("Cane", side * 6.7, 1.5 + i * 1.5, -1.6, 0.8, 1.5, 0.8, if i % 2 == 0 then WHITE else { 255, 60, 110 })
		end
		k.box("Cane", side * 7.2, 12.4, -1.6, 1.8, 0.8, 0.8, { 255, 60, 110 })
		k.box("Cane", side * 7.95, 11.7, -1.6, 0.8, 0.9, 0.8, WHITE)
		k.pixels("SideHeart", side * 7.3, 5.2, -0.4, 0.24, 0.4, HEART, { ["#"] = { { 255, 96, 255 }, NEON } }, { anim = Kit.bob(0.4, 1.6, side / 4) })
	end)
end
