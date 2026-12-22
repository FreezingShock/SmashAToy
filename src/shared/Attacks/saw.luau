-- Held out in both hands and leaned into; the blade spins for as long as the button is down.
return {
	hit = 0.1,
	grip = -0.1,
	off = { 0, 1.75, -0.35 },
	tip = { 0, 0.65, -2.6 },
	joints = { blade = { at = { 0, 0.65, -1.7 } } },
	spins = { blade = { -2200, 0, 0 } },
	carry = { right = { 5, 0, 0 }, rightElbow = { 70 }, tool = { 10, 0, 0 } },
	buzz = 0.03,
	jolt = { 0.12, 0 },
	moves = {
		{
			{ 0.1, {
				right = { 30, 0, -8 }, rightElbow = { 52 }, tool = { 6, 0, 0 }, waist = { -14, 14, 0 }, head = { 6, -10, 0 },
				rightLeg = { -22, 0, 0 }, leftLeg = { 24, 0, 0 }, leftKnee = { -26 }, rightKnee = { -8 }, hop = { 0, -0.18, 0 },
			} },
			{ 0.2, { waist = { -18, 14, 0 } } },
		},
	},
}
