-- Toolbox Tote: a steel box crammed with tools. The bar is a tape measure pulled out of its case.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local case, trim = { 255, 132, 30 }, C.dark
	b.slab(4, 3, 1.7, 0, 1.55, 0.02, 0.3, case)
	b.box(4.16, 0.3, 1.84, 0, 3, 0.02, trim, { metal = true })
	b.box(4.16, 0.3, 1.84, 0, 0.2, 0.02, trim, { metal = true })
	for _, y in { 0.2, 3 } do
		b.pair("cyl", "z", 0.14, 0.24, 1.8, y, -0.94, C.steel, { metal = true })
		b.pair("cyl", "z", 0.14, 0.24, 0.9, y, -0.94, C.steel, { metal = true })
	end
	-- hammer, wrench, screwdriver, saw
	b.cyl("y", 1.6, 0.3, -1.25, 3.7, 0.2, C.wood, { rot = { 0, 0, 8 } })
	b.box(1.05, 0.46, 0.5, -1.38, 4.55, 0.2, C.steel, { metal = true, rot = { 0, 0, 8 } })
	b.cyl("x", 0.2, 0.62, -1.98, 4.46, 0.2, C.red, { rot = { 0, 0, 8 } })
	b.box(0.34, 1.5, 0.2, -0.2, 3.7, 0.4, C.steel, { metal = true, rot = { 0, 0, -6 } })
	b.pair("box", 0.24, 0.55, 0.24, 0.3, 4.62, 0.4, C.steel, { metal = true, rot = { 0, 0, -8 } })
	b.box(0.72, 0.3, 0.24, 0, 4.36, 0.4, C.steel, { metal = true })
	b.cyl("y", 0.9, 0.5, 1.1, 3.75, -0.2, C.green, { rot = { 0, 0, -10 } })
	b.ball(0.52, 1.19, 4.22, -0.2, C.green)
	b.cyl("y", 0.2, 0.56, 1.05, 3.45, -0.2, C.gold, { rot = { 0, 0, -10 } })
	b.gauge({ y = 1.62, z = -0.84, w = 4.4, h = 1.3, x = 0.3, frame = trim, rail = C.steel, ends = false, fill = { 255, 214, 30 }, deep = { 62, 40, 30 }, metal = true })
	-- the tape's round case, its hook, and the marks along the rail
	b.cyl("z", 0.95, 1.8, -2.5, 1.62, -1.3, C.ink)
	b.cyl("z", 1.05, 1.42, -2.5, 1.62, -1.3, { 255, 196, 30 })
	b.cyl("z", 1.12, 0.74, -2.5, 1.62, -1.3, C.ink)
	b.cyl("z", 1.18, 0.42, -2.5, 1.62, -1.3, C.cyan, { lit = true })
	b.cap("box", 0.18, 1.3, 0.4, 0.05, 1.62, -1.42, C.steel, { metal = true })
	b.cap("box", 0.42, 0.24, 0.42, 0.16, 1.08, -1.44, C.red)
	for i = 0, 8 do
		b.box(0.08, if i % 2 == 0 then 0.22 else 0.13, 0.06, -1.5 + 0.47 * i, 2.42, -1.54, C.ink)
	end
end
