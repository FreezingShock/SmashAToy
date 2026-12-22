-- Shoulders the tube, fires, and is shoved back a step by the blast. Its flight is in Shots/rocket.
return {
	hit = 0.16,
	grip = -0.2,
	far = true,
	jolt = { 1.2, 0 },
	tip = { 0, 1.05, -2.3 },
	points = { muzzle = { 0, 1.05, -2.3 }, vent = { 0, 1.05, 1.9 } },
	carry = { right = { 66, 0, 0 }, rightElbow = { 22 } },
	off = { 0, 0.2, -1.1 },
	hide = { nose = { 0.16, 1.5 } }, -- the rocket has left the tube
	moves = {
		{
			{ 0.16, { right = { 89, 0, 0 }, rightElbow = { 6 }, body = { -8, 0, 0 }, rightLeg = { -18, 0, 0 }, leftLeg = { 16, 0, 0 }, leftKnee = { -14 }, hop = { 0, -0.1, 0 } } },
			{ 0.23, { right = { 114, 0, 0 }, body = { 20, 0, 0 }, head = { -14, 0, 0 }, hop = { 0, 0.15, 0.8 } }, "out" },
			{ 0.5, { right = { 95, 0, 0 }, body = { 5, 0, 0 }, head = { 0, 0, 0 }, hop = { 0, 0, 0.5 } } },
			{ 1, { right = { 66, 0, 0 }, rightElbow = { 22 }, body = { 0, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, leftKnee = { 0 } } },
		},
	},
}
