-- Two hands: hauled up over the head and slammed down, then in from the side.
return {
	hit = 0.2,
	grip = -0.4,
	off = { 0, -1.35, 0 },
	tip = { 0, 1.75, -1.3 },
	carry = { right = { 25, 0, -6 }, rightElbow = { 75 }, tool = { 35, 0, 0 } },
	trail = { a = { 0, 1.2, -1.2 }, b = { 0, 2.4, -1.2 }, from = 0.11, to = 0.26, color = { 255, 214, 90 } },
	freeze = 0.05,
	jolt = { 0.35, 0.5 },
	moves = {
		{
			{ 0.11, {
				right = { 158, 0, -6 }, rightElbow = { 35 }, tool = { 40, 0, 0 }, waist = { 14, -14, 0 }, head = { 8, 8, 0 },
				hop = { 0, 0.35, 0 }, rightLeg = { 14, 0, 0 }, leftLeg = { -12, 0, 0 }, leftKnee = { -20 },
			}, "out" },
			{ 0.2, {
				right = { 74, 0, -8 }, rightElbow = { 8 }, tool = { -74, 0, 0 }, waist = { -16, 10, 0 }, head = { 4, 0, 0 },
				hop = { 0, -0.35, 0 }, rightLeg = { 38, 0, 0 }, leftLeg = { -26, 0, 0 }, rightKnee = { -42 }, leftKnee = { -22 },
			}, "into" },
			{ 0.28, { right = { 60, 0, -8 }, tool = { -66, 0, 0 }, waist = { -20, 12, 0 } }, "out" },
			{ 0.52, {
				right = { 50, 0, -6 }, rightElbow = { 60 }, tool = { 10, 0, 0 }, waist = { -6, 0, 0 }, head = { 0, 0, 0 },
				hop = { 0, 0, 0 }, rightLeg = { 6, 0, 0 }, leftLeg = { -6, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 },
			} },
		},
		{
			{ 0.11, {
				right = { 135, 0, 42 }, rightElbow = { 40 }, tool = { 25, 0, 0 }, waist = { 6, -48, 0 }, head = { 0, 34, 0 },
				hop = { 0, 0.15, 0 }, rightLeg = { -14, 0, 0 }, leftLeg = { 16, 0, 0 },
			}, "out" },
			{ 0.2, {
				right = { 78, 0, -16 }, rightElbow = { 6 }, tool = { -76, 0, 0 }, waist = { -14, 34, 0 }, head = { 6, -20, 0 },
				hop = { 0, -0.3, 0 }, rightLeg = { 32, 0, 0 }, leftLeg = { -24, 0, 0 }, rightKnee = { -34 }, leftKnee = { -20 },
			}, "into" },
			{ 0.28, { right = { 66, 0, -34 }, waist = { -14, 48, 0 } }, "out" },
			{ 0.52, {
				right = { 50, 0, -6 }, rightElbow = { 60 }, tool = { 10, 0, 0 }, waist = { -6, 0, 0 }, head = { 0, 0, 0 },
				hop = { 0, 0, 0 }, rightLeg = { 6, 0, 0 }, leftLeg = { -6, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 },
			} },
		},
	},
}
