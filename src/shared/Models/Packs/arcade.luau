-- Pocket Arcade: a whole cabinet with a face on its screen. The bar is a row of ten power blocks.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local case, trim = { 36, 30, 84 }, C.pink
	b.box(3.5, 4.8, 1.6, 0, 2.45, 0.08, case)
	b.pair("box", 0.26, 5.1, 1.95, 1.88, 2.5, -0.05, shade(case, 1.5))
	b.pair("box", 0.12, 5.16, 0.14, 1.88, 2.5, -1.02, trim, { lit = true }) -- the lit edges
	b.pair("box", 0.12, 0.12, 1.9, 1.88, 5.08, -0.05, trim, { lit = true })
	b.box(3.5, 0.75, 0.6, 0, 4.68, -0.62, C.cyan, { lit = true }) -- the sign, with a row of bulbs
	for i = 0, 4 do
		b.box(0.36, 0.36, 0.1, -1.2 + 0.6 * i, 4.68, -0.95, if i % 2 == 0 then C.ink else C.white, { rot = { 0, 0, 45 } })
	end
	b.box(3.2, 0.95, 0.2, 0, 3.72, -0.78, { 18, 14, 44 }) -- the screen and the face on it
	b.pair("box", 0.3, 0.44, 0.1, 0.6, 3.92, -0.9, C.lime, { lit = true })
	b.box(0.9, 0.16, 0.1, 0, 3.5, -0.9, C.lime, { lit = true })
	b.pair("box", 0.16, 0.16, 0.1, 0.53, 3.64, -0.9, C.lime, { lit = true })
	b.gauge({ y = 2.15, z = -0.74, w = 5, h = 1.25, frame = C.ink, rail = shade(case, 1.8), fill = { { 255, 70, 90 }, { 255, 110, 60 }, { 255, 150, 40 }, { 255, 196, 40 }, { 244, 236, 50 },
		{ 200, 255, 60 }, { 140, 255, 70 }, { 90, 255, 110 }, { 70, 255, 160 }, { 70, 255, 220 } }, deep = { 30, 22, 66 }, cells = 10, glow = trim })
	-- the desk: a stick and buttons
	b.box(3.5, 0.3, 1.2, 0, 0.8, -1, shade(case, 1.5), { rot = { -18, 0, 0 } })
	b.cyl("y", 0.6, 0.18, -1, 0.98, -1.5, C.steel, { metal = true, rot = { -30, 0, 10 } })
	b.ball(0.44, -1.02, 1.14, -1.78, C.red)
	for i, color in { C.lime, C.gold, C.cyan } do
		b.cyl("y", 0.24, 0.42, 0.05 + 0.55 * i, 0.92 + 0.08 * (i % 2), -1.2, color, { lit = true, rot = { -18, 0, 0 }, anim = { kind = "pulse", amp = 0.14, speed = 1, phase = i / 3 } })
	end
	b.pair("box", 0.5, 0.42, 0.14, 0.5, 0.4, -0.78, C.dark) -- coin slots
	b.pair("box", 0.09, 0.28, 0.1, 0.5, 0.4, -0.88, C.gold, { lit = true })
end
