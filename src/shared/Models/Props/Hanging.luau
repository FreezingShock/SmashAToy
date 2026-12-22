-- Things that hang from the hall's trusses. Origin is the lowest point.
local Art = require(script.Parent.Art)
local Kit = require(script.Parent.Kit)

return function(add: (string, string, { any }) -> ())
	-- a sagging string of pennants along Z, 40 long; its ends are 2 above the lowest flag
	for _, set in { { "bunting_candy", { Kit.RED, Kit.YELLOW, Kit.AQUA, Kit.PINK } }, { "bunting_cool", { Kit.BLUE, Kit.AQUA, Kit.WHITE, Kit.GREEN } } } do
		local s = Kit.new()
		local colors = set[2] :: { { number } }
		local function sag(z: number): number
			return 1.2 + (z / 20) ^ 2 * 0.8
		end
		for i = 0, 9 do
			local z0, z1 = -20 + i * 4, -16 + i * 4
			local y0, y1 = sag(z0), sag(z1)
			local length = math.sqrt(16 + (y1 - y0) ^ 2)
			s.box("String", 0, (y0 + y1) / 2 + 0.1, (z0 + z1) / 2, 0.1, 0.1, length, Kit.INK, { collide = false, rot = { -math.deg(math.atan2(y1 - y0, 4)), 0, 0 } })
			for j, z in { z0 + 1, z0 + 3 } do
				local y = sag(z)
				local color = colors[(i * 2 + j - 1) % #colors + 1]
				s.box("Flag", 0, y - 0.3, z, 0.12, 0.6, 1.3, color, Kit.CLOTH)
				s.box("Tip", 0, y - 0.8, z, 0.12, 0.45, 0.65, color, Kit.CLOTH)
			end
		end
		add(set[1] :: string, "Bunting", s.parts)
	end

	-- cloth banners 4.6 wide, 7 tall, printed on both sides
	for _, banner in { { "banner_hammer", Art.hammer, { 84, 58, 150 } }, { "banner_star", Art.star, { 40, 84, 140 } }, { "banner_heart", Art.heart, { 116, 44, 104 } }, { "banner_blob", Art.blob, { 36, 104, 112 } } } do
		local s = Kit.new()
		s.box("Rod", 0, 7.1, 0, 5.4, 0.3, 0.4, Kit.GOLD, Kit.SOFT)
		for _, side in { -1, 1 } do
			s.box("Cord", side * 2.2, 8, 0, 0.1, 1.6, 0.1, Kit.STEEL, Kit.SOFT)
			s.box("Tail", side * 1.45, 0.65, 0, 1.7, 1.3, 0.14, banner[3] :: { number }, Kit.CLOTH)
		end
		s.box("Cloth", 0, 4.1, 0, 4.6, 5.6, 0.14, banner[3] :: { number }, Kit.CLOTH)
		s.box("Band", 0, 6.4, 0, 4.7, 0.3, 0.18, Kit.YELLOW, Kit.CLOTH)
		for _, side in { -1, 1 } do
			Kit.pixels(s, banner[2] :: { string }, Art.colors, 0.38, 0, 2.2, side * 0.1, 0.06)
		end
		add(banner[1] :: string, "Banner", s.parts)
	end

	do -- giant cubes on wires, slowly turning; wires reach 8 up
		local s = Kit.new()
		for i, cube in { { -2.6, 0.9, 0.5, 1.8 }, { 0.2, 3, -0.4, 2.2 }, { 2.8, 1.8, 0.6, 1.5 } } do
			local x, y, z, size = cube[1], cube[2], cube[3], cube[4]
			local color = Kit.CANDY[i * 2 % #Kit.CANDY + 1]
			local anim = { kind = "spin", at = { x, y, z }, speed = 14 + i * 5, lift = 0.15, phase = i / 3 }
			s.box("Wire", x, (y + 8) / 2, z, 0.08, 8 - y, 0.08, Kit.STEEL, Kit.SOFT)
			s.box("Cube", x, y, z, size, size, size, color, { collide = false, anim = anim })
			s.box("Core", x, y, z, size * 1.04, size * 0.18, size * 1.04, Kit.WHITE, { material = "Neon", collide = false, anim = anim })
		end
		add("mobile_cubes", "Cube mobile", s.parts)
	end

	do -- a turning neon star; its wire reaches 6 up
		local s = Kit.new()
		local anim = { kind = "spin", at = { 0, 1.8, 0 }, speed = 24, lift = 0.2 }
		s.box("Wire", 0, 4.6, 0, 0.08, 2.8, 0.08, Kit.STEEL, Kit.SOFT)
		s.box("Star", 0, 1.8, 0, 2.2, 2.2, 0.5, Kit.YELLOW, { material = "Neon", collide = false, anim = anim })
		s.box("Star", 0, 1.8, 0, 2.2, 2.2, 0.46, Kit.GOLD, { material = "Neon", collide = false, rot = { 0, 0, 45 }, anim = anim })
		add("mobile_star", "Neon star", s.parts)
	end
end
