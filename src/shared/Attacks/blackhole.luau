-- Lobs the ball underarm, leans away from the pull with a hand up, and lets go when it shuts. Its flight is in Shots/blackhole.
return {
	hit = 0.2,
	grip = 0,
	far = true,
	tip = { 0, 2.2, 0 },
	points = { muzzle = { 0, 2.2, 0 } },
	joints = { ring = { at = { 0, 2.2, 0 } } },
	spins = { ring = { 0, 200, 0 } },
	carry = { right = { 56, 0, 0 }, rightElbow = { 32 } },
	hide = { orb = { 0.2, 2.2 }, ring = { 0.2, 2.2 } },
	moves = {
		{
			{ 0.11, { right = { -30, 0, 0 }, rightElbow = { 10 }, body = { -12, -14, 0 } } },
			{ 0.2, { right = { 96, 0, 0 }, rightElbow = { 0 }, body = { 2, 8, 0 }, left = { -20, 0, 0 } }, "into" },
			{ 0.55, { right = { 100, 0, 0 }, left = { 118, 0, 24 }, body = { 14, 0, 0 }, rightLeg = { 22, 0, 0 }, leftLeg = { -10, 0, 0 } } },
			{ 0.9, { right = { 96, 0, 5 }, left = { 124, 0, 20 }, body = { 18, 3, 0 }, hop = { 0, 0, -0.25 } } },
			{ 1.38, { right = { 102, 0, -5 }, left = { 116, 0, 24 }, body = { 22, -3, 0 }, hop = { 0, 0, -0.45 } } },
			{ 1.56, { right = { 60, 0, 10 }, left = { 30, 0, -20 }, body = { -16, 0, 0 }, hop = { 0, 0, 0 } }, "out" },
			{ 1.95, { right = { 56, 0, 0 }, left = { 0, 0, 0 }, rightElbow = { 32 }, body = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 } } },
		},
	},
}
