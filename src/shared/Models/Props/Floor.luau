-- Things on the floor: rugs, mosaics, lamps and arcade clutter.
local Art = require(script.Parent.Art)
local Kit = require(script.Parent.Kit)
local FloorArrow = require(script.Parent.Parent.Parent.FloorArrow)

return function(add: (string, string, { any }) -> ())
	-- round rugs: three rings and a middle. `y` steps keep overlapping faces apart
	local rugs = {
		{ "rug_plaza", 40, { Kit.PLUM, Kit.YELLOW, { 62, 46, 112 }, Kit.AQUA, { 80, 58, 140 } } },
		{ "rug_round_pink", 18, { { 118, 52, 120 }, Kit.PINK, { 86, 44, 104 } } },
		{ "rug_round_aqua", 18, { { 38, 104, 128 }, Kit.AQUA, { 40, 70, 110 } } },
		{ "rug_small", 9, { Kit.PLUM, Kit.GOLD, { 66, 48, 118 } } },
	}
	for _, rug in rugs do
		local s = Kit.new()
		local across, colors = rug[2] :: number, rug[3] :: { { number } }
		for i, color in colors do
			local d = across * (1 - (i - 1) * (if i % 2 == 0 then 0.12 else 0.14))
			if i > 1 then
				d = across * ({ 1, 0.86, 0.8, 0.52, 0.46 })[i]
			end
			s.cyl("Rug", "y", 0, 0.05 + i * 0.012, 0, 0.04, d, color, Kit.CLOTH)
		end
		add(rug[1] :: string, "Round rug", s.parts)
	end

	for _, rug in { { "rug_long", 22, 9, Kit.PINK }, { "rug_runner", 26, 5, Kit.AQUA } } do
		local s = Kit.new()
		local w, d, trim = rug[2] :: number, rug[3] :: number, rug[4] :: { number }
		s.box("Rug", 0, 0.06, 0, w, 0.05, d, { 70, 50, 122 }, Kit.CLOTH)
		for _, side in { -1, 1 } do
			s.box("Stripe", 0, 0.075, side * (d / 2 - 0.6), w - 1, 0.05, 0.4, trim, Kit.CLOTH)
			for i = -3, 3 do
				s.box("Fringe", side * (w / 2 + 0.3), 0.05, i * d / 8, 0.6, 0.04, 0.35, Kit.WHITE, Kit.CLOTH)
			end
		end
		for i = -2, 2 do
			s.box("Diamond", i * w / 6, 0.09, 0, d * 0.22, 0.05, d * 0.22, if i % 2 == 0 then Kit.YELLOW else trim, { material = "Fabric", collide = false, rot = { 0, 45, 0 } })
		end
		add(rug[1] :: string, "Rug", s.parts)
	end

	for name, rows in { star = Art.star, heart = Art.heart, hammer = Art.hammer, coin = Art.coin, blob = Art.blob } do
		local s = Kit.new()
		Kit.mosaic(s, rows, Art.colors, 0.7, 0.07)
		add(`mosaic_{name}`, "Floor mosaic", s.parts)
	end

	-- one solid arrow that points the way (toward +Z at yaw 0)
	for _, arrow in { { "arrows_gold", Kit.GOLD }, { "arrows_aqua", Kit.AQUA } } do
		local s = Kit.new()
		for _, piece in FloorArrow.pieces(1.5, 4.2, 2.1, 3.2, 0.06) do
			local p = piece.pos
			s.box("Arrow", p[1], 0.08 + p[2], p[3], piece.size[1], piece.size[2], piece.size[3], arrow[2] :: { number },
				{ material = "Neon", collide = false, rot = piece.rot, shape = piece.shape })
		end
		add(arrow[1] :: string, "Floor arrow", s.parts)
	end

	do -- a floor lamp with a shade that glows
		local s = Kit.new()
		s.cyl("Foot", "y", 0, 0.2, 0, 0.4, 2, Kit.DARK)
		s.cyl("Pole", "y", 0, 3.8, 0, 7, 0.35, Kit.STEEL, Kit.METAL)
		s.cyl("Shade", "y", 0, 7.6, 0, 1.6, 2.4, { 255, 228, 176 }, { material = "Neon", collide = false, transparency = 0.15, light = 12 })
		s.cyl("Cap", "y", 0, 8.5, 0, 0.2, 2.6, Kit.PLUM, Kit.SOFT)
		s.cyl("Ring", "y", 0, 6.75, 0, 0.14, 2.6, Kit.PINK, Kit.NEON)
		add("floor_lamp", "Floor lamp", s.parts)
	end

	do -- a bin with an open mouth
		local s = Kit.new()
		s.box("Bin", 0, 1.3, 0, 2.2, 2.6, 2.2, Kit.BLUE)
		s.box("Lid", 0, 2.75, 0, 2.5, 0.3, 2.5, Kit.DARK)
		s.box("Mouth", 0, 2, 1.12, 1.4, 0.55, 0.08, Kit.INK, Kit.SOFT)
		for _, side in { -1, 1 } do
			s.box("Eye", side * 0.45, 2.45, 1.12, 0.3, 0.22, 0.08, Kit.WHITE, Kit.SOFT)
		end
		s.box("Band", 0, 0.6, 0, 2.28, 0.2, 2.28, Kit.YELLOW, Kit.NEON)
		add("bin", "Litter bin", s.parts)
	end

	do -- a heap of prize tokens
		local s = Kit.new()
		for i, t in { { 0, 0.15, 0 }, { 0.9, 0.15, 0.5 }, { -0.8, 0.15, 0.6 }, { 0.2, 0.15, -1 }, { -0.9, 0.15, -0.6 }, { 0.2, 0.45, 0.1 }, { -0.3, 0.45, -0.4 }, { 0.1, 0.75, -0.1 }, { 1.7, 0.15, -0.5 } } do
			s.cyl("Token", "y", t[1], t[2], t[3], 0.3, 1.2, if i % 3 == 0 then Kit.YELLOW else Kit.GOLD, { material = "Metal", collide = false })
		end
		s.box("Standing", 1.1, 0.7, 1, 1.2, 1.2, 0.25, Kit.GOLD, { material = "Metal", shape = "Cylinder", collide = false, rot = { 0, 70, 0 } })
		add("tokens", "Token heap", s.parts)
	end

	-- giant dice, pips on the top and front
	for _, die in { { "die_red", Kit.RED }, { "die_blue", Kit.BLUE } } do
		local s = Kit.new()
		s.box("Die", 0, 1.5, 0, 3, 3, 3, die[2] :: { number })
		for _, p in { { -0.8, -0.8 }, { 0, 0 }, { 0.8, 0.8 } } do
			s.box("Pip", p[1], 3.03, p[2], 0.5, 0.08, 0.5, Kit.WHITE, Kit.SOFT)
		end
		for _, p in { { -0.8, -0.8 }, { -0.8, 0.8 }, { 0.8, -0.8 }, { 0.8, 0.8 } } do
			s.box("Pip", p[1], 1.5 + p[2], 1.53, 0.5, 0.5, 0.08, Kit.WHITE, Kit.SOFT)
		end
		add(die[1] :: string, "Giant die", s.parts)
	end

	do -- two posts and a velvet rope, 8 wide
		local s = Kit.new()
		for _, side in { -1, 1 } do
			s.cyl("Foot", "y", side * 4, 0.15, 0, 0.3, 1.5, Kit.GOLD, Kit.METAL)
			s.cyl("Post", "y", side * 4, 1.8, 0, 3, 0.35, Kit.GOLD, Kit.METAL)
			s.ball("Top", side * 4, 3.45, 0, 0.65, Kit.GOLD, { material = "Metal", collide = false })
			s.bar("Rope", side * 4, 3.1, side * 2, 2.5, 0, 0.3, Kit.RED, Kit.CLOTH)
		end
		s.box("Rope", 0, 2.5, 0, 4.2, 0.3, 0.3, Kit.RED, Kit.CLOTH)
		add("rope", "Rope barrier", s.parts)
	end
end
