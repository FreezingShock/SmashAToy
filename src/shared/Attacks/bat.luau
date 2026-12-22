-- A home run swing: coil over the back shoulder, then the hips pull the bat level across.
return {
	hit = 0.26,
	grip = -0.2,
	off = { 0, -0.75, 0 },
	tip = { 0, 2.4, -0.2 },
	carry = { right = { 20, 0, -4 }, rightElbow = { 90 }, tool = { 40, 0, 0 } },
	trail = { a = { 0, 1.4, 0 }, b = { 0, 3.2, 0 }, from = 0.16, to = 0.36, color = { 255, 120, 120 }, life = 0.2 },
	freeze = 0.07,
	jolt = { 1.1, 0 },
	moves = {
		{
			{ 0.15, {
				right = { 62, 0, 34 }, rightElbow = { 78 }, tool = { 34, 0, -20 }, waist = { 0, -62, 0 }, head = { 0, 52, 0 },
				body = { 0, -14, 0 }, leftLeg = { 40, 0, 0 }, leftKnee = { -46 }, rightLeg = { -8, 0, 0 }, hop = { 0, 0.05, 0.25 },
			}, "out" },
			{ 0.26, {
				right = { 78, 0, -10 }, rightElbow = { 6 }, tool = { -84, 0, 0 }, waist = { -6, 22, 0 }, head = { 0, -12, 0 },
				body = { 0, 10, 0 }, leftLeg = { 26, 0, 0 }, leftKnee = { -8 }, rightLeg = { -26, 0, 0 }, rightKnee = { -24 }, hop = { 0, -0.2, 0 },
			}, "into" },
			{ 0.42, {
				right = { 96, 0, -58 }, rightElbow = { 40 }, tool = { -40, 0, 0 }, waist = { 0, 74, 0 }, head = { 0, -50, 0 },
				body = { 0, 16, 0 },
			}, "out" },
			{ 0.8, {
				right = { 30, 0, -10 }, rightElbow = { 85 }, tool = { 20, 0, 0 }, waist = { 0, 0, 0 }, head = { 0, 0, 0 }, body = { 0, 0, 0 },
				leftLeg = { 0, 0, 0 }, leftKnee = { 0 }, rightLeg = { 0, 0, 0 }, rightKnee = { 0 }, hop = { 0, 0, 0 },
			} },
		},
	},
}
