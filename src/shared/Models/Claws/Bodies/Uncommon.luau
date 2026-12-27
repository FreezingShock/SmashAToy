-- Uncommon, "Sprout Claw": a greenhouse. A sprout, then a flower garden, then a tree that grew
-- through the roof, with mushrooms and a beehive.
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
	for i = 0, 2 do
		k.box("Dot", x + (i - 1) * size * 0.55, 0.4 + size * (if i == 1 then 1.35 else 1.2), z + size * 0.9, size * 0.34, size * 0.3, 0.14, WHITE)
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

	if s == 1 then
		local sway = Kit.sway(0, 16.3, 6, 1.4)
		k.cyl("Pot", "y", 0, 16.8, 0, 1, 1.9, { 206, 104, 62 })
		k.cyl("Soil", "y", 0, 17.3, 0, 0.12, 1.6, SOIL)
		k.box("Sprout", 0, 17.9, 0, 0.36, 1.2, 0.36, LEAF, { anim = sway })
		k.box("SproutLeaf", -0.8, 18.6, 0, 1.4, 0.36, 0.8, LIME, { rot = { 0, 0, -24 }, anim = sway })
		k.box("SproutLeaf", 0.8, 18.6, 0, 1.4, 0.36, 0.8, LEAF, { rot = { 0, 0, 24 }, anim = sway })
		return
	end

	-- roof garden
	k.box("Bed", 0, 16.55, 0.6, 11.4, 0.6, 5, BARK)
	k.box("Turf", 0, 16.9, 0.6, 11, 0.2, 4.6, LEAF)
	local petals = { PINK, WHITE, { 255, 170, 60 }, { 190, 130, 255 } }
	for i, x in { -4.8, -3.2, 3.2, 4.8 } do
		flower(k, x, 17, 1.8, 0.9, petals[i], i / 4)
	end
	-- vines climb the front posts
	k.sides(function(side)
		for i = 0, 4 do
			k.box("PostLeaf", side * (5.9 + (i % 2) * 0.24), 5.6 + i * 1.7, 4.15, 0.9, 0.5, 0.4, if i % 2 == 0 then LIME else LEAF, { rot = { 0, 0, side * (if i % 2 == 0 then 28 else -28) } })
		end
	end)
	if s == 2 then
		-- one big sunflower
		local sway = Kit.sway(0, 17, 5, 1.2)
		k.box("BigStem", 0, 17.9, 0, 0.5, 2, 0.5, DEEP, { anim = sway })
		for i = 0, 3 do
			k.box("BigPetal", 0, 19.6, 0, 3.6, 0.9, 0.5, if i % 2 == 0 then SUN else { 255, 176, 48 }, { rot = { 0, 0, i * 45 }, anim = sway })
		end
		k.box("Seeds", 0, 19.6, 0.1, 1.5, 1.5, 0.8, SOIL, { anim = sway })
		k.box("Seeds", 0, 19.6, 0.1, 1.5, 1.5, 0.78, SOIL, { rot = { 0, 0, 45 }, anim = sway })
		k.pixels("Smile", 0, 19.25, 0.52, 0.2, 0.12, { "#...#", ".....", "#...#", ".###." }, { ["#"] = WHITE }, { anim = sway })
		return
	end

	-- a tree has grown through the roof
	k.box("Trunk", 0, 17.9, -0.6, 1.8, 2.4, 1.8, BARK)
	k.box("TrunkFace", 0, 17.8, 0.34, 1.2, 1.1, 0.12, { 160, 106, 62 })
	k.pixels("TreeFace", 0, 17.4, 0.42, 0.2, 0.1, { "#...#", "#...#", ".....", ".###." }, { ["#"] = DARK })
	local canopy = {
		{ 0, 19.8, -0.6, 7.6, 1.8, 5, LEAF }, { -1.2, 21, -0.4, 4.4, 1.2, 3.8, LIME }, { 2, 20.9, -0.8, 3, 1, 3.2, LEAF },
		{ -3.9, 19.6, 0, 2, 1.4, 3, LIME }, { 3.9, 19.4, 0, 1.8, 1.4, 2.8, DEEP }, { 0.4, 19.1, 1.6, 4.4, 1, 1.6, DEEP },
	}
	for i, c in canopy do
		k.box("Canopy", c[1], c[2], c[3], c[4], c[5], c[6], c[7], { anim = Kit.sway(0, 17, 1.6, 0.9, nil, i / 14) })
	end
	for i, at in { { -2.6, 19.7, 2.1 }, { 1.4, 20.3, 2.0 }, { 3.2, 19.6, 1.9 }, { -0.6, 20.9, 1.7 } } do
		k.ball("Apple", at[1], at[2], at[3], 0.7, if i == 2 then SUN else RED, { material = if i == 2 then "Neon" else nil, anim = Kit.sway(0, 17, 1.6, 0.9, nil, i / 14) })
	end
	k.sides(function(side)
		mushroom(k, side * 7.9, 2.6, 1.3)
		mushroom(k, side * 7.1, 3.9, 0.6)
		k.box("Root", side * 6.5, 1.1, -1.5, 0.9, 1.4, 1.1, BARK)
		k.box("Root", side * 6.6, 3.6, -1.7, 0.7, 4.4, 0.8, BARK)
		k.box("Root", side * 6.5, 9.2, -1.7, 0.6, 7, 0.7, BARK)
		for i = 0, 4 do
			k.box("RootLeaf", side * 6.9, 4.4 + i * 1.9, -1.4 + (i % 2) * 0.5, 0.8, 0.5, 0.8, if i % 2 == 0 then LIME else LEAF, { rot = { 0, 0, side * 24 } })
		end
	end)
	-- bees
	for i = 0, 2 do
		local fly = Kit.spin(0, 0.3, 60 + i * 14, 0.5)
		fly.phase = i / 3
		local a = i * 2.1
		local x, z, y = math.cos(a) * 3.6, math.sin(a) * 3.6 + 0.3, 18.6 + i * 0.7
		k.box("Bee", x, y, z, 0.5, 0.44, 0.7, SUN, { anim = fly })
		k.box("BeeStripe", x, y, z, 0.54, 0.48, 0.2, DARK, { anim = fly })
		k.box("BeeWing", x, y + 0.34, z, 0.9, 0.1, 0.36, WHITE, { transparency = 0.25, anim = fly })
	end
end
