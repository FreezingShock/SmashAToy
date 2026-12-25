-- The hall's two gates and the step the spawn pad sits on (Nate picked "two big gates" for the
-- middle of the hall). A gate is two posts (gate_post*) and a sign hung between them (the rest),
-- kept apart so the goal trail walks under the sign. Posts stand POSTS either side of the sign's
-- middle. A sign reads from both sides; its front is +Z. All have a winter version.
local Art = require(script.Parent.Art)
local Kit = require(script.Parent.Kit)
local Winter = require(script.Parent.Parent.Parent.Winter)

local Gates = {}

Gates.POSTS = 9
Gates.SIGN_Y = 10.7 -- the underside of a sign

local ICE = { 180, 230, 255 }
local PIXEL = {
	bag = { "..###..", ".#...#.", "#######", "#######", "##...##", "#######", ".#####." },
	hammer = { ".#####.", "#######", ".#####.", "...#...", "...#...", "...#...", "...#..." },
	tree = { "...#...", "..###..", ".#####.", "..###..", ".#####.", "#######", "...#..." },
}

local function post(winter: boolean, color: { number }): { any }
	local s = Kit.new()
	s.box("PostBase", 0, 0.8, 0, 3.2, 1.6, 3.2, Kit.DARK)
	s.box("PostBaseGlow", 0, 1.66, 0, 3.3, 0.14, 3.3, color, Kit.NEON)
	for k = 0, 8 do
		local odd = k % 2 == 0
		if winter then -- a candy cane
			s.box("Stripe", 0, 2.38 + k * 1.3, 0, 1.8, 1.3, 1.8, if odd then Winter.RED else Winter.WHITE)
		else
			s.box("Stripe", 0, 2.38 + k * 1.3, 0, 1.8, 1.3, 1.8, if odd then Kit.DARK else Kit.PLUM)
			if odd then
				s.box("Band", 0, 2.38 + k * 1.3, 0, 1.9, 0.2, 1.9, color, Kit.NEON)
			end
		end
	end
	s.box("PostCap", 0, 13.75, 0, 2.6, 0.5, 2.6, if winter then Winter.SNOW[1] else color,
		if winter then { material = "Snow", collide = false } else Kit.NEON)
	return s.parts
end

type Icon = { rows: { string }, colors: { [string]: { number } }, x: number, pixel: number }

