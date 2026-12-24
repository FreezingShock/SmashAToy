-- Treasure Trunk: a pirate chest that will not shut. The bar is a row of gold coins.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local wood, dark = { 150, 84, 42 }, { 104, 56, 30 }
	b.box(4, 2.5, 1.75, 0, 1.4, 0, wood)
	for i = 0, 2 do
		b.box(4.04, 0.08, 1.79, 0, 0.75 + 0.62 * i, 0, dark)
	end
	b.pair("box", 0.5, 2.62, 1.9, 1.75, 1.4, 0, C.gold, { metal = true })
	b.box(4.2, 0.34, 1.92, 0, 0.18, 0, C.gold, { metal = true })
	-- the lid, tipped back
	b.cyl("x", 3.9, 1.85, 0, 3.75, 0.42, wood, { rot = { -18, 0, 0 } })
	b.pair("cyl", "x", 0.5, 2.02, 1.75, 3.75, 0.42, C.gold, { metal = true })
	b.cyl("x", 0.7, 2.02, 0, 3.75, 0.42, C.gold, { metal = true })
	b.box(3.3, 0.36, 1.3, 0, 2.78, -0.1, { 255, 226, 90 }, { lit = true }) -- light from inside
	for i = 0, 6 do -- the heap
		local x = -1.4 + 0.47 * i
		b.cyl("z", 0.18, 0.66, x, 2.95 + 0.14 * (i % 2), -0.72 + 0.1 * (i % 3), if i % 2 == 0 then C.gold else { 255, 226, 110 }, { rot = { 25 * (i % 3) - 20, 0, 0 } })
	end
	b.gem(0.56, -0.95, 3.3, -0.72, C.red, { flat = 0.7 })
	b.gem(0.5, 0.95, 3.32, -0.7, C.cyan, { flat = 0.7 })
	b.gem(0.44, 0.1, 3.42, -0.7, C.green, { flat = 0.7 })
	b.pair("ring", "x", 0.42, 0.16, 0.18, 2.16, 1.7, 0, 8, { C.gold }, { metal = true })
	b.gauge({ y = 1.52, z = -0.9, w = 5.1, h = 1.2, frame = { 122, 44, 30 }, rail = C.gold, fill = { 255, 206, 40 }, heart = { 255, 240, 150 }, deep = { 62, 24, 34 }, cells = 5, cell = "coin", metal = true })
	for _, x in { -1, 1 } do -- a gem in each corner
		b.gem(0.44, x * 2.74, 2.28, -1.6, C.red, { flat = 0.5 })
		b.gem(0.44, x * 2.74, 0.76, -1.6, C.cyan, { flat = 0.5 })
	end
	b.slab(0.8, 0.8, 0.3, 0, 2.62, -1.36, 0.25, C.gold, { metal = true }) -- the lock
	b.cyl("z", 0.36, 0.3, 0, 2.7, -1.36, C.ink)
	b.gem(0.2, -1.5, 3.75, -0.95, C.white, { anim = { kind = "pulse", amp = 0.6, speed = 0.7 } })
	b.gem(0.2, 1.45, 3.65, -0.95, C.white, { anim = { kind = "pulse", amp = 0.6, speed = 0.7, phase = 0.5 } })
end
