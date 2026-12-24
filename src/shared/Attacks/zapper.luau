-- Braces the gun with both hands while it charges, trembles, then the kick throws the arms up. Its flight is in Shots/zapper.
return {
	hit = 0.1,
	grip = -0.2,
	far = true,
	jolt = { 0.25, 0 },
	tip = { 0, 1.08, -2.72 },
	points = { muzzle = { 0, 1.08, -2.72 } },
	joints = { ball = { at = { 0, 1.08, -2.72 } }, coils = { at = { 0, 1.08, -1.5 } } },
	spins = { coils = { 0, 0, 720 } },
	carry = { right = { 70, 0, 0 }, rightElbow = { 16 } },
	off = { 0, 0.75, -1 },
	moves = {
		{
			{ 0.1, { right = { 88, 0, -20 }, rightElbow = { 4 }, waist = { 0, -22, 0 }, rightLeg = { -14, 0, 0 }, leftLeg = { 16, 0, 0 }, leftKnee = { -12 }, body = { -6, 0, 0 } } },
			{ 0.18, { right = { 90, 0, -18 }, body = { -8, 0, 0 } } },
			{ 0.26, { right = { 86, 0, -22 }, body = { -7, 0, 0 } } },
			{ 0.34, { right = { 90, 0, -18 }, body = { -9, 0, 0 } } },
			{ 0.44, { right = { 87, 0, -20 }, body = { -10, 0, 0 }, coils = { 0, 0, 0, 0, 0, 0 } } },
			{ 0.5, { right = { 112, 0, -16 }, waist = { 0, -34, 0 }, hop = { 0, 0, 0.3 }, body = { 12, 0, 0 }, head = { -8, 0, 0 }, coils = { 0, 0, 0, 0, 0, 0.35 } }, "out" },
			{ 0.66, { right = { 94, 0, -18 }, waist = { 0, -20, 0 }, body = { 2, 0, 0 }, head = { 0, 0, 0 }, coils = { 0, 0, 0, 0, 0, 0 } } },
			{ 0.9, { right = { 70, 0, 0 }, rightElbow = { 16 }, waist = { 0, 0, 0 }, body = { 0, 0, 0 }, head = { 0, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } } },
		},
		-- crouched, wrestling a gun that bucks harder and harder
		{
			{ 0.12, { right = { 26, 0, -16 }, rightElbow = { 66 }, waist = { 0, -20, 0 }, body = { -10, 0, 0 }, hop = { 0, -0.5, 0 }, rightLeg = { -14, 0, 10 }, leftLeg = { 44, 0, -8 }, rightKnee = { -28 }, leftKnee = { -52 } } },
			{ 0.2, { right = { 29, 0, -10 }, waist = { 0, -14, 3 }, head = { 0, 0, 4 } } },
			{ 0.28, { right = { 23, 0, -21 }, waist = { 0, -25, -3 }, head = { 0, 0, -4 } } },
			{ 0.36, { right = { 31, 0, -11 }, waist = { 0, -15, 4 }, head = { 0, 0, 5 } } },
			{ 0.44, { right = { 25, 0, -18 }, waist = { 0, -21, 0 }, head = { 0, 0, 0 }, coils = { 0, 0, 0, 0, 0, 0 } } },
			{ 0.5, { right = { 10, 0, -14 }, rightElbow = { 100 }, waist = { 14, -30, 0 }, body = { 6, 0, 0 }, hop = { 0, -0.2, 0.7 }, coils = { 0, 0, 0, 0, 0, 0.35 } }, "out" },
			{ 0.68, { right = { 28, 0, -14 }, rightElbow = { 66 }, waist = { 0, -18, 0 }, hop = { 0, -0.35, 0.3 }, coils = { 0, 0, 0, 0, 0, 0 } } },
			{ 0.95, { right = { 70, 0, 0 }, rightElbow = { 16 }, waist = { 0, 0, 0 }, body = { 0, 0, 0 }, head = { 0, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } } },
		},
		-- charged pointing at the sky, then brought down like a gavel
		{
			{ 0.14, { right = { 168, 0, -6 }, rightElbow = { 4 }, waist = { 0, -10, 0 }, body = { 8, 0, 0 }, head = { 22, 0, 0 }, rightLeg = { -10, 0, 0 }, leftLeg = { 12, 0, 0 } }, "out" },
			{ 0.24, { right = { 172, 0, -2 }, body = { 10, 0, 3 } } },
			{ 0.32, { right = { 168, 0, -9 }, body = { 12, 0, -3 }, hop = { 0, 0.15, 0.1 } } },
			{ 0.44, { right = { 88, 0, -18 }, waist = { 0, -20, 0 }, body = { -16, 0, 0 }, head = { 4, 0, 0 }, hop = { 0, -0.3, -0.3 }, leftLeg = { 38, 0, 0 }, leftKnee = { -40 }, rightLeg = { -22, 0, 0 }, coils = { 0, 0, 0, 0, 0, 0 } }, "into" },
			{ 0.5, { right = { 116, 0, -14 }, waist = { 0, -30, 0 }, body = { 10, 0, 0 }, head = { -8, 0, 0 }, hop = { 0, 0.1, 0.4 }, coils = { 0, 0, 0, 0, 0, 0.35 } }, "out" },
			{ 0.68, { right = { 92, 0, -16 }, waist = { 0, -18, 0 }, body = { 0, 0, 0 }, coils = { 0, 0, 0, 0, 0, 0 } } },
			{ 0.95, { right = { 70, 0, 0 }, rightElbow = { 16 }, waist = { 0, 0, 0 }, body = { 0, 0, 0 }, head = { 0, 0, 0 }, hop = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftLeg = { 0, 0, 0 }, rightKnee = { 0 }, leftKnee = { 0 } } },
		},
	},
}
