-- Robo Hauler: a robot that rides along and holds its own gauge. Its chest lights up in twelve steps.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local shell, joint, eye = { 240, 244, 252 }, { 70, 76, 108 }, C.cyan
	b.slab(3.4, 2.9, 1.6, 0, 1.6, 0.08, 0.6, shell)
	b.box(3.46, 0.24, 1.66, 0, 0.5, 0.08, C.orange)
	b.slab(2.1, 0.7, 0.3, 0, 0.6, -0.76, 0.3, joint)
	for i, color in { C.red, C.gold, C.lime } do
		b.cyl("z", 0.14, 0.32, -1.05 + 0.52 * i, 0.6, -0.95, color, { lit = true, anim = { kind = "pulse", amp = 0.2, speed = 0.8, phase = i / 3 } })
	end
	-- the head
	b.cyl("y", 0.4, 1, 0, 3.15, 0, joint)
	b.slab(3.1, 1.75, 1.7, 0, 4.1, -0.1, 0.6, shell)
	b.slab(2.5, 1.15, 0.3, 0, 4.06, -0.9, 0.42, { 22, 24, 52 })
	b.pair("cyl", "z", 0.14, 0.62, 0.62, 4.12, -1.04, eye, { lit = true })
	b.pair("cyl", "z", 0.18, 0.26, 0.54, 4.2, -1.06, C.white, { lit = true })
	b.box(0.5, 0.12, 0.12, 0, 3.76, -1.04, eye, { lit = true })
	b.pair("cyl", "x", 0.36, 0.9, 1.68, 4.1, -0.1, C.orange)
	b.pair("cyl", "x", 0.46, 0.46, 1.7, 4.1, -0.1, eye, { lit = true })
	b.cyl("y", 0.6, 0.16, 0, 5.2, -0.1, joint)
	b.ball(0.46, 0, 5.56, -0.1, C.red, { lit = true, anim = { kind = "pulse", amp = 0.2, speed = 1 } })
	b.gauge({ y = 2, z = -0.78, w = 5, h = 1.25, frame = joint, rail = shell, ends = false, cells = 12, fill = { 60, 226, 255 }, deep = { 20, 30, 66 }, glow = C.orange })
	-- its arms come round and hold the ends
	b.pair("ball", 0.9, 1.95, 2.6, -0.25, C.orange)
	b.pair("cyl", "y", 1, 0.5, 2.32, 2.35, -0.6, joint, { rot = { 50, 0, 40 } })
	b.pair("box", 0.66, 1.75, 0.7, 2.78, 2, -1.24, shell)
	b.pair("box", 0.7, 0.24, 0.74, 2.78, 2, -1.24, C.orange)
	b.pair("box", 0.8, 0.3, 0.4, 2.56, 2.66, -1.5, joint) -- fingers over the front
	b.pair("box", 0.8, 0.3, 0.4, 2.56, 1.34, -1.5, joint)
	b.pair("cyl", "y", 0.5, 0.8, 0.85, 0.05, 0, joint) -- feet
	b.pair("box", 1, 0.3, 1.2, 0.85, -0.3, -0.1, C.orange)
end
