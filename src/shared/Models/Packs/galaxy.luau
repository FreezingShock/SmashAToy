-- Galaxy Pack: a window into space with planets going round it. A ringed planet rides the bar.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local night, glow, pink = { 44, 26, 116 }, { 176, 104, 255 }, { 255, 84, 230 }
	b.slab(3.8, 4.4, 1.6, 0, 2.3, 0.06, 1.2, night)
	b.slab(4, 4.6, 0.2, 0, 2.3, -0.5, 1.25, glow, { lit = true })
	b.slab(3.6, 4.2, 0.5, 0, 2.3, -0.62, 1.05, { 24, 12, 66 })
	-- the spiral at the top
	b.cyl("z", 0.12, 1.5, 0, 3.62, -0.9, { 96, 50, 214 }, { lit = true })
	b.cyl("z", 0.18, 1, 0, 3.62, -0.9, pink, { lit = true })
	b.cyl("z", 0.24, 0.5, 0, 3.62, -0.9, C.white, { lit = true })
	b.ring("z", 0.98, 0.14, 0.12, 0, 3.62, -0.96, 6, { C.cyan }, { lit = true, gap = 0.6, speed = 60 })
	for i, at in { { -1.35, 3.3 }, { 1.3, 3.95 }, { -1.2, 0.75 }, { 1.35, 0.9 }, { 0.5, 0.55 }, { -0.4, 0.95 }, { 1.4, 3.1 } } do
		b.gem(0.16 + 0.06 * (i % 3), at[1], at[2], -0.92, if i % 2 == 0 then C.white else C.gold, { flat = 0.6, anim = { kind = "pulse", amp = 0.45, speed = 0.5, phase = i * 0.21 } })
	end
	b.gauge({ y = 2.05, z = -0.88, w = 4.9, h = 1.3, frame = night, rail = { 110, 60, 220 }, ends = false, fill = pink, deep = { 30, 16, 74 }, glow = C.cyan })
	b.pair("ball", 0.95, 2.72, 2.05, -1.25, { 86, 50, 200 })
	b.pair("cyl", "x", 0.12, 1.05, 2.72, 2.05, -1.25, C.cyan, { lit = true })
	b.cap("ball", 0.9, 0, 2.05, -1.32, C.gold)
	b.cap("cyl", "y", 0.08, 1.36, 0, 2.05, -1.32, C.cyan, { lit = true, rot = { 16, 0, -20 } })
	-- planets going round the whole pack
	for i, color in { C.orange, C.cyan, C.lime } do
		b.ball(0.32 + 0.1 * i, 2.5, 3.9, -0.6, color, { anim = { kind = "turn", at = { 0, 3.9, -0.6 }, axis = { 0.35, 1, 0.1 }, speed = 48, phase = i / 3 } })
	end
	b.star(0.5, 0, 0.62, -0.95, C.gold, C.white)
end
