-- Common, "Toy Claw": a toy box arcade. Star topper, then toy blocks and a wind-up key, then block
-- towers, a rocket and a big turning star.
local Kit = require(script.Parent.Parent.Kit)

local GOLD, WHITE, DARK, STEEL = Kit.Gold, Kit.White, Kit.Dark, Kit.Steel
local PINK, TEAL, SUN, BLUE, RED = { 255, 79, 176 }, { 53, 242, 208 }, { 255, 206, 64 }, { 64, 150, 255 }, Kit.Red
local STAR = {
	"....#....",
	"...###...",
	"#########",
	".#######.",
	"..#####..",
	".###.###.",
	".#.....#.",
}

-- a toy block with a raised picture on its front
local function block(k: any, x: number, y: number, z: number, size: number, color: any, picture: any, turn: number)
	local rot = { 0, turn, 0 }
	k.box("Block", x, y, z, size, size, size, color, { rot = rot })
	k.box("BlockFace", x, y, z, size * 0.7, size * 0.7, size + 0.12, WHITE, { rot = rot })
	k.box("BlockMark", x, y, z, size * 0.36, size * 0.36, size + 0.24, picture, { rot = rot })
end

return function(k: any, s: number)
	local t = k.theme
	Kit.cabinet(k)
	Kit.emblem(k, { "...#...", "..###..", "#######", ".#####.", ".##.##." }, SUN)
	-- sunrise stripes on the back wall
	for i = -4, 4 do
		local h = 7.6 - math.abs(i) * 0.75
		k.box("BackStripe", i * 1.24, 4.2 + h / 2, -3.82, 0.92, h, 0.08, if i % 2 == 0 then t.body else t.trim)
		k.ball("BackBulb", i * 1.24, 4.7 + h, -3.75, 0.34, if i % 2 == 0 then SUN else WHITE, { material = "Neon", collide = false, anim = Kit.blink(math.abs(i) / 5) })
	end
	-- a stripe of play buttons down each side
	k.sides(function(side)
		for i, color in { RED, SUN, TEAL } do
			k.cyl("SideButton", "x", side * 6.05, 2, -2.6 + i * 1.3, 0.2, 0.9, color)
		end
	end)

	if s == 1 then
		k.pixels("Star", 0, 16.3, 0, 0.36, 0.9, STAR, { ["#"] = { GOLD, { material = "Neon" } } })
	else
		-- the star turns on a drum
		k.cyl("Drum", "y", 0, 16.55, 0, 0.5, 4.4, PINK)
		k.cyl("DrumGlow", "y", 0, 16.75, 0, 0.16, 4.5, TEAL, { material = "Neon" })
		local cell = if s == 2 then 0.44 else 0.58
		k.pixels("Star", 0, 17.0, 0, cell, 1.1, STAR, { ["#"] = { GOLD, { material = "Neon" } } }, { anim = Kit.spin(0, 0, 40) })
		k.pixels("StarFace", 0, 17.0 + cell * 2.5, 0, cell * 0.5, 1.4, { "#..#", "#..#" }, { ["#"] = DARK }, { anim = Kit.spin(0, 0, 40) })
		-- toy blocks on the roof corners
		k.sides(function(side)
			block(k, side * 4.6, 17.05, 0.6, 1.5, if side < 0 then BLUE else RED, if side < 0 then SUN else BLUE, side * 14)
		end)
		-- a wind-up key on the right side
		k.cyl("KeyShaft", "x", 6.9, 9.4, -1.2, 1.6, 0.4, STEEL, { material = "Metal" })
		k.box("Key", 7.8, 10.15, -1.2, 0.36, 1.2, 1.5, GOLD, { material = "Metal" })
		k.box("Key", 7.8, 8.65, -1.2, 0.36, 1.2, 1.5, GOLD, { material = "Metal" })
	end

	if s == 3 then
		-- block towers beside the cabinet
		k.sides(function(side)
			local colors = if side < 0 then { RED, BLUE, SUN, TEAL } else { TEAL, PINK, BLUE, SUN }
			for i, color in colors do
				local size = 2.5 - i * 0.25
				local y = 0.4 + (if i == 1 then 0 else (2.25 + if i > 2 then 2.0 else 0) + if i > 3 then 1.75 else 0) + size / 2
				block(k, side * 7.7, y, 2.4, size, color, colors[i % 4 + 1], side * (i % 2 * 16 - 8))
			end
			k.ball("TowerBall", side * 7.7, 8.9, 2.4, 1.5, if side < 0 then PINK else RED, { anim = Kit.bob(0.3, 2, side / 4) })
			k.cyl("TowerBand", "y", side * 7.7, 8.9, 2.4, 0.3, 1.56, WHITE, { anim = Kit.bob(0.3, 2, side / 4) })
		end)
		-- a toy rocket circles the star
		local orbit = Kit.spin(0, 0.6, -70, 0.35)
		k.box("Rocket", 3.7, 19.6, 0.6, 0.8, 0.8, 1.7, WHITE, { anim = orbit })
		k.box("RocketNose", 3.7, 19.6, 1.75, 0.6, 0.6, 0.6, RED, { anim = orbit })
		k.box("RocketFin", 3.7, 19.6, -0.1, 1.5, 0.2, 0.5, RED, { anim = orbit })
		k.box("RocketFin", 3.7, 19.9, -0.1, 0.2, 0.9, 0.5, RED, { anim = orbit })
		k.neon("RocketFire", 3.7, 19.6, -0.6, 0.5, 0.5, 0.6, SUN, { anim = orbit })
		k.neon("RocketTrail", 3.6, 19.6, -1.3, 0.3, 0.3, 0.7, PINK, { anim = orbit })
	end
end
