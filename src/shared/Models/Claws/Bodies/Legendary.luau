-- Legendary, "Dragon Claw": a dragon that keeps its gold in its mouth. Two horns and a glare, then
-- claws on the desk and smoke from its nose, then wings, a crown, a tail and a hoard.
local Face = require(script.Parent.Parent.Face)
local Kit = require(script.Parent.Parent.Kit)

local WHITE, DARK, GOLD = Kit.White, Kit.Dark, Kit.Gold
local RED, DEEP, SCALE = { 206, 44, 36 }, { 132, 24, 30 }, { 236, 84, 44 }
local EMBER, FLAME, RUBY = { 255, 128, 30 }, { 255, 214, 84 }, { 255, 40, 60 }
local STONE = { 84, 62, 78 }
local METAL = { material = "Metal" }
local HOT = { material = "Neon" }

local HOARD = {
	"rrrrrrrrrrrrrrr",
	"rtrrrtrrrtrrrtr",
	"rttrttrrrttrttr",
	"rtttttrrrtttttr",
	"rtwtwtrrrtwtwtr",
	"rtttttrrrtttttr",
	"rtttttrjrtttttr",
	"rttttgggggttttr",
	"rttgggjgggggttr",
	"rgggggggggjgggr",
	"gggjggggggggggg",
}
local CROWN = {
	"#..#..#",
	"##.#.##",
	"###o###",
	"#######",
}

local function coins(k: any, x: number, y: number, z: number, count: number)
	for i = 0, count - 1 do
		k.cyl("Coin", "y", x + (i % 3 - 1) * 0.16, y + 0.12 + i * 0.24, z + (i % 2) * 0.12, 0.22, 1, if i % 2 == 0 then GOLD else FLAME, METAL)
	end
end

local function fire(k: any, x: number, y: number, z: number, size: number)
	for i, layer in { { 1, EMBER }, { 0.7, FLAME }, { 0.4, WHITE } } do
		k.box("Fire", x, y + size * (0.3 + i * 0.32), z, size * layer[1], size * 0.8, size * layer[1], layer[2],
			{ material = "Neon", rot = { 0, 45, 0 }, anim = Kit.bob(size * 0.12, 5 + i, i / 3) })
	end
end

