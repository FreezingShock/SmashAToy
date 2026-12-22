-- A backhand spin throw, and the hand stays out to catch it. Its flight is in Shots/disc.
return {
	hit = 0.2,
	grip = 0,
	far = true,
	jolt = { 0.3, 0 },
	tip = { 0, 0.3, -0.7 },
	points = { muzzle = { 0, 0.3, -0.7 } },
	joints = { disc = { at = { 0, 0.3, -0.7 } } },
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
	},
}
