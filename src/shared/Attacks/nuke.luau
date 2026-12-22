-- Heaves the bomb up, looks after it, then ducks with both arms over the head. Its flight is in Shots/nuke.
return {
	hit = 0.3,
	grip = 0,
	far = true,
	jolt = { 0, 1.6 },
	tip = { 0, 1.6, 0 },
	points = { muzzle = { 0, 1.6, 0 } },
	carry = { right = { 56, 0, 0 }, rightElbow = { 32 } },
	hide = { bomb = { 0.3, 5 } },
	moves = {
		{
			{ 0.17, { right = { 28, 0, -8 }, left = { 32, 0, 8 }, body = { -24, 0, 0 }, hop = { 0, -0.6, 0 }, rightLeg = { 48, 0, 0 }, leftLeg = { 48, 0, 0 }, rightKnee = { -80 }, leftKnee = { -80 } } },
			{ 0.3, { right = { 174, 0, 0 }, left = { 172, 0, 0 }, rightElbow = { 0 }, body = { 10, 0, 0 }, hop = { 0, 0.6, 0 }, head = { 26, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } }, "into" },
			{ 0.6, { right = { 30, 0, 10 }, left = { 128, 0, 20 }, leftElbow = { 30 }, body = { 6, 0, 0 }, hop = { 0, 0, 0 }, head = { 30, 0, 0 } } },
			{ 2, { right = { 26, 0, 10 }, left = { 134, 0, 20 }, body = { 8, 0, 0 }, head = { 32, 0, 0 } } },
			{ 2.4, { right = { 150, 0, -10 }, left = { 150, 0, 10 }, rightElbow = { 80 }, leftElbow = { 80 }, body = { -26, 0, 0 }, head = { -24, 0, 0 }, hop = { 0, -0.7, 0 }, rightLeg = { 48, 0, 0 }, leftLeg = { 48, 0, 0 }, rightKnee = { -80 }, leftKnee = { -80 } } },
			{ 3.5, { right = { 152, 0, -10 }, left = { 152, 0, 10 }, body = { -28, 0, 0 }, hop = { 0, -0.7, 0 } } },
			{ 4, { right = { 56, 0, 0 }, left = { 0, 0, 0 }, rightElbow = { 32 }, leftElbow = { 0 }, body = { 0, 0, 0 }, head = { 0, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } } },
		},
	},
}
