-- Prism Pack, for Roblox Plus and Premium members: ice white, with a turning diamond. The bar is a rainbow.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local ice, edge, deep = { 226, 240, 255 }, { 120, 220, 255 }, { 52, 70, 150 }
	b.slab(3.7, 3.7, 1.6, 0, 1.9, 0.08, 0.7, ice)
	b.slab(3.9, 3.9, 0.22, 0, 1.9, -0.4, 0.75, edge, { lit = true })
	b.slab(3.5, 3.5, 0.4, 0, 1.9, -0.56, 0.62, { 244, 250, 255 })
	-- the diamond in its claws
	local spin = { kind = "turn", at = { 0, 4.95, 0 }, axis = { 0, 1, 0 }, speed = 40 }
	b.box(1.35, 1.35, 1.35, 0, 5.1, 0, { 120, 226, 255 }, { lit = true, clear = 0.25, rot = { 45, 0, 35.26 }, anim = spin })
	b.box(1.36, 1.36, 1.36, 0, 5.1, 0, { 226, 190, 255 }, { lit = true, clear = 0.55, rot = { -45, 0, 35.26 }, anim = spin })
	b.box(0.78, 0.78, 0.78, 0, 5.1, 0, C.white, { lit = true, rot = { 45, 0, 35.26 }, anim = spin })
	b.cyl("y", 0.36, 1.5, 0, 3.85, 0, C.steel, { metal = true })
	b.pair("box", 0.24, 1, 0.4, 0.86, 4.3, 0, C.steel, { metal = true, rot = { 0, 0, -28 } })
	b.gauge({ y = 1.95, z = -0.78, w = 5, h = 1.35, frame = deep, rail = C.white, ends = false, cells = 8, fill = { { 255, 70, 100 }, { 255, 140, 50 }, { 255, 216, 50 }, { 130, 255, 90 }, { 60, 240, 190 },
		{ 70, 190, 255 }, { 140, 120, 255 }, { 255, 100, 230 } }, deep = { 34, 38, 96 }, glow = edge })
	b.pair("box", 0.95, 0.95, 0.6, 2.74, 1.95, -1.25, { 150, 210, 255 }, { rot = { 0, 0, 45 } })
	b.pair("box", 0.6, 0.6, 0.7, 2.74, 1.95, -1.27, { 255, 120, 226 }, { lit = true, rot = { 0, 0, 45 } })
	b.pair("box", 0.3, 0.3, 0.8, 2.74, 1.95, -1.29, C.white, { lit = true, rot = { 0, 0, 45 } })
	for i = -1, 1 do
		b.gem(if i == 0 then 0.5 else 0.34, i * 0.75, 0.55, -0.86, ({ C.pink, C.cyan, C.gold })[i + 2], { flat = 0.6 })
	end
	for i = 1, 6 do -- a rainbow of sparks
		b.gem(0.24, 1.75, 4.8, 0, ({ C.red, C.orange, C.gold, C.green, C.cyan, C.pink })[i], { anim = { kind = "turn", at = { 0, 4.8, 0 }, axis = { 0.3, 1, 0.1 }, speed = -55, phase = i / 6 } })
	end
end
