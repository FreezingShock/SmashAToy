-- Rocket Hauler: two boosters and a fuel gauge. A small rocket flies along the bar.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local white, red = { 238, 240, 250 }, { 255, 70, 60 }
	b.slab(2.7, 3.6, 1.5, 0, 2.3, 0.12, 0.5, C.dark)
	b.slab(2.2, 1, 0.4, 0, 3.72, -0.72, 0.3, shade(C.dark, 1.4))
	for _, s in { -1, 1 } do
		local x = s * 1.5
		b.cyl("y", 3, 1.35, x, 2.3, 0.05, white)
		b.cyl("y", 0.3, 1.45, x, 3.5, 0.05, red)
		b.cyl("y", 0.14, 1.5, x, 1.1, 0.05, C.cyan, { lit = true })
		b.cone("y", 1.35, 1.25, x, 3.78, 0.05, 5, red)
		b.cyl("y", 0.4, 1.05, x, 0.66, 0.05, C.dark, { metal = true })
		b.cyl("y", 0.3, 1.3, x, 0.36, 0.05, C.steel, { metal = true })
		-- its flame
		b.cyl("y", 0.55, 0.95, x, 0, 0.05, { 255, 130, 30 }, { lit = true, loose = true, anim = { kind = "pulse", amp = 0.1, speed = 3, phase = s * 0.2 } })
		b.ball(0.85, x, -0.3, 0.05, { 255, 90, 30 }, { lit = true, loose = true, anim = { kind = "pulse", amp = 0.16, speed = 3.4, phase = s * 0.2 } })
		b.ball(0.5, x, -0.66, 0.05, { 255, 220, 90 }, { lit = true, loose = true, anim = { kind = "bob", amp = 0.12, speed = 3.7, phase = s * 0.3 } })
		b.box(0.7, 1.1, 0.16, s * 2.4, 1.05, 0.2, red, { rot = { 0, 0, s * -24 } }) -- a fin
	end
	b.gauge({ y = 2.28, z = -0.72, w = 4.9, h = 1.35, frame = C.ink, rail = C.steel, ends = red, fill = { 255, 150, 30 }, deep = { 44, 26, 56 }, metal = true, glow = { 255, 170, 60 } })
	-- the rocket
	b.cap("cyl", "x", 0.8, 0.66, -0.02, 2.28, -1.3, white)
	b.cap("cyl", "x", 0.18, 0.52, 0.46, 2.28, -1.3, red)
	b.cap("cyl", "x", 0.16, 0.3, 0.62, 2.28, -1.3, red)
	b.cap("cyl", "z", 0.6, 0.28, 0.1, 2.28, -1.32, C.cyan, { lit = true })
	b.cap("box", 0.4, 1.1, 0.14, -0.3, 2.28, -1.3, C.ink)
	b.cap("gem", 0.42, -0.62, 2.28, -1.3, { 255, 226, 90 }, { flat = 0.5, anim = { kind = "pulse", amp = 0.2, speed = 4 } })
	for i = 0, 5 do -- the hazard stripe
		b.box(0.24, 0.42, 0.1, -0.9 + 0.36 * i, 0.78, -0.68, if i % 2 == 0 then C.gold else C.ink, { rot = { 0, 0, -24 } })
	end
end
