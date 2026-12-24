-- Both hands on the gun; the barrel slams back, the marbles jump and the shoulders take it. Its flight is in Shots/blaster.
return {
	hit = 0.1,
	grip = -0.2,
	far = true,
	jolt = { 0.4, 0 },
	tip = { 0, 1.08, -2 },
	points = { muzzle = { 0, 1.08, -2 } },
	joints = { barrel = { at = { 0, 1.08, -1.1 } }, marbles = { at = { 0, 2.42, 0 } } },
	carry = { right = { 70, 0, 0 }, rightElbow = { 16 } },
	off = { 0, 0.75, -0.9 },
	moves = {
		{
			{ 0.1, { right = { 89, 0, 0 }, rightElbow = { 4 }, body = { -8, 0, 0 }, barrel = { 0, 0, 0, 0, 0, 0 }, marbles = { 0, 0, 0, 0, 0, 0 } } },
			{ 0.15, { right = { 118, 0, 0 }, body = { 14, 0, 0 }, head = { -8, 0, 0 }, barrel = { 0, 0, 0, 0, 0, 0.6 }, marbles = { 0, 70, 0, 0, 0.18, 0 } }, "out" },
			{ 0.34, { right = { 92, 0, 0 }, body = { 2, 0, 0 }, head = { 0, 0, 0 }, barrel = { 0, 0, 0, 0, 0, 0 }, marbles = { 0, 150, 0, 0, 0, 0 } } },
			{ 0.75, { right = { 70, 0, 0 }, rightElbow = { 16 }, body = { 0, 0, 0 } } },
		},
	},
}
