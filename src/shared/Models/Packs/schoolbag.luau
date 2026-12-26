-- School Pack: a round-topped pack with a ruler across it. The bar is a pencil that grows.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local blue, deep = C.blue, shade(C.blue, 0.72)
	b.slab(3.8, 4.3, 1.6, 0, 2.2, 0.05, 1, blue)
	b.slab(3.3, 3.8, 0.4, 0, 2.2, -0.75, 0.85, shade(blue, 1.14))
	b.pair("cyl", "y", 1.7, 1, 1.95, 1.1, 0.2, deep) -- side pockets
	b.pair("ball", 1, 1.95, 1.95, 0.2, deep)
	b.pair("cyl", "y", 0.2, 1.06, 1.95, 1.8, 0.2, C.gold)
	b.cyl("y", 1.6, 0.26, 2.05, 2.7, 0.2, C.green) -- a ruler and a brush in one
	b.ball(0.5, 2.05, 3.55, 0.2, C.pink)
	b.slab(2.9, 1.1, 0.5, 0, 0.72, -1.05, 0.4, deep) -- front pocket
	b.box(2.3, 0.14, 0.12, 0, 0.98, -1.33, C.gold)
	b.ball(0.26, 1.05, 0.86, -1.38, C.gold)
	b.ring("x", 0.42, 0.2, 0.26, 0, 4.45, 0.2, 8, { deep }) -- the loop on top
	b.gauge({ y = 2.4, z = -0.95, w = 4.9, h = 1.3, frame = { 255, 224, 130 }, rail = { 255, 236, 160 }, ends = false, fill = { 255, 196, 20 }, deep = { 36, 44, 96 } })
	for i = 0, 10 do -- the ruler's marks
		local tall = if i % 5 == 0 then 0.24 else 0.14
		b.box(0.07, tall, 0.06, -2.4 + 0.48 * i, 3.35 - tall / 2, -1.64, C.ink)
	end
	b.cyl("x", 0.5, 1.1, -2.72, 2.4, -1.42, C.pink) -- the rubber
	b.cyl("x", 0.26, 1.2, -2.42, 2.4, -1.42, C.steel, { metal = true })
	b.cap("cyl", "x", 0.2, 0.98, 0.08, 2.4, -1.4, { 255, 226, 176 })
	b.cap("cyl", "x", 0.18, 0.72, 0.26, 2.4, -1.4, { 255, 226, 176 })
	b.cap("cyl", "x", 0.16, 0.46, 0.42, 2.4, -1.4, { 255, 226, 176 })
	b.cap("cyl", "x", 0.16, 0.24, 0.56, 2.4, -1.4, C.ink)
	-- badges, and a keyring hanging off the pocket
	b.cyl("z", 0.16, 0.7, -0.95, 3.72, -1, C.green)
	b.cyl("z", 0.2, 0.36, -0.95, 3.72, -1, C.white)
	b.star(0.6, 0.95, 3.72, -1, C.pink, C.white)
	b.gem(0.36, -1.2, 0.2, -1.36, C.cyan, { anim = { kind = "bob", amp = 0.04, speed = 0.8 } })
end
