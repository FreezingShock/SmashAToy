-- What makes each rarity's Toy Drop its own: the name, the picture on it, and the ornaments on the
-- posts and beside the crown. `extra(k, stage)` draws them; every stage adds to the one before.
-- Room for ornaments: x up to 7.4, the cap of the marquee (y 18.9) from 2.6 out, the posts' fronts (z 1.65).
local Kit = require(script.Parent.Parent.Claws.Kit)

local NEON = { material = "Neon" }
local CAP, POST = 18.9, 6.3

local Looks: { [string]: any } = {}

local INK = { 24, 16, 46 }

Looks.Common = {
	name = "TOY DROP",
	art = { "....#....", "....#....", "...###...", "#########", ".#######.", "..#####..", "..#####..", ".###.###.", ".#.....#." },
	ink = { 255, 244, 214 }, plate = { 74, 40, 168 }, frame = { 255, 79, 176 }, wall = "SmoothPlastic",
	-- building blocks and rubber balls
	extra = function(k: any, s: number)
		local colors = { { 255, 206, 60 }, { 70, 196, 255 }, { 255, 92, 92 } }
		k.sides(function(side)
			for i = 1, s do
				k.box("Block", side * (3.4 + i * 0.85), CAP + 0.4, -0.5 + (i % 2) * 0.3, 0.8, 0.8, 0.8, colors[i], { rot = { 0, 12 * i * side, 0 } })
				k.ball("PostBall", side * POST, 5.6 + i * 2.8, 1.75, 0.7, colors[4 - i])
			end
			if s >= 2 then
				k.box("Block", side * 4.7, CAP + 1.18, -0.4, 0.74, 0.74, 0.74, colors[3], { rot = { 0, -20 * side, 0 } })
			end
			if s >= 3 then
				k.ball("RoofBall", side * 5.95, CAP + 1.3, -0.5, 0.8, k.theme.glow, { material = "Neon", anim = Kit.bob(0.25, 2, side) })
			end
		end)
	end,
}

Looks.Uncommon = {
	name = "SPROUT DROP",
	art = { ".##...##.", "####.####", "####.####", ".#######.", "...###...", "....#....", "..#.#.#..", "..#####..", "...###..." },
	ink = { 255, 250, 190 }, plate = { 14, 84, 56 }, frame = { 150, 236, 70 }, wall = "Wood",
	-- vines on the posts, toadstools on the roof
	extra = function(k: any, s: number)
		k.sides(function(side)
			for i = 0, 1 + s * 2 do
				k.box("Leaf", side * (POST + (i % 2 - 0.5) * 0.5), 5 + i * 1.35, 1.72, 0.62, 0.34, 0.16, if i % 2 == 0 then { 96, 214, 72 } else { 58, 168, 70 }, { rot = { 0, 0, (i % 2 * 2 - 1) * 32 } })
			end
			for i = 1, s do
				local x, tall = side * (2.5 + i * 1.15), 0.9 - i * 0.15
				k.cyl("Stalk", "y", x, CAP + tall / 2, -0.5, tall, 0.34, { 255, 240, 214 })
				k.cyl("Hat", "y", x, CAP + tall + 0.12, -0.5, 0.3, 1.05, { 236, 70, 78 })
				k.cyl("Hat", "y", x, CAP + tall + 0.36, -0.5, 0.2, 0.64, { 236, 70, 78 })
				k.ball("HatDot", x, CAP + tall + 0.46, -0.45, 0.24, Kit.White)
			end
			if s >= 3 then
				k.ball("Firefly", side * 5.2, CAP + 1.9, 0.3, 0.26, k.theme.glow, { material = "Neon", collide = false, anim = Kit.bob(0.4, 1.6, side) })
				k.ball("Firefly", side * 3.6, CAP + 2.4, 0.2, 0.2, k.theme.glow, { material = "Neon", collide = false, anim = Kit.bob(0.3, 2.1, side + 2) })
			end
		end)
	end,
}

