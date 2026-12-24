-- Vacuum Pack: a humming dust tank with a hose. The bar is its clear tube, filling with crumbs.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local shell, glow = { 128, 70, 236 }, C.cyan
	b.cyl("y", 2.9, 3, 0, 1.75, 0, shell)
	b.box(2.6, 3.2, 0.6, 0, 1.85, 0.58, shade(shell, 0.7))
	b.cyl("y", 0.34, 3.2, 0, 0.32, 0, C.ink)
	b.cyl("y", 0.12, 3.26, 0, 0.56, 0, glow, { lit = true })
	b.cyl("y", 0.34, 3.2, 0, 3.2, 0, C.ink)
	b.cyl("y", 0.12, 3.26, 0, 2.98, 0, glow, { lit = true })
	b.cyl("y", 0.5, 2.7, 0, 3.6, 0, shade(shell, 1.2)) -- the motor's dome
	b.cyl("y", 0.4, 2.2, 0, 4, 0, shade(shell, 1.2))
	b.cyl("y", 0.3, 1.5, 0, 4.3, 0, shade(shell, 1.3))
	b.cyl("y", 0.2, 1, 0, 4.52, 0, C.pink, { lit = true })
	for i = 0, 3 do -- a fan turning on top
		b.box(1.9, 0.1, 0.34, 0, 4.72, 0, C.white, { rot = { 18, i * 45, 0 }, anim = { kind = "turn", at = { 0, 4.72, 0 }, axis = { 0, 1, 0 }, speed = 420 } })
	end
	b.ball(0.5, 0, 4.76, 0, C.gold)
	b.ring("z", 1.42, 0.52, 0.52, 1.75, 2.05, 0.35, 11, { C.ink, C.dark }, { arc = 0.62, from = -110 }) -- the hose
	b.cyl("x", 0.9, 0.7, 1.5, 0.55, 0.35, C.orange)
	b.gauge({ y = 1.85, z = -1.22, w = 4.8, h = 1.3, frame = shade(shell, 0.5), rail = shade(shell, 1.25), ends = false, fill = { 40, 214, 255 }, deep = { 34, 20, 84 } })
	b.pair("cyl", "x", 0.6, 1.85, 2.6, 1.85, -1.4, C.steel, { metal = true })
	b.pair("cyl", "x", 0.2, 1.95, 2.42, 1.85, -1.4, C.pink, { lit = true })
	-- crumbs of toys tumbling along with the dust
	b.cap("box", 0.4, 0.4, 0.3, -0.05, 2.12, -1.6, C.gold, { rot = { 0, 0, 20 }, lit = true, anim = { kind = "bob", amp = 0.1, speed = 1.3 } })
	b.cap("box", 0.32, 0.32, 0.3, 0.1, 1.62, -1.6, C.pink, { rot = { 0, 0, 50 }, lit = true, anim = { kind = "bob", amp = 0.12, speed = 1.7, phase = 0.4 } })
	b.cap("box", 0.24, 0.24, 0.3, 0.34, 1.95, -1.6, C.white, { rot = { 0, 0, 35 }, lit = true, anim = { kind = "bob", amp = 0.14, speed = 1.1, phase = 0.7 } })
	b.pair("cyl", "z", 0.2, 0.3, 0.5, 0.75, -1.45, C.lime, { lit = true, anim = { kind = "pulse", amp = 0.2, speed = 0.9 } })
end
