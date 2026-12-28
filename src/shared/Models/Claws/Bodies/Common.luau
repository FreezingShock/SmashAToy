-- Common, "Toy Claw": a wind-up toy robot. A little head with one antenna, then ears, arms
-- and a key in its side, then a turning star, a rocket and toy blocks under its hands.
local Face = require(script.Parent.Parent.Face)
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

	-- the robot
	local body = t.body
	local wide, high = ({ 8.4, 11.2, 12 })[s], ({ 3.1, 3.9, 4.1 })[s]
	local top = 16.28 + high
	k.span("Head", -wide / 2, wide / 2, 16.28, top, -3.2, Face.Front, body)
	k.span("HeadTop", -wide / 2 + 0.7, wide / 2 - 0.7, top, top + 0.5, -2.6, Face.Front - 0.6, t.trim)
	k.span("Visor", -wide / 2 + 0.5, wide / 2 - 0.5, 16.95, top - 0.35, Face.Front - 0.2, Face.Front + 0.16, DARK)
	local size = ({ 1.8, 2.5, 2.7 })[s]
	Face.eyes(k, { x = ({ 1.75, 2.55, 2.8 })[s], y = (16.95 + top - 0.35) / 2, z = Face.Front + 0.16, w = size * 1.12, h = size, socket = TEAL, pw = size * 0.46, ph = size * 0.52,
		ring = BLUE, ringSize = size * 0.74, lid = t.trim, joy = SUN })
	Face.teeth(k, { gum = t.trim, color = WHITE, top = { { 0, 1.0, 0.7 }, { 1.16, 1.0, 0.7 }, { 2.32, 1.0, 0.7 }, { 3.48, 1.0, 0.7 }, { 4.64, 1.0, 0.7 } }, low = if s > 1 then { { 0.58, 1, 0.42 }, { 1.74, 1, 0.42 } } else nil })
	local function antenna(x: number, y: number, long: number, color: any, phase: number)
		local sway = Kit.sway(x, y, 7, 2.4, nil, phase)
		k.cyl("Antenna", "y", x, y + long / 2, 0, long, 0.3, STEEL, { material = "Metal", anim = sway })
		k.ball("AntennaBall", x, y + long + 0.3, 0, 0.9, color, { material = "Neon", anim = sway })
	end
	if s == 1 then
		antenna(0, top + 0.5, 1.5, SUN, 0)
		return
	end

	k.sides(function(side)
		k.cyl("Ear", "x", side * (wide / 2 + 0.35), top - 1.9, 0.2, 0.7, 2.6, t.trim)
		k.cyl("EarGlow", "x", side * (wide / 2 + 0.6), top - 1.9, 0.2, 0.5, 1.5, TEAL, { material = "Neon" })
		antenna(side * (wide / 2 - 1.2), top + 0.4, 1.1, if side < 0 then SUN else TEAL, side / 4)
		k.neon("Cheek", side * (wide / 2 - 0.95), 17.35, Face.Front + 0.2, 0.7, 0.4, 0.2, PINK)
	end)
	Face.arms(k, { arm = STEEL, joint = t.trim, hand = TEAL })
	-- a wind-up key on the right side
	local wind = { kind = "bob", lift = 0.08, speed = 3 }
	k.cyl("KeyShaft", "x", 6.9, 9.4, -1.6, 1.6, 0.4, STEEL, { material = "Metal" })
	k.box("Key", 7.8, 10.15, -1.6, 0.36, 1.2, 1.5, GOLD, { material = "Metal", anim = wind })
	k.box("Key", 7.8, 8.65, -1.6, 0.36, 1.2, 1.5, GOLD, { material = "Metal", anim = wind })

	if s == 3 then
		-- its star, and a rocket that circles it
		k.cyl("Drum", "y", 0, top + 0.6, 0, 0.3, 3, PINK)
		k.pixels("Star", 0, top + 0.7, 0, 0.3, 0.8, STAR, { ["#"] = { GOLD, { material = "Neon" } } }, { anim = Kit.spin(0, 0, 40) })
		local orbit = Kit.spin(0, 0, -70, 0.3)
		local y = top + 1.5
		k.box("Rocket", 3.3, y, 0, 0.7, 0.7, 1.5, WHITE, { anim = orbit })
		k.box("RocketNose", 3.3, y, 1, 0.5, 0.5, 0.5, RED, { anim = orbit })
		k.box("RocketFin", 3.3, y, -0.6, 1.3, 0.2, 0.5, RED, { anim = orbit })
		k.box("RocketFin", 3.3, y + 0.2, -0.6, 0.2, 0.8, 0.5, RED, { anim = orbit })
		k.neon("RocketFire", 3.3, y, -1.1, 0.44, 0.44, 0.5, SUN, { anim = orbit })
		-- toy blocks beside the desk
		k.sides(function(side)
			local colors = if side < 0 then { RED, BLUE, SUN } else { TEAL, PINK, BLUE }
			block(k, side * 7.9, 1.6, 3.2, 2.2, colors[1], colors[2], side * -8)
			block(k, side * 8.1, 3.6, 3.1, 1.7, colors[2], colors[3], side * 10)
			block(k, side * 7.7, 1.2, 0.6, 1.5, colors[3], colors[1], side * 14)
		end)
	end
end