return function(k: any, s: number)
	Kit.cabinet(k)
	Kit.emblem(k, { "#..#..#", "#.###.#", "#######", "#o#o#o#", "#######" }, FLAME)
	k.pixels("Hoard", 0, 4.2, -3.82, 0.755, 0.08, HOARD, { r = DEEP, t = STONE, w = { FLAME, HOT }, g = { GOLD, METAL }, j = { RUBY, HOT } })
	-- scales down the sides
	k.sides(function(side)
		for row = 0, 2 do
			for i = 0, 3 - row % 2 do
				k.box("Scale", side * 6.04, 1.1 + row * 0.85, -2.7 + i * 1.8 + (row % 2) * 0.9, 0.2, 0.8, 1.5, if (row + i) % 2 == 0 then SCALE else GOLD)
			end
		end
	end)

	-- the dragon
	local wide, high = ({ 8, 10.6, 11.2 })[s], ({ 3.0, 3.8, 3.9 })[s]
	local top = 16.28 + high
	k.span("Head", -wide / 2, wide / 2, 16.28, top - 0.6, -2.8, Face.Front, RED)
	k.span("HeadTop", -wide / 2 + 0.8, wide / 2 - 0.8, top - 0.6, top, -2.4, Face.Front - 0.5, RED)
	k.span("Plate", -1.1, 1.1, 17.6, top + 0.16, -2, Face.Front + 0.14, SCALE)
	local size = ({ 1.6, 2.1, 2.2 })[s]
	local ex, ey = ({ 2.1, 2.9, 3.05 })[s], ({ 17.75, 18.2, 18.25 })[s]
	Face.eyes(k, { x = ex, y = ey, z = Face.Front, w = size * 1.36, h = size, tilt = 12, socket = DARK, white = FLAME, glowing = true, pw = size * 0.3, ph = size * 0.86, cross = 0.24, lid = DEEP, joy = { 235, 36, 28 } })
	k.sides(function(side)
		-- a heavy brow, a horn, a nostril
		k.box("Brow", side * ex, ey + size * 0.72, Face.Front + 0.3, size * 1.9, 0.6, 1.2, DEEP, { rot = { 0, 0, side * 14 } })
		local hx = side * (wide / 2 - 1.1)
		for i, h in { { 0, 0.5, 1.2, 1.2 }, { 0.35, 1.5, 1.0, 0.9 }, { 0.9, 2.3, 0.8, 0.6 } } do
			k.box("Horn", hx + side * h[1], top + h[2] - 0.1, -0.4, h[4], h[3], h[4], if i == 3 then WHITE else GOLD, { material = if i == 3 then nil else "Metal", rot = { 0, 0, side * -i * 9 } })
		end
		k.neon("Nostril", side * 0.72, 17.25, Face.Front + 1.02, 0.5, 0.36, 0.14, EMBER, { anim = Kit.blink(0, 0.6) })
	end)
	k.span("Snout", -1.7, 1.7, 16.5, 17.7, Face.Front - 0.4, Face.Front + 1, SCALE)
	Face.teeth(k, { gum = DEEP, color = WHITE, pointed = true, top = { { 0.55, 0.6, 0.7 }, { 1.6, 0.7, 0.9 }, { 2.9, 1.0, 1.7 }, { 4.4, 0.8, 1.1 } }, low = if s > 1 then { { 0.9, 0.6, 0.6 }, { 2.2, 0.8, 1.0 } } else nil })
	if s == 1 then
		return
	end

	Face.arms(k, { arm = RED, joint = SCALE, hand = RED, nail = GOLD, nailMaterial = "Metal", wide = 1.3 })
	k.sides(function(side)
		-- frills at the jaw
		for i = 0, 2 do
			k.box("Frill", side * (wide / 2 + 0.5 - i * 0.1), 17 + i * 0.8, 0.6 - i * 0.5, 1.6, 0.5, 0.5, if i % 2 == 0 then EMBER else GOLD, { rot = { 0, 0, side * (8 + i * 14) }, anim = Kit.sway(side * wide / 2, 17.6, 4, 1.5) })
		end
		-- smoke from the nose
		for i = 0, 1 do
			k.ball("Puff", side * (1.0 + i * 0.5), 17.7 + i * 0.7, Face.Front + 1.3, 0.5 + i * 0.2, { 255, 220, 190 }, { transparency = 0.35, collide = false, anim = Kit.bob(0.35, 1.8, i / 2 + side / 5) })
		end
		-- its gold on the ground
		k.box("Pile", side * 8.0, 0.8, 1.2, 1.9, 0.8, 2.6, GOLD, METAL)
		coins(k, side * 7.9, 1.2, 1.4, if side < 0 then 5 else 3)
		k.box("Jewel", side * 8.2, 1.5, 0.4, 0.7, 0.7, 0.7, if side < 0 then RUBY else { 60, 255, 150 }, { material = "Neon", rot = { 0, 45, 0 } })
	end)
	if s == 2 then
		return
	end

	-- a crown between the horns
	k.pixels("Crown", 0, top + 0.1, 0.4, 0.4, 1.4, CROWN, { ["#"] = { GOLD, METAL }, o = { RUBY, HOT } }, nil, { o = 1.7 })
	k.sides(function(side)
		-- wings spread behind the machine
		local flap = Kit.sway(side * 6, 14, side * 5, 1.6)
		k.box("WingArm", side * 7.6, 15.6, -2.6, 3.8, 0.7, 0.7, RED, { rot = { 0, 0, side * 40 }, anim = flap })
		k.box("WingArm", side * 9.0, 14.6, -2.6, 0.6, 4, 0.6, RED, { rot = { 0, 0, side * 10 }, anim = flap })
		for i, w in { { 6.7, 12.2, 1.1, 4.6 }, { 7.7, 12.6, 1.0, 5.2 }, { 8.6, 12.4, 0.8, 3.6 } } do
			k.box("WingSkin", side * w[1], w[2], -2.7, w[3], w[4], 0.24, if i % 2 == 0 then EMBER else { 255, 166, 60 }, { anim = flap })
		end
		coins(k, side * 8.5, 0.6, 3.6, 3)
	end)
	fire(k, -8.0, 2.4, 1.3, 1.1)
	-- the tail comes down the right side
	local tail = { { 7.0, 10.4, 1.1, 5.4 }, { 7.0, 6.2, 1.0, 3.4 }, { 7.4, 4.0, 1.6, 1.2 } }
	for i, a in tail do
		k.box("Tail", a[1], a[2], -2.4, a[3], a[4], 1.1, if i % 2 == 0 then SCALE else RED)
		k.box("Spine", a[1] + a[3] / 2 + 0.15, a[2], -2.4, 0.5, 0.6, 0.5, GOLD, METAL)
	end
	k.box("TailTip", 8.4, 4.4, -2.3, 1.4, 1.4, 0.5, GOLD, { material = "Metal", rot = { 0, 0, 45 }, anim = Kit.sway(7.4, 4, 12, 1.7) })
end
