-- The hall's centrepiece, "the big smash": a stepped stage, a giant mallet caught mid-swing
-- and the cubes it knocks loose. The toy it is hitting is a real one, stood at (0, ToyY, 0) by
-- server/Decor.
local Frost = require(script.Parent.Frost)
local Kit = require(script.Parent.Kit)
local Santa = require(script.Parent.Santa)
local Winter = require(script.Parent.Parent.Parent.Winter)

local Center = {}

Center.ToyY = 2.6
Center.ToySize = 9 -- studs across its longest side

local function draw(winter: boolean): { any }
	local s = Kit.new()
	-- two octagon steps and a podium, edged in neon
	local function octagon(name: string, across: number, y: number, height: number, color: { number }, extra: { [string]: any }?)
		for i = 0, 1 do
			local props = table.clone(extra or {})
			props.rot = { 0, i * 45, 0 }
			s.box(name, 0, y + i * 0.004, 0, across, height, across * 0.4142, color, props)
			local turned = table.clone(props)
			turned.rot = { 0, i * 45 + 90, 0 }
			s.box(name, 0, y + i * 0.004 + 0.002, 0, across, height, across * 0.4142, color, turned)
		end
	end
	octagon("Step", 22, 0.45, 0.9, Kit.DARK)
	octagon("StepGlow", 22.3, 0.82, 0.14, Kit.AQUA, Kit.NEON)
	octagon("Step", 16, 1.35, 0.9, Kit.PLUM, { material = "Marble" })
	octagon("StepGlow", 16.3, 1.72, 0.14, Kit.PINK, Kit.NEON)
	s.box("Podium", 0, 2.2, 0, 10.4, 0.8, 10.4, Kit.INK)
	s.box("PodiumGlow", 0, 2.45, 0, 10.7, 0.16, 10.7, Kit.YELLOW, Kit.NEON)
	-- the name on all four sides of the second step
	for i = 0, 3 do
		local t = math.rad(i * 90)
		s.box("Plate", math.sin(t) * 8.15, 1.3, math.cos(t) * 8.15, 6.4, 0.8, 0.2, Kit.INK,
			{ collide = false, rot = { 0, i * 90, 0 }, text = "THE BIG SMASH", textColor = Kit.YELLOW })
	end

	-- the mallet comes in from +X and rests its head on the toy's top corner
	local head = { 4.2, 14.2 }
	local grip = { 14, 6 }
	s.bar("Handle", head[1], head[2], grip[1], grip[2], 0, 1.2, Kit.WOOD, { material = "WoodPlanks", collide = false })
	s.bar("Grip", 11.2, 8.35, grip[1], grip[2], 0, 1.5, Kit.RED, Kit.CLOTH)
	s.box("Pommel", grip[1] + 0.3, grip[2] - 0.25, 0, 1.8, 1.8, 1.8, Kit.GOLD, { material = "Metal", collide = false, rot = { 0, 0, -40 } })
	-- a post holds the grip up
	s.box("Post", grip[1], 3, 0, 0.8, 6, 0.8, Kit.STEEL, { material = "Metal" })
	s.box("PostFoot", grip[1], 0.25, 0, 2.6, 0.5, 2.6, Kit.DARK)
	local tilt = { 0, 0, 50 }
	local function onHead(name: string, along: number, size: { number }, color: { number }, material: string?)
		local r = math.rad(tilt[3])
		s.box(name, head[1] + math.cos(r) * along, head[2] + math.sin(r) * along, 0, size[1], size[2], size[3], color,
			{ collide = false, rot = tilt, material = material })
	end
	if winter then -- a candy cane of a mallet
		for i = -3, 3 do
			onHead("Stripe", i, { 1, 4.6 + i % 2 * 0.06, 4.6 + i % 2 * 0.06 }, if i % 2 == 0 then Winter.RED else Winter.WHITE)
		end
	else
		onHead("Head", 0, { 7, 4.6, 4.6 }, Kit.RED)
	end
	for _, side in { -1, 1 } do
		onHead("Face", side * 3.9, { 0.9, 5.2, 5.2 }, Kit.YELLOW)
		if not winter then
			onHead("Band", side * 1.9, { 0.6, 4.9, 4.9 }, Kit.WHITE)
		end
	end
	onHead("Knot", 0, { 1.6, 5, 5 }, Kit.GOLD, "Metal")

	-- the hit: a flat burst of spikes, and cubes thrown clear, drifting
	local hx, hy = 1.6, 11.2
	for i = 0, 7 do
		local t = math.rad(i * 45 + 10)
		local r = if i % 2 == 0 then 3.4 else 2.4
		s.bar("Spike", hx, hy, hx + math.cos(t) * r, hy + math.sin(t) * r, 2.6, 0.35, if i % 2 == 0 then Kit.YELLOW else Kit.WHITE, Kit.NEON)
	end
	local cubes = {
		{ -6, 13, 3, 1.3 }, { -8.2, 10, -1, 0.9 }, { -5, 16.5, -2.5, 1 }, { -1.5, 18, 1.5, 0.8 }, { -9, 6.5, 3.5, 1.1 },
		{ -4, 13.8, -5.5, 0.7 }, { -2, 15.2, 5.2, 1.2 }, { 4, 8.5, 6, 0.9 }, { 3, 9.8, -6, 1.1 }, { -7, 15.2, 0.8, 0.6 },
		{ 7.4, 17.8, 2.6, 0.8 }, { -10.4, 12.6, 1.2, 0.7 }, { 6.5, 10, 4, 0.6 }, { -3.4, 19.4, -1.4, 0.6 },
	}
	for i, c in cubes do
		s.box("Bit", c[1], c[2], c[3], c[4], c[4], c[4], Kit.CANDY[i % #Kit.CANDY + 1], {
			collide = false,
			rot = { i * 23 % 60, i * 41 % 90, i * 17 % 45 },
			anim = { kind = "bob", speed = 0.9 + i % 3 * 0.25, lift = 0.35, phase = i / 14 },
		})
	end
	-- a halo overhead
	for i = 0, 11 do
		local t = math.rad(i * 30)
		s.box("Halo", math.sin(t) * 8, 21, math.cos(t) * 8, 3.2, 0.3, 0.3, if i % 2 == 0 then Kit.PINK else Kit.AQUA,
			{ material = "Neon", collide = false, rot = { 0, i * 30, 0 }, anim = { kind = "spin", at = { 0, 21, 0 }, speed = 8 } })
	end
	if winter then
		-- snow on the steps, more on the side the mallet does not shake, and along the handle
		local roll = Frost.dice(131)
		for i = 0, 15 do
			local t = math.rad(i * 22.5 + roll(-5, 5))
			local ring = if i % 2 == 0 then { 9.7, 0.9 } else { 6.7, 1.8 }
			if math.abs(math.sin(t)) < 0.94 or ring[1] > 9 then
				s.box("StepSnow", math.sin(t) * ring[1], ring[2] + 0.12, math.cos(t) * ring[1], roll(2, 3.6), roll(0.24, 0.42), roll(1, 1.7), Winter.SNOW[i % 3 + 1],
					{ material = "Snow", collide = false, rot = { 0, math.deg(t), 0 } })
			end
		end
		-- the toy's Santa hat, knocked clean off
		Santa.draw(s, -6.4, 13.4, 2.6, 2.6, { kind = "bob", speed = 1.1, lift = 0.5 })
		s.bar("HandleSnow", 7.4, 12.3, 11, 9.2, 0, 0.5, Winter.SNOW[1], Frost.SNOWY)
	end
	return s.parts
end

function Center.props(add: (string, string, { any }) -> ())
	add("centerpiece_smash", "The big smash", draw(false))
	add("centerpiece_smash_winter", "The big smash", draw(true))
end

return Center
