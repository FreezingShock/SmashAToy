-- Wall art. Back at z = 0, nothing past z = 0.5, lowest edge at y = 0.
local Art = require(script.Parent.Art)
local Kit = require(script.Parent.Kit)

return function(add: (string, string, { any }) -> ())
	-- framed pixel pictures, 8 wide and 8 tall
	local pictures = {
		{ "hammer", Art.hammer, { 58, 44, 108 }, Kit.AQUA },
		{ "star", Art.star, { 36, 40, 92 }, Kit.PINK },
		{ "heart", Art.heart, { 62, 34, 82 }, Kit.YELLOW },
		{ "rocket", Art.rocket, { 26, 30, 62 }, Kit.GREEN },
		{ "blob", Art.blob, { 74, 44, 112 }, Kit.GOLD },
		{ "coin", Art.coin, { 40, 66, 92 }, Kit.GOLD },
		{ "bolt", Art.bolt, { 30, 30, 68 }, Kit.AQUA },
		{ "burst", Art.burst, { 36, 40, 92 }, Kit.RED },
	}
	for _, picture in pictures do
		local s = Kit.new()
		local rows, trim = picture[2] :: { string }, picture[4] :: { number }
		s.box("Canvas", 0, 4, 0.12, 7.4, 7.4, 0.24, picture[3] :: { number }, Kit.SOFT)
		for _, side in { -1, 1 } do
			s.box("Frame", side * 3.85, 4, 0.22, 0.45, 8.15, 0.44, Kit.DARK, Kit.SOFT)
			s.box("Frame", 0, 4 + side * 3.85, 0.22, 7.25, 0.45, 0.44, Kit.DARK, Kit.SOFT)
			s.box("FrameGlow", side * 3.52, 4, 0.28, 0.12, 6.92, 0.1, trim, Kit.NEON)
			s.box("FrameGlow", 0, 4 + side * 3.52, 0.28, 7.16, 0.12, 0.1, trim, Kit.NEON)
		end
		local pixel = 0.56
		Kit.pixels(s, rows, Art.colors, pixel, 0, 4 - #rows * pixel / 2, 0.3, 0.12)
		add(`art_{picture[1]}`, "Framed picture", s.parts)
	end

	-- neon word signs, 14 wide
	local signs = {
		{ "smash", "SMASH IT!", Kit.PINK, Kit.AQUA },
		{ "win", "WIN BIG", Kit.YELLOW, Kit.PINK },
		{ "play", "PLAY ON", Kit.AQUA, Kit.YELLOW },
		{ "lucky", "STAY LUCKY", Kit.GREEN, Kit.GOLD },
	}
	for _, sign in signs do
		local s = Kit.new()
		local color, trim = sign[3] :: { number }, sign[4] :: { number }
		s.box("Board", 0, 2.4, 0.15, 13, 4, 0.3, Kit.INK, { collide = false, text = sign[2], textColor = color })
		for _, side in { -1, 1 } do
			s.box("Tube", 0, 2.4 + side * 2.25, 0.3, 13.72, 0.22, 0.22, trim, Kit.NEON)
			s.box("Tube", side * 6.75, 2.4, 0.3, 0.22, 4.28, 0.22, trim, Kit.NEON)
			s.ball("Bulb", side * 6.75, 4.65, 0.3, 0.45, Kit.WHITE, Kit.NEON)
			s.ball("Bulb", side * 6.75, 0.15, 0.3, 0.45, Kit.WHITE, Kit.NEON)
		end
		add(`neon_{sign[1]}`, "Neon sign", s.parts)
	end

	do -- a shelf of little prizes under a string of tickets
		local s = Kit.new()
		for row, y in { 1, 4 } do
			s.box("Shelf", 0, y, 0.25, 9, 0.3, 0.5, Kit.WOOD, { material = "WoodPlanks", collide = false })
			for i = 1, 4 do
				local x, color = -5.5 + i * 2.2, Kit.CANDY[(i + row * 2) % #Kit.CANDY + 1]
				if (i + row) % 3 == 0 then -- a cup
					s.box("CupFoot", x, y + 0.3, 0.3, 0.7, 0.3, 0.4, Kit.GOLD, Kit.SOFT)
					s.box("Cup", x, y + 1, 0.3, 1.1, 1, 0.4, Kit.GOLD, Kit.SOFT)
				elseif (i + row) % 3 == 1 then -- a bear-eared cube
					s.box("Plush", x, y + 0.75, 0.3, 1.2, 1.2, 0.4, color, Kit.SOFT)
					for _, side in { -1, 1 } do
						s.box("Ear", x + side * 0.45, y + 1.5, 0.3, 0.4, 0.4, 0.3, color, Kit.SOFT)
						s.box("Eye", x + side * 0.25, y + 0.9, 0.52, 0.18, 0.22, 0.05, Kit.INK, Kit.SOFT)
					end
				else -- a ball
					s.ball("Ball", x, y + 0.75, 0.3, 1.1, color, Kit.SOFT)
				end
			end
		end
		for i = 1, 9 do
			s.box("Ticket", -5 + i, 7 - math.sin(i / 10 * math.pi) * 0.7, 0.15, 0.85, 0.5, 0.08, if i % 2 == 0 then Kit.GOLD else Kit.RED, { collide = false, rot = { 0, 0, (i - 5) * 3 } })
		end
		add("wall_prizes", "Prize shelf", s.parts)
	end

	do -- a round wall clock; client/ClawIdle turns its hands to the server's time (UTC)
		local s = Kit.new()
		s.cyl("Rim", "z", 0, 3, 0.15, 0.3, 6, Kit.GOLD, Kit.SOFT)
		s.cyl("Face", "z", 0, 3, 0.25, 0.3, 5.2, Kit.WHITE, Kit.SOFT)
		for i = 0, 11 do
			local t = i / 12 * math.pi * 2
			s.box("Tick", math.sin(t) * 2.15, 3 + math.cos(t) * 2.15, 0.42, 0.22, 0.22, 0.04, if i % 3 == 0 then Kit.RED else Kit.DARK, Kit.SOFT)
		end
		s.box("Zone", 0, 1.9, 0.41, 1.3, 0.55, 0.02, Kit.WHITE, { collide = false, text = "UTC", textColor = Kit.DARK })
		-- drawn pointing at twelve; `speed` is the seconds one turn takes
		for _, hand in { { "HourHand", 1.4, 0.3, 0.43, 43200, Kit.DARK }, { "MinuteHand", 2, 0.2, 0.455, 3600, Kit.DARK }, { "SecondHand", 2.15, 0.09, 0.48, 60, Kit.RED } } do
			local length, width = hand[2] :: number, hand[3] :: number
			s.box(hand[1] :: string, 0, 3 + length / 2 - 0.25, hand[4] :: number, width, length, 0.02, hand[6] :: { number },
				{ collide = false, anim = { kind = "hand", at = { 0, 3, 0 }, speed = hand[5] } })
		end
		s.box("Pin", 0, 3, 0.47, 0.4, 0.4, 0.06, Kit.PINK, Kit.NEON)
		add("wall_clock", "Wall clock", s.parts)
	end
end
