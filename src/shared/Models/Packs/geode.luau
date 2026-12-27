-- Crystal Geode: a split rock with crystals growing out. The bar fills with one gem after another.
local BagKit = require(script.Parent.Parent.BagKit)
local C, shade = BagKit.Colors, BagKit.shade

return function(b: any)
	local rock, pink, cyan, violet = { 76, 70, 112 }, { 255, 96, 226 }, { 96, 240, 255 }, { 178, 110, 255 }
	b.slab(3.9, 3.8, 1.55, 0, 1.95, 0.1, 1.1, rock)
	for _, r in { { 1.7, 0.6, 1.2, 20 }, { 1.85, 2.9, 1.1, -30 }, { 0.9, 3.7, 1.1, 40 }, { 0.8, 0.2, 1, 15 } } do -- lumps on the shell
		b.pair("box", r[3], r[3], 1.3, r[1], r[2], 0.18, shade(rock, 0.86 + 0.1 * (r[3] - 1)), { rot = { 0, 0, r[4] } })
	end
	b.slab(3.2, 3.2, 0.2, 0, 1.95, -0.7, 0.95, cyan, { lit = true })
	b.slab(2.9, 2.9, 0.3, 0, 1.95, -0.72, 0.85, { 96, 40, 170 })
	-- the crystals: each a post with a turned square tip
	for _, c in { { 0, 4.3, 2.3, 0.74, 0, pink }, { 0.85, 4, 1.9, 0.6, -22, cyan }, { -0.85, 4, 1.8, 0.6, 22, violet }, { 1.55, 3.55, 1.4, 0.46, -42, pink }, { -1.55, 3.5, 1.5, 0.46, 42, cyan },
		{ 0.42, 3.7, 1.7, 0.42, -10, violet }, { -0.45, 3.65, 1.6, 0.4, 12, cyan } } do
		local x, y, tall, wide, turn, color = c[1], c[2], c[3], c[4], c[5], c[6]
		local a = math.rad(turn)
		local z = if wide < 0.45 then -0.55 else 0
		b.box(wide, tall, wide, x, y, z, color, { lit = true, clear = 0.12, rot = { 0, 0, turn } })
		b.box(wide * 0.7, wide * 0.7, wide * 0.72, x - math.sin(a) * tall / 2, y + math.cos(a) * tall / 2, z, shade(color, 1.2), { lit = true, rot = { 0, 0, turn + 45 } })
	end
	for _, s in { -1, 1 } do
		b.box(0.4, 1.1, 0.4, s * 1.1, 0.42, -0.9, if s > 0 then cyan else pink, { lit = true, rot = { 24, 0, s * 130 } })
		b.box(0.3, 0.8, 0.3, s * 0.45, 0.35, -0.95, violet, { lit = true, rot = { 24, 0, s * 160 } })
	end
	b.gauge({ y = 1.92, z = -0.88, w = 5, h = 1.3, frame = { 60, 34, 120 }, rail = C.white, ends = false, cells = 6, cell = "gem", fill = { pink, violet, cyan, pink, violet, cyan }, deep = { 34, 18, 78 }, glow = violet })
	b.pair("gem", 1.15, 2.72, 1.92, -1.3, violet, { flat = 0.5, lit = false })
	b.pair("gem", 0.72, 2.72, 1.92, -1.4, cyan, { flat = 0.9 })
	for i = 1, 4 do -- shards hanging in the air
		b.gem(0.26, 2.2, 4.3, 0, if i % 2 == 0 then pink else cyan, { rot = { 35, 20, 45 }, anim = { kind = "turn", at = { 0, 4.3, 0 }, axis = { 0.2, 1, 0 }, speed = 30, phase = i / 4 } })
	end
end
