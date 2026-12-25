-- Velvet Vault, for VIP Smashers. Three things, one above the other: a gold crown, a sign that says VIP, and the bar
-- between two gold posts with a velvet rope below it.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local velvet, gold = { 116, 32, 178 }, { 255, 200, 48 }
	local night, letter = { 44, 10, 72 }, { 255, 226, 120 }
	b.slab(3.8, 4.4, 1.6, 0, 2.25, 0.06, 0.8, velvet)
	-- the sign: a gold frame, a dark face, and letters that fill it
	local y = 3.72
	b.slab(4.2, 1.9, 0.5, 0, y, -0.7, 0.4, gold, { metal = true })
	b.slab(3.8, 1.5, 0.3, 0, y, -0.86, 0.28, night)
	local front, o = -1.08, { lit = true }
	b.box(0.3, 1.16, 0.16, -1.25, y, front, letter, { lit = true, rot = { 0, 0, 17 } })
	b.box(0.3, 1.16, 0.17, -0.91, y, front, letter, { lit = true, rot = { 0, 0, -17 } })
	b.box(0.32, 1.12, 0.16, 0.02, y, front, letter, o)
	b.box(0.32, 1.12, 0.16, 0.84, y, front, letter, o)
	b.box(0.82, 0.24, 0.15, 1.1, y + 0.44, front, letter, o)
	b.box(0.82, 0.24, 0.15, 1.1, y - 0.1, front, letter, o)
	b.box(0.28, 0.78, 0.14, 1.39, y + 0.17, front, letter, o)
	-- the crown, on top of the sign
	b.cyl("y", 0.42, 2, 0, 4.85, -0.1, gold, { metal = true })
	b.cyl("y", 0.5, 1.6, 0, 5.05, -0.1, shade(velvet, 1.3))
	for i = 0, 7 do
		local a = math.rad(i * 45)
		local x, z = math.sin(a) * 0.88, math.cos(a) * 0.88
		b.box(0.46, if i % 2 == 0 then 0.85 else 0.6, 0.15, x, 5.3, z - 0.1, gold, { metal = true, rot = { 0, i * 45, 0 } })
		if i % 2 == 0 then
			b.ball(0.3, x, 5.84, z - 0.1, C.red, { lit = true })
		end
	end
	b.gauge({ y = 1.72, z = -0.8, w = 5, h = 1.35, frame = { 84, 18, 130 }, rail = gold, ends = false, fill = { 255, 196, 30 }, deep = { 58, 14, 78 }, metal = true })
	b.pair("cyl", "y", 2.3, 0.62, 2.74, 1.65, -1.24, gold, { metal = true }) -- the posts and their rope
	b.pair("cyl", "y", 0.24, 0.95, 2.74, 0.5, -1.24, gold, { metal = true })
	b.pair("ball", 0.8, 2.74, 2.95, -1.24, gold, { metal = true })
	for i = 0, 8 do
		local x = -2.4 + 0.6 * i
		b.cyl("x", 0.66, 0.34, x, 0.26 + 0.063 * (x * x), -1.36, { 230, 30, 70 }, { rot = { 0, 0, math.deg(math.atan(0.126 * x)) } })
	end
	b.cap("star", 1.05, 0, 1.72, -1.5, { 255, 246, 180 }, C.white, { anim = { kind = "pulse", amp = 0.1, speed = 1.4 } })
	b.gem(0.22, 1.25, 5.75, -0.95, C.white, { anim = { kind = "pulse", amp = 0.6, speed = 0.6 } })
	b.gem(0.2, -1.95, 4.75, -1.05, C.white, { anim = { kind = "pulse", amp = 0.6, speed = 0.6, phase = 0.5 } })
end
