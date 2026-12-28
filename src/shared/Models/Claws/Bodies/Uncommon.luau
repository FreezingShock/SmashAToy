-- Uncommon, "Sprout Claw": a hungry plant with thorns for teeth. A bud with two leaves, then a
-- mane of petals and vine arms, then branches in bloom, mushrooms and bees.
local Face = require(script.Parent.Parent.Face)
local Kit = require(script.Parent.Parent.Kit)

local WHITE, DARK = Kit.White, Kit.Dark
local LEAF, LIME, DEEP = { 72, 184, 70 }, { 160, 238, 84 }, { 30, 118, 62 }
local BARK, SOIL, SUN = { 126, 80, 46 }, { 92, 56, 34 }, { 255, 224, 84 }
local PINK, RED, SKY = { 255, 128, 184 }, { 232, 58, 58 }, { 118, 214, 255 }

local HILLS = {
	"sssssssssssssss",
	"ssssssssssyyyss",
	"sswwsssssyyyyys",
	"swwwwssssyyyyys",
	"ssssssssssyyyss",
	"sssssswwsssssss",
	"ssshhhswwwsssss",
	"shhhhhhhsssllll",
	"hhhhhhhhhllllll",
	"hhhhhhhllllllll",
	"dddddddddllllll",
}

local function flower(k: any, x: number, y: number, z: number, size: number, petal: any, phase: number)
	local sway = Kit.sway(x, y, 7, 1.6, nil, phase)
	k.box("Stem", x, y + size * 0.7, z, size * 0.2, size * 1.4, size * 0.2, DEEP, { anim = sway })
	k.box("Petal", x, y + size * 1.6, z, size * 1.3, size * 0.5, size * 0.4, petal, { anim = sway })
	k.box("Petal", x, y + size * 1.6, z, size * 0.5, size * 1.3, size * 0.42, petal, { anim = sway })
	k.box("Pollen", x, y + size * 1.6, z, size * 0.5, size * 0.5, size * 0.6, SUN, { material = "Neon", anim = sway })
end

local function mushroom(k: any, x: number, z: number, size: number)
	k.box("Stalk", x, 0.4 + size * 0.5, z, size * 0.6, size, size * 0.6, { 246, 232, 206 })
	k.box("CapBig", x, 0.4 + size * 1.25, z, size * 1.8, size * 0.6, size * 1.8, RED)
	k.box("CapTop", x, 0.4 + size * 1.7, z, size * 1.2, size * 0.4, size * 1.2, RED)
	for i = 0, 1 do
		k.box("Dot", x + (i - 0.5) * size * 0.8, 0.4 + size * (if i == 1 then 1.35 else 1.2), z + size * 0.9, size * 0.34, size * 0.3, 0.14, WHITE)
	end
end

