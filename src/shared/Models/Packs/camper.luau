-- Camper Pack: a week in the woods. The bar is a fire that creeps along between two logs.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local cloth, dark = { 28, 160, 146 }, { 18, 84, 86 }
	b.slab(3.6, 3.5, 1.6, 0, 2.4, 0.05, 0.6, cloth)
	b.slab(3.9, 1, 1.9, 0, 3.95, 0, 0.4, { 255, 122, 60 }) -- the lid
	b.box(3.3, 0.16, 0.12, 0, 3.72, -0.98, C.gold)
	b.pair("box", 0.3, 0.9, 0.16, 1.1, 3.55, -1, dark)
	b.pair("box", 0.46, 0.3, 0.22, 1.1, 3.2, -1.04, C.gold, { metal = true })
	-- the sleeping roll under it
	b.cyl("x", 4.2, 1.15, 0, 0.42, 0.02, { 255, 92, 110 })
	b.pair("cyl", "x", 0.12, 0.8, 2.08, 0.42, 0.02, C.cream)
	b.pair("cyl", "x", 0.16, 0.42, 2.09, 0.42, 0.02, { 255, 92, 110 })
	b.pair("cyl", "x", 0.26, 1.24, 1.2, 0.42, 0.02, dark)
	-- a tent on top, a lantern and a mug at the sides
	b.wedge(1.9, 0.95, 0.75, -0.38, 4.9, 0.1, { 120, 230, 90 }, { rot = { 0, 90, 0 } })
	b.wedge(1.9, 0.95, 0.75, 0.37, 4.9, 0.1, { 96, 200, 76 }, { rot = { 0, -90, 0 } })
	b.wedge(0.1, 0.66, 0.42, 0, 4.78, -0.9, C.ink, { rot = { 0, 90, 0 } })
	b.cyl("y", 0.8, 0.62, 2.3, 2.6, 0.2, { 255, 214, 90 }, { lit = true, light = { 9, 0.8 }, anim = { kind = "pulse", amp = 0.05, speed = 0.8 } })
	b.cyl("y", 0.24, 0.84, 2.3, 3.1, 0.2, C.ink)
	b.cyl("y", 0.24, 0.84, 2.3, 2.1, 0.2, C.ink)
	b.ring("z", 0.3, 0.1, 0.1, 2.3, 3.3, 0.2, 6, { C.steel }, { arc = 0.5 })
	b.cyl("y", 0.8, 0.8, -2.25, 2.3, 0.2, C.blue)
	b.cyl("y", 0.12, 0.86, -2.25, 2.7, 0.2, C.white)
	b.gauge({ y = 2.12, z = -0.78, w = 4.8, h = 1.25, frame = { 74, 42, 30 }, rail = false, ends = false, fill = { 255, 96, 24 }, deep = { 52, 26, 34 } })
	for _, y in { 2.95, 1.29 } do -- the logs
		b.cyl("x", 5.5, 0.52, 0, y, -1.3, C.wood)
		b.pair("cyl", "x", 0.06, 0.4, 2.77, y, -1.3, { 240, 196, 130 })
		b.box(0.9, 0.08, 0.5, -1.4, y + 0.06, -1.33, shade(C.wood, 0.7))
		b.box(0.7, 0.08, 0.5, 1.2, y - 0.06, -1.33, shade(C.wood, 0.7))
	end
	-- the flames at its front
	b.cap("gem", 0.86, 0, 2.14, -1.42, { 255, 190, 40 }, { flat = 0.3, anim = { kind = "pulse", amp = 0.12, speed = 2.6 } })
	b.cap("gem", 0.56, 0.06, 2.06, -1.48, { 255, 240, 120 }, { flat = 0.4, anim = { kind = "pulse", amp = 0.16, speed = 3.1 } })
	b.cap("gem", 0.3, 0.1, 2, -1.54, { 255, 250, 200 }, { flat = 0.6 })
	b.cap("gem", 0.24, -0.2, 2.9, -1.62, { 255, 170, 40 }, { anim = { kind = "bob", amp = 0.22, speed = 1.4 } })
end
