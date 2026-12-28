-- Mythic, "Dream Claw": a candy unicorn. A round head with a swirled horn, then a cotton candy
-- mane, hooves and lollipops, then a whole rainbow mane, circling hearts and candy canes.
local Face = require(script.Parent.Parent.Face)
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

	-- the unicorn
	local wide, high = ({ 7.4, 9.4, 9.8 })[s], ({ 3.3, 4.0, 4.0 })[s]
	local top = 16.28 + high
	k.span("Head", -wide / 2, wide / 2, 16.5, top - 0.5, -2.6, Face.Front, WHITE)
	k.span("HeadTop", -wide / 2 + 0.9, wide / 2 - 0.9, top - 0.5, top, -2, Face.Front - 0.4, WHITE)
	k.span("Muzzle", -wide / 2 + 0.6, wide / 2 - 0.6, 16.28, 16.85, -2.4, Face.Front + 0.3, PINK)
	local w, h = ({ 1.9, 2.3, 2.4 })[s], ({ 2.2, 2.7, 2.8 })[s]
	local ex, ey = ({ 1.8, 2.35, 2.45 })[s], 16.95 + h / 2
	Face.eyes(k, { x = ex, y = ey, z = Face.Front, w = w, h = h, socket = LILAC, white = WHITE, ring = { 255, 90, 190 }, ringSize = w * 0.84, pw = w * 0.56, ph = w * 0.62, pupil = { 74, 20, 96 }, cross = 0.06, lid = PINK, joy = { 255, 60, 140 } })
	k.sides(function(side)
		for i = 0, 2 do
			k.box("Lashes", side * (ex + w / 2 + 0.36), ey + h / 2 - 0.1 - i * 0.42, Face.Front + 0.3, 0.7, 0.2, 0.3, { 74, 20, 96 }, { rot = { 0, 0, side * (44 - i * 20) } })
		end
		k.box("Cheek", side * (wide / 2 - 0.55), 17.1, Face.Front + 0.05, 0.9, 0.56, 0.3, ROSE)
		k.box("Nostril", side * 0.7, 16.62, Face.Front + 0.34, 0.34, 0.24, 0.1, ROSE)
		local flick = Kit.sway(side * (wide / 2 - 0.9), top, 4, 1.7, nil, side / 5)
		k.box("EarOut", side * (wide / 2 - 1), top + 0.5, 0.8, 1.3, 1.3, 0.9, WHITE, { rot = { 0, 0, side * -14 }, anim = flick })
		k.box("EarIn", side * (wide / 2 - 1), top + 0.45, 1.24, 0.7, 0.8, 0.2, ROSE, { rot = { 0, 0, side * -14 }, anim = flick })
	end)
	-- the horn, in turns of gold and pink
	for i = 0, 3 do
		k.box("Horn", 0, top + 0.3 + i * 0.6, 1.2, 1.1 - i * 0.24, 0.62, 1.1 - i * 0.24, if i % 2 == 0 then GOLD else LEMON, { material = "Neon", rot = { 0, i * 22, 0 } })
	end
	Face.teeth(k, { gum = ROSE, color = WHITE, top = { { 0.6, 1.08, 0.8 }, { 1.8, 1.08, 0.6 }, { 3.0, 1.08, 0.6 }, { 4.2, 1.08, 0.6 } }, low = if s > 1 then { { 0.6, 1, 0.4 }, { 1.74, 1, 0.4 } } else nil })
	-- cotton candy mane: a tuft, then both sides of the head
	local floss = { ROSE, PINK, LILAC, SKY, MINT, LEMON }
	k.ball("Floss", -0.9, top + 0.2, 0.2, 1.5, ROSE)
	k.ball("Floss", 0.9, top + 0.2, 0, 1.4, LILAC)
	if s == 1 then
		return
	end
	k.sides(function(side)
		for i = 0, if s == 2 then 3 else 5 do
			local f = i / 5
			k.ball("Floss", side * (wide / 2 - 0.7 + math.sin(f * 2.4) * 1.5), top + 0.5 - i * 0.82, -0.7 - (i % 2) * 0.5, 2.0 - f * 0.3, floss[(if s == 2 then i % 2 * 2 else i) + 1], { anim = Kit.bob(0.1, 1.6, i / 6) })
		end
	end)
	Face.arms(k, { arm = WHITE, joint = PINK, hand = ROSE, nail = WHITE })
	-- lollipops
	k.sides(function(side)
		lollipop(k, side * 7.5, 0.3, -1.4, if s == 2 then 8.8 else 10.4, if s == 2 then 2.4 else 2.9, if side < 0 then ROSE else SKY, WHITE)
		k.cyl("Gumdrop", "y", side * 7.5, 0.7, -1.4, 0.9, 1.6, if side < 0 then MINT else LEMON)
	end)
	if s == 2 then
		return
	end

	-- hearts circle the horn
	for i = 0, 3 do
		local orbit = Kit.spin(0, 0.6, 46, 0.25)
		orbit.phase = i / 4
		local a = i * math.pi / 2
		k.pixels("Heart", math.cos(a) * 3.2, top + 1.3, 0.6 + math.sin(a) * 3.2, 0.16, 0.36, HEART, { ["#"] = { if i % 2 == 0 then { 255, 60, 140 } else { 255, 96, 255 }, NEON } }, { anim = orbit })
	end
	-- clouds and candy canes at the ground
	k.sides(function(side)
		for i, c in { { 7.6, 1.0, 1.8, 1.9 }, { 8.5, 0.9, 2.6, 1.5 }, { 8.2, 1.5, 0.9, 1.4 } } do
			k.ball("Cloud", side * c[1], c[2], c[3], c[4], if i == 2 then { 226, 240, 255 } else WHITE)
		end
		for i = 0, 3 do
			k.box("Cane", side * 8.6, 0.9 + i * 1.0, 0.2, 0.6, 1.0, 0.6, if i % 2 == 0 then WHITE else { 255, 60, 110 })
		end
		k.box("Cane", side * 8.2, 4.7, 0.2, 1.4, 0.6, 0.6, { 255, 60, 110 })
	end)
end
