-- Core Reactor: a bottled star in a cage of coils. The bar is its charge.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local steel, plasma, hot = { 62, 70, 104 }, { 120, 255, 60 }, { 230, 255, 120 }
	b.slab(3.5, 4.1, 1, 0, 2.1, 0.38, 0.5, steel, { metal = true })
	b.cyl("y", 3.5, 1.9, 0, 2.2, -0.1, plasma, { lit = true, light = { 10, 0.9 } }) -- the core
	b.cyl("y", 3.55, 2.2, 0, 2.2, -0.1, { 200, 255, 170 }, { clear = 0.7 })
	for _, y in { 0.35, 3.05, 4 } do
		b.cyl("y", 0.36, 2.7, 0, y, -0.1, C.dark, { metal = true })
		b.cyl("y", 0.12, 2.78, 0, y, -0.1, C.gold)
	end
	b.cyl("y", 0.4, 2.1, 0, 4.38, -0.1, steel, { metal = true })
	b.cyl("y", 0.3, 1.4, 0, 4.7, -0.1, C.gold)
	b.ball(0.9, 0, 5, -0.1, hot, { lit = true, anim = { kind = "pulse", amp = 0.12, speed = 1.2 } })
	b.pair("cyl", "y", 3.6, 0.62, 1.55, 2.2, 0, C.gold) -- pipes
	for _, y in { 0.7, 3.3, 3.75 } do
		b.pair("cyl", "y", 0.3, 0.82, 1.55, y, 0, C.dark, { metal = true })
	end
	b.pair("ball", 0.7, 1.55, 4.02, 0, C.red, { lit = true, anim = { kind = "pulse", amp = 0.14, speed = 1 } })
	b.gauge({ y = 1.88, z = -0.95, w = 4.9, h = 1.3, frame = C.ink, rail = false, ends = C.steel, fill = { 110, 255, 50 }, deep = { 20, 48, 40 }, metal = true, glow = plasma })
	for i = 0, 9 do -- hazard stripes for rails
		for _, y in { 2.7, 1.06 } do
			b.box(0.53, 0.3, 0.46, -2.4 + 0.533 * i, y, -1.38, if i % 2 == 0 then C.gold else C.ink)
		end
	end
	b.cap("ball", 0.95, 0, 1.88, -1.38, hot, { lit = true, anim = { kind = "pulse", amp = 0.1, speed = 2 } })
	b.cap("ring", "z", 0.72, 0.12, 0.12, 0, 1.88, -1.62, 8, { C.white }, { lit = true, gap = 0.7 })
	-- two rings racing round the top
	b.ring("y", 1.95, 0.16, 0.2, 0, 3.5, -0.1, 12, { hot, plasma }, { lit = true, speed = 90, tilt = { 14, 0, 8 } })
	b.ring("y", 2.25, 0.14, 0.16, 0, 3.5, -0.1, 12, { C.cyan }, { lit = true, speed = -60, tilt = { -16, 0, -10 } })
end
