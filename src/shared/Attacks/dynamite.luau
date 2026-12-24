-- An overarm throw: leans back, whips forward, and a new bundle turns up once this one has blown. Its flight is in Shots/dynamite.
return {
	hit = 0.24,
	grip = 0,
	far = true,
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
	},
}
