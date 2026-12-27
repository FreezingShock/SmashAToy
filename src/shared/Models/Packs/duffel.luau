-- Big Duffel: a fat roll with straps. The bar is its zip: the pull runs along and the light inside shows.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local cloth, dark = { 40, 196, 126 }, { 24, 78, 72 }
	b.cyl("x", 4.3, 3, 0, 1.9, -0.05, cloth)
	b.pair("cyl", "x", 0.3, 3.16, 2.05, 1.9, -0.05, dark)
	b.pair("cyl", "x", 0.36, 2.3, 2.1, 1.9, -0.05, shade(cloth, 1.2))
	b.pair("cyl", "x", 0.42, 1, 2.12, 1.9, -0.05, C.gold)
	b.pair("cyl", "x", 0.34, 3.14, 1.35, 1.9, -0.05, dark) -- the bands round it
	b.pair("cyl", "x", 0.12, 3.2, 1.35, 1.9, -0.05, C.lime, { lit = true })
	b.box(3.2, 3, 0.5, 0, 1.9, 0.62, dark)
	b.pair("cyl", "y", 1.1, 0.3, 1.35, 3.75, -0.1, dark) -- handles
	b.cyl("x", 2.9, 0.42, 0, 4.25, -0.1, dark)
	b.cyl("x", 1.2, 0.56, 0, 4.25, -0.1, C.orange)
	b.gauge({ y = 1.9, z = -1.18, w = 4.9, h = 1.35, frame = dark, rail = false, ends = C.gold, fill = { 90, 255, 170 }, deep = { 16, 44, 46 } })
	for i = 0, 12 do -- the teeth
		local x = -2.4 + 0.4 * i
		b.box(0.22, 0.3, 0.32, x, 2.76, -1.62, C.steel, { metal = true })
		b.box(0.22, 0.3, 0.32, x, 1.04, -1.62, C.steel, { metal = true })
	end
	b.cap("box", 0.5, 1.75, 0.34, 0, 1.9, -1.64, C.gold, { metal = true })
	b.cap("ring", "z", 0.3, 0.13, 0.14, 0, 0.72, -1.74, 8, { C.steel }, { metal = true })
	b.cap("box", 0.46, 0.8, 0.16, 0, 0.12, -1.76, C.orange)
	b.cap("box", 0.2, 0.42, 0.2, 0, 0.1, -1.77, C.white)
end
