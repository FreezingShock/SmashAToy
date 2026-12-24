-- An overarm throw: leans back, whips forward, and a new bundle turns up once this one has blown. Its flight is in Shots/dynamite.
return {
	hit = 0.24,
	grip = 0,
	far = true,
	thrown = true,
	jolt = { 0.9, 0 },
	tip = { 0, 0, -1.06 },
	points = { muzzle = { 0, 0, -1.06 } },
	carry = { right = { 56, 0, 0 }, rightElbow = { 32 } },
	hide = { stick = { 0.24, 2 } },
	moves = {
		{
			{ 0.14, { right = { 186, 0, 10 }, left = { 70, 0, 14 }, rightElbow = { 60 }, body = { 14, -26, 0 }, leftLeg = { 28, 0, 0 }, leftKnee = { -30 }, rightLeg = { -12, 0, 0 } } },
			{ 0.24, { right = { 118, 0, 0 }, left = { 10, 0, -10 }, rightElbow = { 8 }, body = { -14, 12, 0 }, leftLeg = { 22, 0, 0 }, leftKnee = { -10 }, rightLeg = { -22, 0, 0 } }, "into" },
			{ 0.34, { right = { 34, 0, -16 }, left = { -24, 0, -10 }, rightElbow = { 6 }, body = { -24, 24, 0 } }, "out" },
			{ 0.7, { right = { 56, 0, 0 }, left = { 0, 0, 0 }, rightElbow = { 32 }, body = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, leftKnee = { 0 }, rightLeg = { 0, 0, 0 } } },
		},
		-- bowled underarm, one knee nearly on the floor
		{
			{ 0.13, { right = { -58, 0, 6 }, rightElbow = { 6 }, left = { 40, 0, -24 }, body = { -10, -18, 0 }, hop = { 0, -0.2, 0 }, leftLeg = { 30, 0, 0 }, leftKnee = { -34 }, rightLeg = { -16, 0, 0 } } },
			{ 0.24, { right = { 84, 0, -4 }, rightElbow = { 0 }, left = { -30, 0, -30 }, body = { -20, 10, 0 }, hop = { 0, -0.7, -0.3 }, leftLeg = { 66, 0, 0 }, leftKnee = { -78 }, rightLeg = { -34, 0, 0 }, rightKnee = { -30 } }, "into" },
			{ 0.36, { right = { 156, 0, -8 }, rightElbow = { 24 }, body = { -6, 16, 0 }, hop = { 0, -0.45, -0.3 } }, "out" },
			{ 0.76, { right = { 56, 0, 0 }, rightElbow = { 32 }, waist = { 0, 0, 0 }, body = { 0, 0, 0 }, head = { 0, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 }, left = { 0, 0, 0 }, leftElbow = { 0 } } },
		},
		-- once round on the heel, then let go
		{
			{ 0.16, { right = { 92, 0, 70 }, rightElbow = { 10 }, left = { 80, 0, -60 }, body = { -6, 230, 0 }, hop = { 0, 0.2, 0 }, rightLeg = { 34, 0, 0 }, rightKnee = { -70 } }, "linear" },
			{ 0.24, { right = { 104, 0, 6 }, rightElbow = { 0 }, left = { 10, 0, -50 }, body = { -12, 360, 0 }, hop = { 0, -0.1, -0.2 }, rightLeg = { -20, 0, 0 }, rightKnee = { -10 }, leftLeg = { 26, 0, 0 }, leftKnee = { -20 } }, "linear" },
			{ 0.36, { right = { 70, 0, -46 }, left = { -20, 0, -40 }, body = { -16, 396, 0 } }, "out" },
			{ 0.8, { right = { 56, 0, 0 }, rightElbow = { 32 }, left = { 0, 0, 0 }, body = { 0, 360, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } } },
		},
	},
}
