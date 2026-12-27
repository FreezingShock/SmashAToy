-- Star Forge: the last bag there is to buy. A small sun turns inside golden rings, and a star rides the bar.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local night, gold, glow, sun = { 48, 22, 122 }, { 255, 190, 40 }, { 190, 110, 255 }, { 255, 224, 90 }
	b.slab(3.8, 3.6, 1.6, 0, 1.8, 0.08, 0.8, night)
	b.slab(4, 3.8, 0.24, 0, 1.8, -0.42, 0.85, gold, { metal = true })
	b.slab(3.5, 3.3, 0.4, 0, 1.8, -0.58, 0.7, { 32, 14, 84 })
	b.pair("box", 0.6, 1.2, 1.2, 1.7, 3.5, 0, gold, { metal = true, rot = { 0, 0, -14 } }) -- the arms of the forge
	b.pair("gem", 0.6, 1.86, 4.15, 0, C.cyan)
	b.cyl("y", 0.4, 1.8, 0, 3.55, 0, gold, { metal = true })
	b.cyl("y", 0.2, 1.4, 0, 3.8, 0, glow, { lit = true })
	-- the sun and its rings
	local y = 5
	b.ball(1.5, 0, y, -0.1, { 255, 150, 30 }, { lit = true, light = { 12, 1 }, anim = { kind = "pulse", amp = 0.05, speed = 0.8 } })
	b.star(1.5, 0, y, -0.72, sun, nil, { anim = { kind = "turn", at = { 0, y, -0.72 }, axis = { 0, 0, 1 }, speed = 25 } })
	b.ring("z", 1.35, 0.2, 0.3, 0, y, -0.1, 14, { gold }, { metal = true, speed = 30, tilt = { 0, 24, 0 } })
	b.ring("y", 1.7, 0.16, 0.16, 0, y, -0.1, 14, { C.cyan, glow }, { lit = true, speed = 70, tilt = { 24, 0, 16 } })
	b.ring("y", 1.95, 0.12, 0.14, 0, y, -0.1, 12, { C.pink }, { lit = true, speed = -50, tilt = { 10, 0, -26 } })
	b.gauge({ y = 1.9, z = -0.8, w = 5, h = 1.35, frame = night, rail = gold, fill = { 255, 170, 20 }, deep = { 52, 22, 96 }, metal = true, glow = C.cyan })
	for i = -2, 2 do -- a crown along the top rail
		b.gem(if i == 0 then 0.6 else 0.42, i * 1.18, 2.82, -1.42, if i % 2 == 0 then C.pink else C.cyan, { flat = 0.6 })
	end
	b.cap("star", 1.1, 0, 1.9, -1.5, { 255, 246, 170 }, C.white, { anim = { kind = "pulse", amp = 0.1, speed = 1.6 } })
	b.star(0.72, 0, 0.55, -0.86, sun, C.white)
	b.pair("gem", 0.34, 0.95, 0.5, -0.84, glow, { flat = 0.6 })
	for i = 1, 5 do -- cubes adrift round the forge
		b.box(0.3, 0.3, 0.3, 2.6, 4.2, -0.4, if i % 2 == 0 then C.cyan else sun, { lit = true, rot = { 30, 40, 0 }, anim = { kind = "turn", at = { 0, 4.2, -0.4 }, axis = { -0.25, 1, 0 }, speed = 36, phase = i / 5 } })
	end
end