-- everything is measured from the sign's underside
local function sign(winter: boolean, words: string, color: { number }, icons: { Icon }): { any }
	local s = Kit.new()
	local wide = Gates.POSTS * 2 - 1.4
	s.box("Frame", 0, 2.3, 0, wide, 4.6, 0.8, color, Kit.NEON)
	for _, side in { 1, -1 } do
		local turn = { 0, if side > 0 then 0 else 180, 0 }
		s.box("Face", 0, 2.3, side * 0.45, wide - 0.6, 4, 0.1, Kit.INK, Kit.SOFT)
		s.box("Words", side * 2.6, 2.3, side * 0.56, 9.6, 3.1, 0.1, Kit.INK,
			{ collide = false, rot = turn, text = words, textColor = Kit.WHITE, font = "heading" })
		for _, icon in icons do
			Kit.pixels(s, icon.rows, icon.colors, icon.pixel, side * icon.x, 2.3 - #icon.rows * icon.pixel / 2, side * 0.6, 0.2, Kit.NEON)
		end
		-- bulbs along the top, which client/WinterFx fades in turn when they twinkle
		local bulbs = { Kit.RED, Kit.GOLD, Kit.GREEN, Kit.AQUA }
		for k = -7, 7 do
			s.box("Bulb", k * 1.1, 4.3, side * 0.62, 0.45, 0.45, 0.45, bulbs[k % 4 + 1],
				{ material = "Neon", collide = false, role = if winter then "bulb" else nil })
		end
	end
	if winter then
		s.box("Snow", 0, 4.98, 0, wide + 1.2, 0.76, 1.7, Winter.SNOW[1], { material = "Snow", collide = false })
		for k = -7, 7 do -- icicles grow out of a lip of snow
			local long = 0.5 + k % 3 * 0.45
			s.box("Icicle", k * 1.05, -0.2 - long / 2, 0, 0.45, long, 0.45, ICE, { material = "Neon", collide = false, transparency = 0.15 })
		end
		s.box("Lip", 0, -0.08, 0, wide - 0.4, 0.24, 1, Winter.SNOW[1], { material = "Snow", collide = false })
	else
		s.box("Top", 0, 4.78, 0, wide + 0.4, 0.36, 1.1, Kit.DARK, Kit.SOFT)
	end
	-- an arrow over the gate, pointing down at the way through, bobbing
	local anim = { kind = "bob", at = { 0, 8, 0 }, speed = 3, lift = 0.45 }
	for _, piece in { { 8.7, 2, 2 }, { 7.35, 5.6, 0.7 }, { 6.65, 4, 0.7 }, { 5.95, 2.4, 0.7 } } do
		s.box("Arrow", 0, piece[1], 0, piece[2], piece[3], 1.2, color, { material = "Neon", collide = false, anim = anim })
	end
	return s.parts
end

local function pix(rows: { string }, color: { number }, x: number, pixel: number): Icon
	return { rows = rows, colors = { ["#"] = color }, x = x, pixel = pixel }
end

-- the step under the spawn pad (server/SpawnPad, whose plate tops out at 0.2) and a runner to each
-- gate. East it stops `east` studs from the pad's middle. West it goes on past the gate, splits left
-- and right between the shops and the pad, and turns along the belt to each shop's open front.
local function step(winter: boolean, east: number): { any }
	local s = Kit.new()
	if winter then
		s.cyl("StepSnow", "y", 0, 0.07, 0, 0.04, 25, Winter.SNOW[1], Kit.SOFT)
	end
	s.cyl("StepGlow", "y", 0, 0.095, 0, 0.03, 23, Kit.PINK, Kit.NEON)
	s.cyl("Step", "y", 0, 0.115, 0, 0.03, 22.2, { 34, 30, 92 }, Kit.SOFT)
	local cloth = if winter then { 150, 24, 52 } else { 74, 40, 130 }
	-- both by their corners: x0 to x1, z0 to z1
	local function runner(x0: number, x1: number, z0: number, z1: number)
		s.box("Runner", (x0 + x1) / 2, 0.09, (z0 + z1) / 2, x1 - x0, 0.04, z1 - z0, cloth, Kit.CLOTH)
	end
	local function edge(x0: number, x1: number, z0: number, z1: number)
		s.box("RunnerEdge", (x0 + x1) / 2, 0.11, (z0 + z1) / 2, x1 - x0, 0.04, z1 - z0, Kit.GOLD, Kit.NEON)
	end
	runner(12.6, east, -4.5, 4.5)
	edge(12.6, east, -4.9, -4.5)
	edge(12.6, east, 4.5, 4.9)
	runner(-37.5, -12.6, -4.5, 4.5)
	runner(-46.5, -37.5, -25.4, 25.4) -- the crossbar
	edge(-46.9, -46.5, -20.2, 20.2)
	for _, side in { -1, 1 } do
		local function mirrored(draw: (number, number, number, number) -> (), x0: number, x1: number, z0: number, z1: number)
			draw(x0, x1, math.min(side * z0, side * z1), math.max(side * z0, side * z1))
		end
		mirrored(runner, -76, -46.5, 20.6, 25.4) -- along the belt, to the shop's way in
		mirrored(edge, -37.1, -12.6, 4.5, 4.9)
		mirrored(edge, -37.5, -37.1, 4.5, 25.4)
		mirrored(edge, -76, -37.1, 25.4, 25.8)
		mirrored(edge, -76, -46.5, 20.2, 20.6)
		mirrored(edge, -76.4, -76, 20.2, 25.8)
	end
	return s.parts
end

function Gates.props(add: (string, string, { any }) -> ())
	local shops = { pix(PIXEL.bag, Kit.GOLD, -6.1, 0.36), pix(PIXEL.hammer, Kit.GOLD, -3.3, 0.36) }
	for _, winter in { false, true } do
		local pre = if winter then "winter_" else ""
		add(`{pre}gate_post`, "Gate post", post(winter, Kit.GOLD))
		add(`{pre}gate_shops`, "Shops sign", sign(winter, "SHOPS", Kit.GOLD, shops))
	end
	add("gate_smash", "Big Smash sign", sign(false, "BIG SMASH", Kit.GREEN, { { rows = Art.star, colors = Art.colors, x = -5.2, pixel = 0.34 } }))
	add("winter_gate_tree", "Tree sign", sign(true, "THE TREE", Kit.GREEN, { pix(PIXEL.tree, Kit.GREEN, -5.2, 0.5) }))
	add("spawn_step", "Spawn step", step(false, 23.5)) -- east, the Big Smash's rug begins
	add("winter_spawn_step", "Spawn step", step(true, 27))
end

return Gates
