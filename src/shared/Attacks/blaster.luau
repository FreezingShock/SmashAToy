-- Both hands on the gun; the barrel slams back, the marbles jump and the shoulders take it. Its flight is in Shots/blaster.
return {
	hit = 0.1,
	grip = -0.2,
	far = true,
	jolt = { 0.4, 0 },
	tip = { 0, 1.08, -2 },
	points = { muzzle = { 0, 1.08, -2 } },
	joints = { barrel = { at = { 0, 1.08, -1.1 } }, marbles = { at = { 0, 2.42, 0 } } },
	carry = { right = { 40, 0, -4 }, rightElbow = { 54 }, tool = { -8, 6, 0 } },
	off = { -0.4, 0.75, -0.45 }, -- the near side of the body: as far as the left arm goes,
	brace = true,
	moves = {
		{
			{ 0.1, { right = { 89, 0, -45 }, rightElbow = { 4 }, tool = { 1, -3, -7 }, waist = { 0, -32, 0 }, body = { -8, 0, 0 }, rightLeg = { -14, 0, 0 }, leftLeg = { 16, 0, 0 }, leftKnee = { -12 }, barrel = { 0, 0, 0, 0, 0, 0 }, marbles = { 0, 0, 0, 0, 0, 0 } } },
			{ 0.15, { right = { 116, 0, -39 }, waist = { 0, -36, 0 }, body = { 12, 0, 0 }, hop = { 0, 0, 0.3 }, head = { -8, 0, 0 }, barrel = { 0, 0, 0, 0, 0, 0.6 }, marbles = { 0, 70, 0, 0, 0.18, 0 } }, "out" },
			{ 0.34, { right = { 92, 0, -43 }, waist = { 0, -30, 0 }, body = { 2, 0, 0 }, head = { 0, 0, 0 }, barrel = { 0, 0, 0, 0, 0, 0 }, marbles = { 0, 150, 0, 0, 0, 0 } } },
			{ 0.75, { right = { 40, 0, -4 }, rightElbow = { 54 }, tool = { -8, 6, 0 }, waist = { 0, 0, 0 }, body = { 0, 0, 0 }, head = { 0, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } } },
		},
		-- from the hip, low and wide
		{
			{ 0.1, { right = { 42, 0, -33 }, rightElbow = { 45 }, tool = { 3, 13, -17 }, waist = { 0, -20, 0 }, body = { -6, 0, 0 }, hop = { 0, -0.45, 0 }, rightLeg = { -16, 0, 12 }, leftLeg = { 40, 0, -8 }, rightKnee = { -24 }, leftKnee = { -46 }, barrel = { 0, 0, 0, 0, 0, 0 }, marbles = { 0, 0, 0, 0, 0, 0 } } },
			{ 0.15, { right = { 30, 0, -31 }, rightElbow = { 71 }, waist = { 10, -28, 0 }, head = { -6, 10, 0 }, hop = { 0, -0.35, 0.35 }, barrel = { 0, 0, 0, 0, 0, 0.6 }, marbles = { 0, 70, 0, 0, 0.18, 0 } }, "out" },
			{ 0.34, { right = { 44, 0, -31 }, rightElbow = { 43 }, waist = { 0, -18, 0 }, hop = { 0, -0.4, 0.1 }, barrel = { 0, 0, 0, 0, 0, 0 }, marbles = { 0, 150, 0, 0, 0, 0 } } },
			{ 0.75, { right = { 40, 0, -4 }, rightElbow = { 54 }, tool = { -8, 6, 0 }, waist = { 0, 0, 0 }, body = { 0, 0, 0 }, head = { 0, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } } },
		},
		-- the kick is so big it spins them right round
		{
			{ 0.1, { right = { 89, 0, -41 }, rightElbow = { 4 }, tool = { 1, -3, -7 }, waist = { 0, -28, 0 }, body = { -10, 0, 0 }, hop = { 0, -0.25, 0 }, rightLeg = { 18, 0, 0 }, leftLeg = { 18, 0, 0 }, rightKnee = { -34 }, leftKnee = { -34 }, barrel = { 0, 0, 0, 0, 0, 0 }, marbles = { 0, 0, 0, 0, 0, 0 } } },
			{ 0.16, { right = { 116, 0, -33 }, waist = { 12, -36, 0 }, body = { 8, -40, 0 }, hop = { 0, 0.7, 0.4 }, barrel = { 0, 0, 0, 0, 0, 0.6 }, marbles = { 0, 90, 0, 0, 0.2, 0 } }, "out" },
			{ 0.42, { right = { 84, 0, -35 }, waist = { 0, -24, 0 }, body = { 0, -320, 0 }, hop = { 0, 0.5, 0.4 }, rightLeg = { 34, 0, 0 }, leftLeg = { -14, 0, 0 }, rightKnee = { -50 }, leftKnee = { -20 }, barrel = { 0, 0, 0, 0, 0, 0 }, marbles = { 0, 260, 0, 0, 0, 0 } }, "linear" },
			{ 0.54, { body = { -6, -360, 0 }, hop = { 0, -0.2, 0.1 }, rightLeg = { 14, 0, 0 }, leftLeg = { 14, 0, 0 }, rightKnee = { -26 }, leftKnee = { -26 } }, "out" },
			{ 0.78, { right = { 40, 0, -4 }, rightElbow = { 54 }, tool = { -8, 6, 0 }, waist = { 0, 0, 0 }, body = { 0, -360, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } } },
		},
	},
}
