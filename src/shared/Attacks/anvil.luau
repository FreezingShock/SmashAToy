-- Squats under the weight, heaves it straight up with both arms, watches it go and flinches. Its flight is in Shots/anvil.
return {
	hit = 0.3,
	grip = 0,
	far = true,
	thrown = true,
	jolt = { 0, 1.4 },
	tip = { 0, 1.66, 0 },
	points = { muzzle = { 0, 1.66, 0 } },
	carry = { right = { 56, 0, 0 }, rightElbow = { 32 } },
	hide = { anvil = { 0.3, 1.9 } },
	moves = {
		{
			{ 0.17, { right = { 34, 0, -8 }, left = { 34, 0, 8 }, body = { -24, 0, 0 }, hop = { 0, -0.6, 0 }, rightLeg = { 48, 0, 0 }, leftLeg = { 48, 0, 0 }, rightKnee = { -80 }, leftKnee = { -80 } } },
			{ 0.3, { right = { 172, 0, 0 }, left = { 172, 0, 0 }, rightElbow = { 0 }, body = { 10, 0, 0 }, hop = { 0, 0.5, 0 }, head = { 24, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } }, "into" },
			{ 0.5, { right = { 158, 0, 14 }, left = { 158, 0, -14 }, body = { 6, 0, 0 }, hop = { 0, 0, 0 }, head = { 28, 0, 0 } } },
			{ 1, { right = { 150, 0, 14 }, left = { 150, 0, -14 } } },
			{ 1.12, { right = { 122, 0, -20 }, left = { 122, 0, 20 }, rightElbow = { 60 }, leftElbow = { 60 }, body = { -14, 0, 0 }, head = { -16, 0, 0 } }, "out" },
			{ 1.6, { right = { 56, 0, 0 }, left = { 0, 0, 0 }, rightElbow = { 32 }, leftElbow = { 0 }, body = { 0, 0, 0 }, head = { 0, 0, 0 } } },
		},
		-- swung up from between the knees, and they leave the floor with it
		{
			{ 0.17, { right = { 8, 0, -10 }, rightElbow = { 0 }, left = { 8, 0, 10 }, body = { -40, 0, 0 }, head = { 20, 0, 0 }, hop = { 0, -0.8, 0.2 }, rightLeg = { 74, 0, 6 }, leftLeg = { 74, 0, -6 }, rightKnee = { -96 }, leftKnee = { -96 } } },
			{ 0.3, { right = { 176, 0, 0 }, left = { 176, 0, 0 }, body = { 12, 0, 0 }, head = { 26, 0, 0 }, hop = { 0, 1.5, 0 }, rightLeg = { -16, 0, 0 }, leftLeg = { 10, 0, 0 }, rightKnee = { -20 }, leftKnee = { -34 } }, "into" },
			{ 0.52, { right = { 160, 0, 16 }, left = { 160, 0, -16 }, body = { 0, 0, 0 }, hop = { 0, -0.4, 0 }, rightLeg = { 30, 0, 0 }, leftLeg = { 30, 0, 0 }, rightKnee = { -54 }, leftKnee = { -54 } } },
			-- a hand over the eyes to see where it went
			{ 0.7, { right = { 120, 0, -30 }, rightElbow = { 70 }, left = { 20, 0, -20 }, head = { 30, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } } },
			{ 1.02, { head = { 34, 0, 0 }, body = { 6, 0, 0 } } },
			{ 1.12, { right = { 122, 0, -20 }, left = { 122, 0, 20 }, rightElbow = { 60 }, leftElbow = { 60 }, body = { -14, 0, 0 }, head = { -16, 0, 0 }, hop = { 0, 0.4, 0.3 } }, "out" },
			{ 1.6, { right = { 56, 0, 0 }, rightElbow = { 32 }, waist = { 0, 0, 0 }, body = { 0, 0, 0 }, head = { 0, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 }, left = { 0, 0, 0 }, leftElbow = { 0 } } },
		},
	},
}
