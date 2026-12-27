-- Dragon Hoard: a young dragon asleep on your back. The bar is the fire between its teeth.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local scale, belly, horn = { 214, 38, 62 }, { 255, 168, 64 }, { 255, 236, 190 }
	b.slab(3.6, 3.9, 1.6, 0, 1.95, 0.08, 0.9, scale)
	for row = 0, 1 do -- scales below the mouth
		for i = 0, 3 - row do
			b.wedge(0.7, 0.2, 0.62, (i - (3 - row) / 2) * 0.78, 0.68 - 0.44 * row, -0.84, if row == 0 then shade(scale, 1.2) else shade(scale, 0.8), { rot = { -90, 0, 0 } })
		end
	end
	-- the head: brow, eyes, horns, nostrils
	b.slab(3, 1.5, 1.7, 0, 3.75, -0.2, 0.55, shade(scale, 1.1))
	b.box(1.8, 0.62, 0.7, 0, 3.32, -1.2, shade(scale, 1.2))
	b.pair("cyl", "z", 0.1, 0.24, 0.45, 3.42, -1.56, C.ink)
	b.pair("ball", 0.74, 0.86, 3.98, -0.92, { 255, 226, 60 }, { lit = true })
	b.pair("box", 0.16, 0.5, 0.2, 0.84, 3.98, -1.22, C.ink)
	b.pair("box", 0.95, 0.28, 0.5, 0.86, 4.34, -1, shade(scale, 0.75), { rot = { 0, 0, 20 } })
	b.pair("cyl", "y", 0.7, 0.56, 1.25, 4.6, 0.1, horn, { rot = { 20, 0, -24 } })
	b.pair("cyl", "y", 0.6, 0.4, 1.52, 5.08, 0.28, horn, { rot = { 24, 0, -34 } })
	b.pair("cyl", "y", 0.45, 0.22, 1.84, 5.46, 0.46, belly, { lit = true, rot = { 24, 0, -40 } })
	for i = 0, 2 do -- spikes along the head
		b.gem(0.5 - 0.06 * i, 0, 4.62 - 0.12 * i, -0.5 + 0.5 * i, belly)
	end
	-- wings, swung up and away from the arms
	for i, long in { 2.5, 2.1, 1.6 } do
		b.pair("box", long, 0.2, 0.2, 1.5 + long * 0.42, 3.05 + 0.34 * (3 - i), -0.1 + 0.08 * i, shade(scale, 0.7), { rot = { 0, 14, 52 - 17 * i } })
		b.pair("box", long * 0.86, 0.56, 0.08, 1.55 + long * 0.4, 2.85 + 0.34 * (3 - i), -0.06 + 0.08 * i, belly, { rot = { 0, 14, 48 - 17 * i } })
	end
	b.gauge({ y = 2.02, z = -0.86, w = 4.9, h = 1.3, frame = shade(scale, 0.6), rail = shade(scale, 1.1), fill = { 255, 104, 16 }, deep = { 62, 14, 30 }, glow = { 255, 190, 50 } })
	for i = 0, 6 do -- teeth over both rails
		local x = -2.1 + 0.7 * i
		b.gem(0.32, x, 2.72, -1.58, horn, { lit = false, flat = 0.6 })
		if i < 6 then
			b.gem(0.28, x + 0.35, 1.32, -1.58, horn, { lit = false, flat = 0.6 })
		end
	end
	b.cap("gem", 0.86, 0, 2.02, -1.5, { 255, 60, 20 }, { flat = 0.3, anim = { kind = "pulse", amp = 0.12, speed = 2.4 } })
	b.cap("gem", 0.56, 0.04, 2.02, -1.56, { 255, 214, 60 }, { flat = 0.4, anim = { kind = "pulse", amp = 0.16, speed = 3 } })
	b.cap("gem", 0.24, 0.1, 2.02, -1.62, C.white, { flat = 0.6 })
	b.pair("ball", 0.3, 0.5, 3.6, -1.72, { 255, 200, 90 }, { lit = true, clear = 0.2, anim = { kind = "bob", amp = 0.14, speed = 0.6 } }) -- warm breath
end
