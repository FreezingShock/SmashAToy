-- Paper Sack: a crumpled lunch bag held together with tape. The bar is a crayon stripe.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local paper, dark = { 214, 166, 104 }, { 168, 122, 70 }
	b.slab(3.7, 3.9, 1.7, 0, 2, 0.02, 0.25, paper)
	b.box(3.84, 0.16, 1.82, 0, 0.62, 0.02, shade(paper, 0.86)) -- creases
	b.box(3.8, 0.12, 1.78, 0, 3.55, 0.02, shade(paper, 0.88))
	b.pair("box", 0.14, 3.5, 1.3, 1.84, 2, 0.02, shade(paper, 0.9))
	for i = 0, 5 do -- the torn top
		local x, up = -1.55 + 0.62 * i, i % 2 == 0
		b.box(0.6, if up then 0.8 else 0.45, 0.16, x, 4.1, -0.72, shade(paper, 1.08), { rot = { -10, 0, if up then 4 else -5 } })
		b.box(0.6, if up then 0.5 else 0.85, 0.16, x, 4.15, 0.74, shade(paper, 0.8), { rot = { 8, 0, 0 } })
	end
	b.loot(4.15, 0, 2.9, { C.red, C.cyan, C.gold, C.green })
	b.gauge({ y = 2.25, z = -0.83, w = 4.7, h = 1.4, frame = C.cream, rail = { 255, 250, 232 }, ends = false, fill = C.green, deep = { 116, 52, 48 } })
	-- torn tape over the four corners
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			b.box(1.15, 0.46, 0.1, x * 2.42, 2.25 + y * 0.86, -1.54, { 120, 214, 255 }, { rot = { 0, 0, -38 * x * y } })
		end
	end
	-- a face drawn in crayon
	b.pair("cyl", "z", 0.1, 0.36, 0.62, 0.98, -0.86, dark)
	b.box(0.8, 0.14, 0.1, 0, 0.52, -0.87, dark)
	b.pair("box", 0.36, 0.14, 0.1, 0.5, 0.62, -0.87, dark, { rot = { 0, 0, 40 } })
	b.pair("cyl", "z", 0.08, 0.34, 1.12, 0.7, -0.86, { 255, 140, 150 })
	b.star(0.62, 1.3, 3.42, -0.88, C.gold)
	b.star(0.46, -1.35, 3.46, -0.88, C.pink)
end
