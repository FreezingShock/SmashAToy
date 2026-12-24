-- Shoulders the tube, fires, and is shoved back a step by the blast. Its flight is in Shots/rocket.
return {
	hit = 0.16,
	grip = -0.2,
	far = true,
	jolt = { 1.2, 0 },
	tip = { 0, 1.18, -2.3 },
	points = { muzzle = { 0, 1.18, -2.3 }, vent = { 0, 1.2, 1.9 } },
	carry = { right = { 66, 0, 0 }, rightElbow = { 22 } },
	off = { 0, 0.2, -1.1 },
	hide = { nose = { 0.16, 1.5 } }, -- the rocket has left the tube
	moves = {
		{
			{ 0.16, { right = { 89, 0, -16 }, rightElbow = { 6 }, waist = { 0, -18, 0 }, body = { -8, 0, 0 }, rightLeg = { -18, 0, 0 }, leftLeg = { 16, 0, 0 }, leftKnee = { -14 }, hop = { 0, -0.1, 0 } } },
			{ 0.23, { right = { 114, 0, -10 }, waist = { 0, -30, 0 }, body = { 20, 0, 0 }, head = { -14, 0, 0 }, hop = { 0, 0.15, 0.8 } }, "out" },
			{ 0.5, { right = { 95, 0, -14 }, waist = { 0, -16, 0 }, body = { 5, 0, 0 }, head = { 0, 0, 0 }, hop = { 0, 0, 0.5 } } },
			{ 1, { right = { 66, 0, 0 }, rightElbow = { 22 }, waist = { 0, 0, 0 }, body = { 0, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, leftKnee = { 0 } } },
		},
		-- down on one knee, steady, and still shoved back
		{
			{ 0.16, { right = { 89, 0, -12 }, rightElbow = { 6 }, waist = { 0, -12, 0 }, body = { -4, 0, 0 }, hop = { 0, -1, 0 }, leftLeg = { 84, 0, 0 }, leftKnee = { -88 }, rightLeg = { -4, 0, 0 }, rightKnee = { -84 } } },
			{ 0.23, { right = { 112, 0, -8 }, waist = { 0, -26, 0 }, body = { 18, 0, 0 }, head = { -12, 0, 0 }, hop = { 0, -0.9, 0.9 } }, "out" },
			{ 0.55, { right = { 93, 0, -12 }, waist = { 0, -12, 0 }, body = { 2, 0, 0 }, head = { 0, 0, 0 }, hop = { 0, -1, 0.6 } } },
			{ 1.05, { right = { 66, 0, 0 }, rightElbow = { 22 }, waist = { 0, 0, 0 }, body = { 0, 0, 0 }, head = { 0, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } } },
		},
		-- fired in a jump: the blast throws them into a backflip
		{
			{ 0.08, { right = { 80, 0, -10 }, hop = { 0, -0.5, 0 }, body = { -10, 0, 0 }, rightLeg = { 44, 0, 0 }, leftLeg = { 44, 0, 0 }, rightKnee = { -76 }, leftKnee = { -76 } } },
			{ 0.16, { right = { 89, 0, -14 }, rightElbow = { 6 }, waist = { 0, -14, 0 }, body = { -6, 0, 0 }, hop = { 0, 1.2, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 20, 0, 0 }, rightKnee = { -20 }, leftKnee = { -40 } }, "out" },
			{ 0.4, { right = { 104, 0, -8 }, body = { 170, 0, 0 }, hop = { 0, 3, 1.1 }, rightLeg = { 80, 0, 0 }, leftLeg = { 80, 0, 0 }, rightKnee = { -95 }, leftKnee = { -95 } }, "out" },
			{ 0.66, { right = { 96, 0, -8 }, waist = { 0, 0, 0 }, body = { 352, 0, 0 }, hop = { 0, -0.55, 0.9 }, rightLeg = { 46, 0, 0 }, leftLeg = { 46, 0, 0 }, rightKnee = { -80 }, leftKnee = { -80 } }, "into" },
			{ 1.1, { right = { 66, 0, 0 }, rightElbow = { 22 }, body = { 360, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } } },
		},
	},
}
