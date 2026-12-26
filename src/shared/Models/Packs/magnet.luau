-- Magnet Satchel: a big horseshoe magnet over a satchel. The bar is the pull between its two ends.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local red = { 240, 48, 62 }
	b.slab(3.6, 3.2, 1.6, 0, 1.75, 0.08, 0.5, C.dark)
	b.slab(3.2, 1, 0.3, 0, 0.62, -0.8, 0.35, shade(C.dark, 1.35))
	b.pair("box", 0.34, 0.5, 0.2, 1, 0.62, -1, C.gold)
	-- the magnet's bow and legs
	b.ring("z", 2.05, 1, 0.9, 0, 2.7, -0.42, 10, { red }, { arc = 0.5 })
	b.ring("z", 2.05, 0.3, 0.98, 0, 2.7, -0.42, 10, { shade(red, 1.25) }, { arc = 0.5 })
	b.pair("box", 1.02, 0.6, 0.92, 2.06, 2.55, -0.42, red)
	b.box(1.5, 0.3, 0.3, 0, 4.72, 0.4, C.dark)
	b.gauge({ y = 1.9, z = -0.88, w = 4.7, h = 1.35, frame = C.ink, rail = C.dark, ends = false, fill = C.cyan, deep = { 26, 40, 78 }, metal = true })
	b.pair("box", 0.8, 1.9, 0.9, 2.62, 1.9, -1.2, C.steel, { metal = true }) -- its steel ends
	b.pair("box", 0.84, 0.26, 0.96, 2.62, 1.9, -1.2, C.white, { lit = true })
	-- a spark where the pull ends
	b.cap("gem", 0.62, 0, 1.9, -1.5, C.white, { flat = 0.3, anim = { kind = "pulse", amp = 0.16, speed = 2 } })
	b.cap("box", 0.12, 1.3, 0.14, 0, 1.9, -1.5, C.white, { lit = true })
	-- N and S
	for _, x in { -0.15, 0.15 } do
		b.box(0.12, 0.6, 0.08, -2.08 + x, 3.26, -0.98, C.white)
	end
	b.box(0.12, 0.64, 0.08, -2.08, 3.26, -0.98, C.white, { rot = { 0, 0, 24 } })
	for i = -1, 1 do
		b.box(0.42, 0.12, 0.08, 2.08, 3.26 + 0.24 * i, -0.98, C.white)
	end
	b.box(0.12, 0.3, 0.08, 1.93, 3.38, -0.98, C.white)
	b.box(0.12, 0.3, 0.08, 2.23, 3.14, -0.98, C.white)
	-- parts leaping in
	b.box(0.44, 0.44, 0.44, -0.6, 3.5, -0.9, C.gold, { rot = { 20, 30, 10 }, anim = { kind = "bob", amp = 0.18, speed = 0.7 } })
	b.box(0.36, 0.36, 0.36, 0.55, 3.75, -0.7, C.green, { rot = { 40, 10, 30 }, anim = { kind = "bob", amp = 0.16, speed = 0.9, phase = 0.4 } })
	b.box(0.3, 0.3, 0.3, 0.1, 3.15, -1, C.pink, { rot = { 10, 50, 30 }, anim = { kind = "bob", amp = 0.12, speed = 1.1, phase = 0.7 } })
end
