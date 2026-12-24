-- Squats under the weight, heaves it straight up with both arms, watches it go and flinches. Its flight is in Shots/anvil.
return {
	hit = 0.3,
	grip = 0,
	far = true,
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
	},
}
