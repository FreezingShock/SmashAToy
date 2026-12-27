-- Infinite Black Hole, from its own game pass: it never fills. The bar bends into a small black hole that creeps on for ever.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local void, purple, pink, hot = { 8, 4, 18 }, { 150, 60, 255 }, { 255, 70, 200 }, { 255, 236, 180 }
	b.slab(3.3, 2.9, 1.3, 0, 1.55, 0.25, 0.7, { 26, 14, 58 })
	b.slab(3.5, 3.1, 0.2, 0, 1.55, -0.2, 0.75, purple, { lit = true })
	b.slab(3.1, 2.7, 0.4, 0, 1.55, -0.32, 0.6, { 18, 8, 44 })
	-- four claws hold it
	for _, s in { -1, 1 } do
		b.box(0.46, 1.3, 0.6, s * 1.35, 3.3, 0.1, { 62, 36, 130 }, { metal = true, rot = { 0, 0, s * -20 } })
		b.box(0.36, 0.9, 0.5, s * 1.7, 4.2, 0.1, { 62, 36, 130 }, { metal = true, rot = { 0, 0, s * 6 } })
		b.gem(0.34, s * 1.66, 4.75, 0.1, C.cyan)
	end
	-- the hole: a black ball, a bright rim and a tipped disc of light
	local y, z = 4.35, -0.35
	b.ball(1.9, 0, y, z, void)
	b.ring("z", 1.06, 0.16, 0.16, 0, y, z - 0.1, 18, { hot }, { lit = true })
	b.ring("z", 1.22, 0.14, 0.12, 0, y, z - 0.04, 18, { purple }, { lit = true })
	for i, d in { { 4.5, purple, 0.62, 0.05 }, { 3.7, pink, 0.4, 0.08 }, { 3, { 255, 150, 60 }, 0.2, 0.11 }, { 2.45, hot, 0, 0.14 } } do
		b.cyl("y", d[4], d[1], 0, y, z, d[2], { lit = true, clear = d[3], loose = true, rot = { -24, 0, -14 } })
	end
	-- everything it is swallowing
	local axis = { 0.22, 0.88, -0.4 }
	for i, color in { C.cyan, C.orange, C.lime, C.pink, C.gold, C.white, C.red } do
		local far = 1.75 + 0.14 * i
		b.box(0.16 + 0.05 * (i % 3), 0.16 + 0.05 * (i % 3), 0.16 + 0.05 * (i % 3), far, y - far * 0.25, z, color, { lit = true, rot = { 20 * i, 30 * i, 0 },
			anim = { kind = "turn", at = { 0, y, z }, axis = axis, speed = 150 - 12 * i, phase = i / 7 } })
	end
	b.gauge({ y = 1.6, z = -0.55, w = 5, h = 1.35, frame = void, rail = { 72, 36, 150 }, ends = false, fill = { 186, 70, 255 }, deep = { 20, 8, 46 }, glow = pink })
	b.pair("gem", 0.9, 2.74, 1.6, -1, purple, { flat = 0.5 })
	b.pair("gem", 0.5, 2.74, 1.6, -1.08, C.cyan, { flat = 0.8 })
	b.cap("cyl", "z", 0.1, 1.5, 0, 1.6, -1.14, pink, { lit = true })
	b.cap("cyl", "z", 0.14, 1.24, 0, 1.6, -1.16, hot, { lit = true })
	b.cap("cyl", "z", 0.18, 1.02, 0, 1.6, -1.18, void)
	-- the sign for infinity, under the bar
	b.ring("z", 0.36, 0.17, 0.16, 0.42, 0.1, -0.66, 10, { C.cyan }, { lit = true })
	b.ring("z", 0.36, 0.17, 0.16, -0.42, 0.1, -0.68, 10, { C.cyan }, { lit = true })
end
