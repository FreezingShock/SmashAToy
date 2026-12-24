-- Lobs the ball underarm, leans away from the pull with a hand up, and lets go when it shuts. Its flight is in Shots/blackhole.
return {
	hit = 0.2,
	grip = 0,
	far = true,
	thrown = true,
	tip = { 0, 2.2, 0 },
	points = { muzzle = { 0, 2.2, 0 } },
	joints = { ring = { at = { 0, 2.2, 0 } } },
	spins = { ring = { 0, 200, 0 } },
	carry = { right = { 56, 0, 0 }, rightElbow = { 32 } },
	hide = { orb = { 0.2, 2.2 }, ring = { 0.2, 2.2 } },
	moves = {
		{
			{ 0.11, { right = { -30, 0, 0 }, rightElbow = { 10 }, body = { -12, -14, 0 } } },
			{ 0.2, { right = { 96, 0, 0 }, rightElbow = { 0 }, body = { 2, 8, 0 }, left = { -20, 0, 0 } }, "into" },
			{ 0.55, { right = { 100, 0, 0 }, left = { 118, 0, 24 }, body = { 14, 0, 0 }, rightLeg = { 22, 0, 0 }, leftLeg = { -10, 0, 0 } } },
			{ 0.9, { right = { 96, 0, 5 }, left = { 124, 0, 20 }, body = { 18, 3, 0 }, hop = { 0, 0, -0.25 } } },
			{ 1.38, { right = { 102, 0, -5 }, left = { 116, 0, 24 }, body = { 22, -3, 0 }, hop = { 0, 0, -0.45 } } },
			{ 1.56, { right = { 60, 0, 10 }, left = { 30, 0, -20 }, body = { -16, 0, 0 }, hop = { 0, 0, 0 } }, "out" },
			{ 1.95, { right = { 56, 0, 0 }, left = { 0, 0, 0 }, rightElbow = { 32 }, body = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 } } },
		},
		-- gathered at the hip in both hands, then pushed out
		{
			{ 0.12, { right = { -14, 0, 0 }, rightElbow = { 70 }, left = { 20, 0, 50 }, leftElbow = { 70 }, body = { -8, -34, 0 }, hop = { 0, -0.5, 0.2 }, rightLeg = { -10, 0, 0 }, leftLeg = { 42, 0, 0 }, rightKnee = { -30 }, leftKnee = { -52 } } },
			{ 0.2, { right = { 90, 0, -10 }, rightElbow = { 0 }, left = { 92, 0, 12 }, leftElbow = { 0 }, body = { -14, 0, 0 }, hop = { 0, -0.4, -0.5 } }, "into" },
			{ 0.55, { right = { 98, 0, -8 }, left = { 98, 0, 8 }, body = { 10, 0, 0 }, rightLeg = { -24, 0, 0 }, rightKnee = { -14 }, leftLeg = { 40, 0, 0 }, hop = { 0, -0.4, -0.3 } } },
			{ 0.9, { right = { 100, 0, -12 }, left = { 96, 0, 12 }, body = { 16, 3, 2 }, hop = { 0, -0.4, -0.1 } } },
			{ 1.38, { right = { 96, 0, -6 }, left = { 102, 0, 8 }, body = { 22, -3, -2 }, hop = { 0, -0.4, -0.4 } } },
			{ 1.56, { right = { 60, 0, 40 }, left = { 60, 0, -40 }, body = { -16, 0, 0 }, hop = { 0, 0, 0.4 } }, "out" },
			{ 1.95, { right = { 56, 0, 0 }, rightElbow = { 32 }, waist = { 0, 0, 0 }, body = { 0, 0, 0 }, head = { 0, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 }, left = { 0, 0, 0 }, leftElbow = { 0 } } },
		},
	},
}