Looks.Rare = {
	name = "TIDE DROP",
	art = { "...###...", "..#####..", ".##...##.", ".#.....##", ".......##", "......##.", "#...###..", "#######.#", "#########" },
	ink = { 226, 250, 255 }, plate = { 18, 44, 130 }, frame = { 70, 196, 255 }, wall = "SmoothPlastic",
	-- a wave along the roof, bubbles up the posts
	extra = function(k: any, s: number)
		k.sides(function(side)
			for i = 0, 3 do
				k.cyl("Wave", "z", side * (2.9 + i * 0.95), CAP + 0.1 + (i % 2) * 0.12, -0.5, 1.7 - i * 0.1, 0.9, if i % 2 == 0 then k.theme.trim else { 34, 110, 232 })
			end
			for i = 0, s * 2 do
				k.ball("Bubble", side * (POST + ((i * 7) % 5 - 2) * 0.1), 5 + i * 1.6, 1.8, 0.3 + (i % 3) * 0.14, { 190, 244, 255 }, { transparency = 0.25, collide = false, anim = Kit.bob(0.2, 1.4, i) })
			end
			if s >= 2 then
				k.box("Coral", side * 6.0, CAP + 0.7, -1.3, 0.26, 1.4, 0.26, { 255, 118, 128 })
				k.box("Coral", side * 5.72, CAP + 1.05, -1.3, 0.5, 0.24, 0.24, { 255, 118, 128 })
				k.box("Coral", side * 5.45, CAP + 1.4, -1.3, 0.24, 0.8, 0.24, { 255, 118, 128 })
			end
			if s >= 3 then
				k.cyl("Shell", "z", side * 3.4, CAP + 1.0, -0.5, 0.3, 1.0, { 255, 214, 170 })
				k.ball("Pearl", side * 3.4, CAP + 1.0, -0.25, 0.44, Kit.White, NEON)
			end
		end)
	end,
}

Looks.Epic = {
	name = "HEX DROP",
	art = { ".....###.", "....##.#.", "...###...", "...####..", "..#####..", "..#####..", ".........", "..#####..", "#########" },
	ink = { 255, 214, 255 }, plate = { 50, 14, 98 }, frame = { 220, 60, 255 }, wall = "SmoothPlastic",
	-- candles, runes and crystals
	extra = function(k: any, s: number)
		k.sides(function(side)
			for i = 1, s do
				local x, tall = side * (2.6 + i * 1.0), 1.5 - i * 0.3
				k.cyl("Candle", "y", x, CAP + tall / 2, -0.4, tall, 0.5, { 240, 226, 200 })
				k.ball("Flame", x, CAP + tall + 0.24, -0.4, 0.36, { 160, 255, 120 }, { material = "Neon", collide = false, anim = Kit.blink(i / 3, 3) })
			end
			for i = 0, 1 + s do
				k.box("Rune", side * POST, 5.6 + i * 1.9, 1.7, 0.42, 0.42, 0.14, k.theme.trim, { material = "Neon", rot = { 0, 0, 45 }, anim = Kit.blink(i / 5, 0.7) })
			end
			if s >= 2 then
				k.box("Crystal", side * 6.1, CAP + 0.5, -1.4, 0.5, 1.3, 0.5, { 200, 110, 255 }, { material = "Neon", rot = { 0, 30, -14 * side } })
				k.box("Crystal", side * 5.6, CAP + 0.35, -1.7, 0.36, 0.9, 0.36, { 150, 80, 255 }, { material = "Neon", rot = { 0, 10, 12 * side } })
			end
			if s >= 3 then
				k.ball("Orb", side * 7.0, 13.4, 1.6, 0.8, { 200, 120, 255 }, { material = "Neon", collide = false, anim = Kit.bob(0.3, 1.5, side) })
			end
		end)
	end,
}

Looks.Legendary = {
	name = "DRAGON DROP",
	art = { ".........", "#...#...#", "#...#...#", "##.###.##", "#########", "#########", "#########", ".........", "#########" },
	ink = { 255, 236, 150 }, plate = { 96, 18, 22 }, frame = Kit.Gold, metal = true, wall = "Brick",
	-- horns, scales and fire bowls
	extra = function(k: any, s: number)
		local gold = { material = "Metal" }
		k.sides(function(side)
			for i = 0, 1 + s do
				k.box("Horn", side * (3.0 + i * 0.62), CAP + 0.3 + i * i * 0.13, -0.6, 0.76, 0.76 - i * 0.12, 0.76 - i * 0.12, if i % 2 == 0 then { 255, 240, 210 } else { 238, 206, 150 }, { rot = { 0, 0, side * (12 + i * 13) } })
			end
			for i = 0, 2 + s * 2 do
				k.box("Scale", side * POST, 4.9 + i * 1.12, 1.68, 0.56, 0.56, 0.16, if i % 2 == 0 then Kit.Gold else { 232, 120, 30 }, { material = "Metal", rot = { 0, 0, 45 } })
			end
			if s >= 2 then
				k.cyl("Bowl", "y", side * 6.1, CAP + 0.25, -1.5, 0.5, 1.1, Kit.Gold, gold)
				k.box("Fire", side * 6.1, CAP + 0.8, -1.5, 0.5, 0.7, 0.5, { 255, 150, 40 }, { material = "Neon", collide = false, rot = { 0, 45, 0 }, anim = Kit.blink(0, 3) })
			end
			if s >= 3 then
				k.box("Fire", side * 6.1, CAP + 1.3, -1.5, 0.3, 0.6, 0.3, { 255, 226, 110 }, { material = "Neon", collide = false, anim = Kit.blink(0.5, 3) })
				k.ball("Ruby", side * POST, 3.6, 2.7, 0.6, { 255, 60, 70 }, NEON)
			end
		end)
	end,
}

