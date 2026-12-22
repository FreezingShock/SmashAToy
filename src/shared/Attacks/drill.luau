-- Braced in both hands with the body's weight behind it, rattling as the bit chews in.
return {
	hit = 0.12,
	grip = -0.1,
	off = { 0, 1.75, -0.05 },
	tip = { 0, 0.75, -2.7 },
	joints = { bit = { at = { 0, 0.75, -0.6 } } },
	spins = { bit = { 0, 0, 1500 } },
	carry = { right = { 0, 0, 0 }, rightElbow = { 70 }, tool = { 15, 0, 0 } },
	buzz = 0.07,
	jolt = { 0.16, 0 },
	moves = {
		{
			{ 0.12, {
				right = { 24, 0, -8 }, rightElbow = { 58 }, tool = { 8, 0, 0 }, waist = { -20, 12, 0 }, head = { 12, -10, 0 },
				rightLeg = { -30, 0, 0 }, leftLeg = { 32, 0, 0 }, leftKnee = { -38 }, rightKnee = { -10 }, hop = { 0, -0.28, 0 },
			} },
			{ 0.2, { right = { 36, 0, -8 }, rightElbow = { 44 }, tool = { 10, 0, 0 }, hop = { 0, -0.28, -0.25 } } },
			{ 0.3, { right = { 24, 0, -8 }, rightElbow = { 58 }, tool = { 8, 0, 0 }, hop = { 0, -0.28, 0 } } },
		},
	},
}