return function(k: any, s: number)
	Kit.cabinet(k, { button = { 255, 128, 60 } })
	Kit.emblem(k, { "##...##", "###.###", ".#####.", "...#...", "...#...", ".#####." }, LIME)
	k.pixels("Hills", 0, 4.2, -3.82, 0.755, 0.08, HILLS, { s = SKY, w = WHITE, y = { SUN, { material = "Neon" } }, h = LEAF, l = LIME, d = DEEP })
	-- grass along the cabinet and a planter on each side
	for i = -5, 5 do
		k.box("Grass", i * 1.08, 3.62, 4.28, 0.62, 0.5 + (i % 2) * 0.24, 0.2, if i % 2 == 0 then LIME else LEAF)
	end
	k.sides(function(side)
		k.box("Vine", side * 6.02, 2, 0, 0.2, 0.4, 7, LEAF)
		for i = -1, 1 do
			k.box("VineLeaf", side * 6.1, 2 + (i % 2) * 0.5, i * 2.1, 0.24, 0.9, 0.9, if i == 0 then LIME else LEAF)
		end
	end)

	-- moss over the roof edge
	for i = -3, 3 do
		k.box("Moss", i * 1.75, 16.2, 4.15, 1.5, 0.5 + math.abs(i % 2) * 0.24, 0.5, if i % 2 == 0 then LEAF else LIME)
	end

	-- the plant: a round head out of steps, one eye bigger than the other
	local wide, high = ({ 7.4, 9.6, 10.6 })[s], ({ 3.4, 4.1, 4.4 })[s]
	local mid = 16.28 + high / 2
	k.span("Head", -wide / 2, wide / 2, 16.28, 16.28 + high * 0.8, -2.6, Face.Front, LEAF)
	k.span("HeadTop", -wide / 2 + 1, wide / 2 - 1, 16.28 + high * 0.8, 16.28 + high, -2, Face.Front - 0.3, LEAF)
	k.span("HeadSide", -wide / 2 - 0.5, wide / 2 + 0.5, 16.7, 16.28 + high * 0.62, -1.8, Face.Front - 0.6, DEEP)
	local size = ({ 2.2, 2.8, 3.0 })[s]
	Face.eyes(k, { x = ({ 1.65, 2.2, 2.4 })[s], y = mid + 0.1, z = Face.Front, w = size, h = size, disc = true, lefty = 0.78, socket = DEEP, white = { 255, 250, 220 },
		ring = { 255, 150, 50 }, ringSize = size * 0.64, pw = size * 0.38, ph = size * 0.38, lid = LIME, joy = PINK })
	k.sides(function(side)
		k.box("Cheek", side * (wide / 2 - 0.75), 16.95, Face.Front + 0.05, 0.9, 0.5, 0.3, PINK)
	end)
	Face.teeth(k, { gum = PINK, color = { 240, 255, 200 }, pointed = true, top = { { 0.6, 0.7, 0.8 }, { 1.9, 0.8, 1.2 }, { 3.2, 0.7, 0.8 }, { 4.5, 0.9, 1.3 } }, low = if s > 1 then { { 1.9, 0.8, 0.6 } } else nil })
	local top = 16.28 + high
	local sway = Kit.sway(0, top, 6, 1.4)
	k.box("Sprout", 0, top + 0.5, 0, 0.4, 1, 0.4, DEEP, { anim = sway })
	k.sides(function(side)
		k.box("SproutLeaf", side * 0.95, top + 1.15, 0, 1.8, 0.4, 1, if side < 0 then LIME else LEAF, { rot = { 0, 0, side * 24 }, anim = sway })
	end)
	if s == 1 then
		return
	end

	-- a mane of petals behind the face
	local petals = if s == 2 then { SUN, { 255, 176, 48 } } else { PINK, { 255, 176, 214 } }
	local count = if s == 2 then 7 else 9
	for i = 0, count - 1 do
		local a = math.pi * i / (count - 1)
		local x, y = math.cos(a) * (wide / 2 + 0.35), 17.5 + math.sin(a) * (high - 0.9)
		k.box("Petal", x, y, 1.4 + (i % 2) * 0.3, 2.2, 1.7, 0.6, petals[i % 2 + 1], { rot = { 0, 0, math.deg(a) }, anim = Kit.sway(0, 17.5, 1.6, 1.3, nil, i / 9) })
	end
	-- vines climb the front posts
	k.sides(function(side)
		for i = 0, 4 do
			k.box("PostLeaf", side * (5.9 + (i % 2) * 0.24), 5.9 + i * 1.6, 4.15, 0.9, 0.5, 0.4, if i % 2 == 0 then LIME else LEAF, { rot = { 0, 0, side * (if i % 2 == 0 then 28 else -28) } })
		end
	end)
	Face.arms(k, { arm = DEEP, joint = LEAF, hand = LIME, wide = 0.9 })
	if s == 2 then
		k.sides(function(side)
			mushroom(k, side * 7.6, 0.6, 0.8)
		end)
		return
	end

	-- branches in bloom, like antlers
	k.sides(function(side)
		local swing = Kit.sway(side * 2.6, top, 2.4, 1.1, nil, side / 4)
		k.box("Branch", side * 2.9, top + 0.6, -0.6, 0.6, 1.6, 0.6, BARK, { rot = { 0, 0, side * -24 }, anim = swing })
		k.box("Branch", side * 3.9, top + 1.4, -0.6, 1.8, 0.5, 0.5, BARK, { rot = { 0, 0, side * 24 }, anim = swing })
		flower(k, side * 4.9, top + 0.3, -0.5, 0.74, { 190, 130, 255 }, side / 3)
	end)
	k.sides(function(side)
		mushroom(k, side * 8.2, 1.6, 1.2)
		mushroom(k, side * 7.9, 4.0, 0.6)
		k.box("Root", side * 6.5, 1.1, -1.5, 0.9, 1.4, 1.1, BARK)
		k.box("Root", side * 6.6, 3.6, -1.7, 0.7, 4.4, 0.8, BARK)
		k.box("Root", side * 6.5, 9.2, -1.7, 0.6, 7, 0.7, BARK)
		for i = 0, 2 do
			k.box("RootLeaf", side * 6.9, 4.6 + i * 3, -1.4 + (i % 2) * 0.5, 0.8, 0.5, 0.8, if i % 2 == 0 then LIME else LEAF, { rot = { 0, 0, side * 24 } })
		end
	end)
	-- bees
	for i = 0, 1 do
		local fly = Kit.spin(0, 0.3, 60 + i * 14, 0.5)
		fly.phase = i / 2
		local a = i * math.pi
		local x, z, y = math.cos(a) * 5.6, math.sin(a) * 2.6 + 0.3, 21.3 + i * 0.5
		k.box("Bee", x, y, z, 0.5, 0.44, 0.7, SUN, { anim = fly })
		k.box("BeeStripe", x, y, z, 0.54, 0.48, 0.2, DARK, { anim = fly })
		k.box("BeeWing", x, y + 0.34, z, 0.9, 0.1, 0.36, WHITE, { transparency = 0.25, anim = fly })
	end
end