Looks.Mythic = {
	name = "DREAM DROP",
	art = { ".........", ".###.###.", "#########", "#########", "#########", ".#######.", "..#####..", "...###...", "....#...." },
	ink = { 255, 240, 255 }, plate = { 126, 18, 92 }, frame = { 255, 150, 224 }, wall = "SmoothPlastic",
	-- clouds, candy stripes and little hearts
	extra = function(k: any, s: number)
		local HEART = { ".#.#.", "#####", "#####", ".###.", "..#.." }
		k.sides(function(side)
			for i, puff in { { 3.2, 1.0 }, { 4.0, 1.4 }, { 4.9, 1.2 }, { 5.6, 0.8 } } do
				if i <= s + 1 then
					k.ball("Cloud", side * puff[1], CAP + puff[2] * 0.3, -0.6, puff[2], { 255, 236, 250 })
				end
			end
			for i = 0, 5 do
				k.box("Candy", side * POST, 5.2 + i * 1.7, 1.66, 0.64, 0.3, 0.12, if i % 2 == 0 then Kit.White else { 255, 120, 200 }, { rot = { 0, 0, side * 24 } })
			end
			if s >= 2 then
				k.pixels("Heart", side * 4.6, CAP + 1.5, -0.6, 0.2, 0.3, HEART, { ["#"] = { { 255, 90, 160 }, NEON } }, { anim = Kit.bob(0.2, 2, side) })
			end
			if s >= 3 then
				k.ball("DreamStar", side * 7.0, 14.2, 1.4, 0.5, { 255, 240, 150 }, { material = "Neon", collide = false, anim = Kit.bob(0.35, 1.4, side) })
				k.ball("DreamStar", side * 7.0, 10.2, 1.4, 0.4, { 170, 240, 255 }, { material = "Neon", collide = false, anim = Kit.bob(0.35, 1.8, side + 1) })
			end
		end)
	end,
}

Looks.Divine = {
	name = "SKY DROP",
	art = { "....#....", ".#..#..#.", "..#####..", "..#####..", "#########", "..#####..", "..#####..", ".#..#..#.", "....#...." },
	ink = INK, plate = { 236, 248, 255 }, frame = Kit.Gold, metal = true, wall = "Marble",
	-- wings of light and gold bands
	extra = function(k: any, s: number)
		k.sides(function(side)
			for i = 0, 2 + s do
				k.box("Feather", side * (3.0 + i * 0.55), CAP + 0.75 + i * 0.17, -0.6 - i * 0.02, 0.44, 1.2 + i * 0.24, 0.3, if i % 2 == 0 then Kit.White else { 190, 232, 255 }, { rot = { 0, 0, -side * (8 + i * 7) } })
			end
			for i = 0, 1 + s do
				k.box("Band", side * POST, 5.2 + i * 2.4, 1.6, 0.86, 0.26, 0.24, Kit.Gold, { material = "Metal" })
			end
			if s >= 2 then
				k.ball("Sunstone", side * POST, 3.6, 2.7, 0.66, { 255, 226, 120 }, NEON)
			end
			if s >= 3 then
				for i = 0, 2 do
					k.box("SkyStar", side * 7.0, 8 + i * 2.8, 1.4, 0.34, 0.34, 0.34, { 255, 246, 190 }, { material = "Neon", collide = false, rot = { 45, 0, 45 }, anim = Kit.bob(0.3, 1.3, i * 2 + side) })
				end
			end
		end)
	end,
}

return Looks
