-- Custom voxel plants and planters.
local Kit = require(script.Parent.Kit)

local LEAF, DEEP, LIGHT = Kit.LEAF, Kit.LEAF_DARK, Kit.LEAF_LIGHT

return function(add: (string, string, { any }) -> ())
	do -- a big-leaved tropical
		local s = Kit.new()
		local top = Kit.pot(s, 0, 0, 2.8, 2, Kit.CLAY, Kit.AQUA)
		s.box("Stem", 0, top + 1.4, 0, 0.35, 2.8, 0.35, DEEP, Kit.SOFT)
		for i, leaf in { { 0, 20 }, { 130, 12 }, { 250, 28 }, { 60, 42 }, { 190, 48 }, { 310, 36 }, { 100, 68 } } do
			local y = top + 0.6 + i * 0.42
			local color = ({ LEAF, DEEP, LIGHT })[(i - 1) % 3 + 1]
			Kit.leaf(s, 0, y, 0, leaf[1], leaf[2], 2.6, 1.5, color)
			Kit.leaf(s, 0, y + 0.02, 0, leaf[1], leaf[2], 3.1, 0.55, color)
		end
		add("plant_leafy", "Big leaf plant", s.parts)
	end

	do -- a palm with coloured fruit
		local s = Kit.new()
		local top = Kit.pot(s, 0, 0, 3.6, 2.4, Kit.PLUM, Kit.PINK)
		local x = 0
		for i = 1, 7 do
			x = math.sin(i / 7 * 2.2) * 0.8
			s.box("Trunk", x, top + i * 1 - 0.5, 0, 0.95 - i * 0.04, 1.02, 0.95 - i * 0.04, if i % 2 == 0 then Kit.WOOD else Kit.WOOD_DARK)
		end
		local crown = top + 7.2
		for i = 0, 6 do
			local turn = i * 360 / 7
			local color = if i % 2 == 0 then LEAF else DEEP
			Kit.leaf(s, x, crown, 0, turn, 24, 2.6, 1.2, color)
			local t = math.rad(turn)
			Kit.leaf(s, x + math.cos(t) * 2.3, crown + 1.05, -math.sin(t) * 2.3, turn, -28, 2.4, 0.85, color)
		end
		for i, color in { Kit.RED, Kit.YELLOW, Kit.BLUE } do
			local t = math.rad(i * 120)
			s.ball("Fruit", x + math.cos(t) * 0.55, crown - 0.45, math.sin(t) * 0.55, 0.85, color, Kit.SOFT)
		end
		add("plant_palm", "Candy palm", s.parts)
	end

	do -- upright blades in a long pot
		local s = Kit.new()
		s.box("Pot", 0, 0.8, 0, 4, 1.6, 1.8, Kit.DARK)
		s.box("PotBand", 0, 1.35, 0, 4.1, 0.18, 1.9, Kit.YELLOW, Kit.NEON)
		s.box("Soil", 0, 1.62, 0, 3.7, 0.08, 1.5, Kit.SOIL, Kit.SOFT)
		for i, blade in { { -1.5, 2.2, 8 }, { -1, 3.4, -6 }, { -0.45, 2.7, 4 }, { 0.05, 4.1, -2 }, { 0.6, 3, 7 }, { 1.05, 3.7, -5 }, { 1.55, 2.1, -9 } } do
			local x, height, lean = blade[1], blade[2], blade[3]
			local z = (i % 2 - 0.5) * 0.5
			s.box("Blade", x, 1.6 + height / 2, z, 0.55, height, 0.16, if i % 2 == 0 then LEAF else DEEP, { collide = false, rot = { 0, 0, lean } })
			s.box("Edge", x, 1.6 + height / 2, z + 0.02, 0.14, height * 0.94, 0.16, LIGHT, { collide = false, rot = { 0, 0, lean } })
		end
		add("plant_blades", "Blade grass", s.parts)
	end

	do -- clipped balls on one stem
		local s = Kit.new()
		local top = Kit.pot(s, 0, 0, 2.6, 2.2, Kit.DARK, Kit.GREEN)
		s.box("Stem", 0, top + 3, 0, 0.4, 6, 0.4, Kit.WOOD_DARK)
		for i, size in { 2.7, 2.1, 1.5 } do
			Kit.clump(s, 0, top + ({ 1.6, 4, 5.8 })[i], 0, size, if i == 2 then LIGHT else LEAF)
		end
		add("plant_topiary", "Topiary", s.parts)
	end

	do -- a cheerful cactus
		local s = Kit.new()
		local top = Kit.pot(s, 0, 0, 2.6, 1.8, Kit.CLAY, Kit.YELLOW)
		s.box("Body", 0, top + 2.1, 0, 1.5, 4.2, 1.3, LEAF)
		s.box("Crest", 0, top + 4.35, 0, 1.1, 0.4, 0.9, LEAF)
		for _, side in { -1, 1 } do
			local y = top + (if side < 0 then 1.6 else 2.5)
			s.box("Arm", side * 1.2, y, 0, 1, 0.75, 0.8, DEEP)
			s.box("Arm", side * 1.65, y + 0.8, 0, 0.75, 1.6, 0.8, DEEP)
			s.box("Eye", side * 0.32, top + 2.9, 0.68, 0.24, 0.34, 0.08, Kit.INK, Kit.SOFT)
		end
		s.box("Smile", 0, top + 2.4, 0.68, 0.45, 0.14, 0.08, Kit.INK, Kit.SOFT)
		s.box("Flower", 0, top + 4.75, 0, 0.8, 0.35, 0.8, Kit.PINK, Kit.SOFT)
		s.box("FlowerHeart", 0, top + 5, 0, 0.35, 0.25, 0.35, Kit.YELLOW, Kit.SOFT)
		add("plant_cactus", "Happy cactus", s.parts)
	end

	do -- a long box of flowers
		local s = Kit.new()
		s.box("Box", 0, 0.9, 0, 9, 1.8, 2.4, Kit.WOOD, Kit.WOODEN)
		s.box("BoxRim", 0, 1.85, 0, 9.3, 0.2, 2.7, Kit.WOOD_DARK)
		s.box("BoxGlow", 0, 0.12, 0, 9.2, 0.16, 2.6, Kit.PINK, Kit.NEON)
		s.box("Soil", 0, 1.99, 0, 8.7, 0.1, 2.1, Kit.SOIL, Kit.SOFT)
		for i = 1, 9 do
			local x, z = -4.6 + i * 0.92, (i % 2 - 0.5) * 0.9
			local height = 0.8 + (i * 7 % 4) * 0.3
			s.box("Stalk", x, 2 + height / 2, z, 0.14, height, 0.14, DEEP, Kit.SOFT)
			s.box("Tuft", x, 2.25, z, 0.85, 0.5, 0.75, if i % 2 == 0 then LEAF else LIGHT, Kit.SOFT)
			s.box("Petals", x, 2.1 + height, z, 0.7, 0.3, 0.7, Kit.CANDY[i % #Kit.CANDY + 1], Kit.SOFT)
			s.box("Heart", x, 2.28 + height, z, 0.28, 0.14, 0.28, Kit.WHITE, Kit.SOFT)
		end
		add("planter_flowers", "Flower box", s.parts)
	end

	do -- a small tree in a planter with a ledge to perch on
		for _, tree in { { "tree_green", "Planter tree", { LEAF, DEEP, LIGHT }, Kit.AQUA }, { "tree_blossom", "Blossom tree", { Kit.BLOSSOM, Kit.PINK, { 255, 196, 228 } }, Kit.PINK } } do
			local s = Kit.new()
			local colors = tree[3] :: { { number } }
			s.box("Planter", 0, 0.9, 0, 6, 1.8, 6, Kit.DARK)
			for _, side in { -1, 1 } do
				s.box("Ledge", 0, 1.95, side * 2.9, 7.2, 0.35, 1.4, Kit.WOOD, Kit.WOODEN)
				s.box("Ledge", side * 2.9, 1.95, 0, 1.4, 0.35, 4.4, Kit.WOOD, Kit.WOODEN)
				s.box("Underglow", 0, 0.2, side * 3.05, 6.2, 0.18, 0.12, tree[4] :: { number }, Kit.NEON)
				s.box("Underglow", side * 3.05, 0.2, 0, 0.12, 0.18, 6, tree[4] :: { number }, Kit.NEON)
			end
			s.box("Soil", 0, 1.85, 0, 4.2, 0.2, 4.2, Kit.SOIL)
			s.box("Trunk", 0, 5.2, 0, 1.2, 6.6, 1.2, Kit.WOOD_DARK)
			s.box("Branch", 0.9, 7.8, 0, 1.9, 0.45, 0.45, Kit.WOOD_DARK, { collide = false, rot = { 0, 0, 34 } })
			s.box("Branch", -0.8, 7.2, 0.2, 1.7, 0.45, 0.45, Kit.WOOD_DARK, { collide = false, rot = { 0, 0, -38 } })
			for i, clump in { { 0, 11, 0, 4.4 }, { 2, 10, 0.6, 2.8 }, { -1.9, 9.7, -0.5, 3 }, { 0.3, 9.8, 1.9, 2.6 }, { -0.4, 10.2, -1.9, 2.6 }, { 0.6, 13.1, -0.3, 2.4 } } do
				Kit.clump(s, clump[1], clump[2], clump[3], clump[4], colors[(i - 1) % 3 + 1])
			end
			for i = 1, 3 do
				s.box("Fallen", math.cos(i * 2.2) * 2.6, 2.16, math.sin(i * 2.2) * 2.6, 0.4, 0.08, 0.4, colors[1], Kit.SOFT)
			end
			add(tree[1] :: string, tree[2] :: string, s.parts)
		end
	end

	do -- trailing vines in a hung basket; `at` is the lowest vine, the chain ends at 8
		local s = Kit.new()
		s.box("Chain", 0, 6.4, 0, 0.16, 3.2, 0.16, Kit.STEEL, Kit.SOFT)
		s.box("Basket", 0, 4.3, 0, 2.4, 1, 2.4, Kit.CLAY, Kit.SOFT)
		s.box("BasketRim", 0, 4.85, 0, 2.7, 0.25, 2.7, Kit.WOOD_DARK, Kit.SOFT)
		Kit.clump(s, 0, 5.2, 0, 2.2, LEAF)
		for i = 1, 8 do
			local t = i / 8 * math.pi * 2
			local x, z = math.cos(t) * 1.4, math.sin(t) * 1.4
			local length = 1.6 + (i * 5 % 4) * 0.7
			s.box("Vine", x, 4.7 - length / 2, z, 0.14, length, 0.14, DEEP, Kit.SOFT)
			s.box("VineLeaf", x, 4.6 - length, z, 0.55, 0.45, 0.55, if i % 2 == 0 then LIGHT else LEAF, Kit.SOFT)
		end
		add("plant_hanging", "Hanging basket", s.parts)
	end
end
