-- Lunchbox: a tin box with a flask on its side. The bar is a carton window full of juice.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	b.slab(4, 3.7, 1.6, 0, 2.05, 0.05, 0.55, C.red)
	b.slab(3.5, 3.2, 0.3, 0, 2.05, -0.8, 0.45, shade(C.red, 1.12))
	b.box(4.12, 0.2, 1.72, 0, 3.3, 0.05, C.gold) -- where it opens
	b.box(4.12, 0.2, 1.72, 0, 0.62, 0.05, C.gold)
	b.pair("box", 0.5, 0.7, 0.26, 1.2, 3.3, -0.92, C.steel, { metal = true }) -- latches
	b.pair("box", 0.3, 0.24, 0.2, 1.2, 3.14, -1.08, C.gold)
	b.pair("cyl", "y", 0.8, 0.34, 0.85, 4.2, 0.05, C.steel, { metal = true }) -- handle
	b.cyl("x", 2.3, 0.46, 0, 4.62, 0.05, C.gold)
	b.pair("ball", 0.5, 1.12, 4.62, 0.05, C.gold)
	b.cyl("x", 1.1, 0.56, 0, 4.62, 0.05, C.red)
	-- the flask
	b.cyl("y", 2, 1, 2.45, 1.5, 0.3, C.blue)
	b.cyl("y", 0.24, 1.08, 2.45, 2.42, 0.3, C.white)
	b.cyl("y", 0.24, 1.08, 2.45, 0.7, 0.3, C.white)
	b.cyl("y", 0.6, 0.8, 2.45, 2.85, 0.3, C.gold)
	b.ball(0.62, 2.45, 3.12, 0.3, C.gold)
	b.gauge({ y = 1.98, z = -0.92, w = 4.6, h = 1.35, frame = C.white, rail = C.white, ends = C.gold, fill = { 255, 128, 40 }, deep = { 104, 40, 66 } })
	-- bubbles riding the top of the juice, and a bent straw
	b.cap("ball", 0.34, -0.1, 2.28, -1.5, { 255, 214, 120 }, { lit = true })
	b.cap("ball", 0.24, -0.34, 1.68, -1.5, { 255, 214, 120 }, { lit = true })
	b.cap("ball", 0.2, -0.02, 1.86, -1.52, { 255, 236, 180 }, { lit = true })
	b.cyl("y", 1.5, 0.26, -2.1, 3.3, -1.25, C.white, { rot = { 0, 0, 8 } })
	b.cyl("y", 0.3, 0.29, -2.06, 3.05, -1.25, C.pink, { rot = { 0, 0, 8 } })
	b.cyl("y", 0.3, 0.29, -2.15, 3.65, -1.25, C.pink, { rot = { 0, 0, 8 } })
	b.cyl("x", 0.8, 0.26, -2.5, 4.05, -1.25, C.white, { rot = { 0, 0, -14 } })
	b.star(0.6, 0, 0.52, -1.02, C.gold, C.white)
end
