-- A backhand spin throw, and the hand stays out to catch it. Its flight is in Shots/disc.
return {
	hit = 0.2,
	grip = 0,
	far = true,
	thrown = true,
	jolt = { 0.3, 0 },
	tip = { 0, 0, -1.72 },
	points = { muzzle = { 0, 0, -1.72 } },
	joints = { disc = { at = { 0, 0, -1.72 } } },
	spins = { disc = { 0, 540, 0 } },
	carry = { right = { 56, 0, 0 }, rightElbow = { 32 } },
	hide = { disc = { 0.2, 1.15 } },
	moves = {
		{
			{ 0.12, { right = { 84, 0, -58 }, rightElbow = { 45 }, body = { -4, 44, 0 }, left = { 20, 0, -20 }, rightLeg = { 14, 0, 0 }, leftLeg = { -12, 0, 0 } } },
			{ 0.2, { right = { 88, 0, 4 }, rightElbow = { 0 }, body = { -6, -8, 0 }, left = { -10, 0, -30 } }, "into" },
			{ 0.32, { right = { 86, 0, 58 }, body = { -4, -38, 0 }, left = { -24, 0, -34 } }, "out" },
			{ 0.7, { right = { 92, 0, 14 }, body = { 0, 0, 0 }, left = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 } } },
			{ 1.12, { right = { 94, 0, 8 } } },
			-- the catch
			{ 1.18, { right = { 72, 0, 22 }, rightElbow = { 20 }, body = { 6, -10, 0 } }, "out" },
			{ 1.38, { right = { 56, 0, 0 }, rightElbow = { 32 }, body = { 0, 0, 0 } } },
		},
		-- sidearm, whipped flat across from the right
		{
			{ 0.12, { right = { 82, 0, 74 }, rightElbow = { 40 }, body = { -6, -40, 0 }, left = { 60, 0, 10 }, rightLeg = { -18, 0, 0 }, leftLeg = { 24, 0, 0 }, leftKnee = { -20 }, hop = { 0, -0.2, 0.2 } } },
			{ 0.2, { right = { 88, 0, 2 }, rightElbow = { 0 }, body = { -10, 10, 0 }, left = { -20, 0, -30 }, hop = { 0, -0.3, -0.3 } }, "into" },
			{ 0.34, { right = { 80, 0, -58 }, rightElbow = { 30 }, body = { -10, 40, 0 }, left = { -30, 0, -40 } }, "out" },
			{ 0.7, { right = { 92, 0, 10 }, rightElbow = { 0 }, body = { 0, 0, 0 }, left = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, leftKnee = { 0 }, hop = { 0, 0, 0 } } },
			{ 1.12, { right = { 94, 0, 8 } } },
			-- the catch
			{ 1.18, { right = { 72, 0, 22 }, rightElbow = { 20 }, body = { 6, -10, 0 } }, "out" },
			{ 1.38, { right = { 56, 0, 0 }, rightElbow = { 32 }, body = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 }, hop = { 0, 0, 0 } } },
		},
		-- a full turn in the air
		{
			{ 0.06, { right = { 84, 0, -50 }, rightElbow = { 40 }, body = { 0, 40, 0 }, hop = { 0, -0.3, 0 }, rightLeg = { 30, 0, 0 }, leftLeg = { 30, 0, 0 }, rightKnee = { -50 }, leftKnee = { -50 } } },
			{ 0.2, { right = { 90, 0, 4 }, rightElbow = { 0 }, left = { 84, 0, -80 }, body = { -6, -360, 0 }, hop = { 0, 1.5, 0 }, rightLeg = { 10, 0, 0 }, leftLeg = { -24, 0, 0 }, rightKnee = { -60 }, leftKnee = { -30 } }, "linear" },
			{ 0.4, { right = { 86, 0, 56 }, left = { 20, 0, -70 }, body = { -4, -410, 0 }, hop = { 0, 0.5, 0 } }, "out" },
			{ 0.5, { hop = { 0, -0.4, 0 }, rightLeg = { 30, 0, 0 }, leftLeg = { 30, 0, 0 }, rightKnee = { -54 }, leftKnee = { -54 } }, "into" },
			{ 0.8, { right = { 92, 0, 12 }, left = { 0, 0, 0 }, body = { 0, -360, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } } },
			{ 1.12, { right = { 94, 0, 8 } } },
			-- the catch
			{ 1.18, { right = { 72, 0, 22 }, rightElbow = { 20 }, body = { 6, -370, 0 } }, "out" },
			{ 1.38, { right = { 56, 0, 0 }, rightElbow = { 32 }, body = { 0, -360, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 }, hop = { 0, 0, 0 } } },
		},
	},
}
