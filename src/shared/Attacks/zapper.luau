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
			{ 0.1, { right = { 88, 0, 0 }, rightElbow = { 4 }, body = { -6, 0, 0 } } },
			{ 0.18, { right = { 90, 0, 2 }, body = { -8, 0, 0 } } },
			{ 0.26, { right = { 86, 0, -2 }, body = { -7, 0, 0 } } },
			{ 0.34, { right = { 90, 0, 2 }, body = { -9, 0, 0 } } },
			{ 0.44, { right = { 87, 0, 0 }, body = { -10, 0, 0 }, coils = { 0, 0, 0, 0, 0, 0 } } },
			{ 0.5, { right = { 114, 0, 0 }, body = { 12, 0, 0 }, head = { -8, 0, 0 }, coils = { 0, 0, 0, 0, 0, 0.35 } }, "out" },
			{ 0.66, { right = { 94, 0, 0 }, body = { 2, 0, 0 }, head = { 0, 0, 0 }, coils = { 0, 0, 0, 0, 0, 0 } } },
			{ 0.9, { right = { 70, 0, 0 }, rightElbow = { 16 }, body = { 0, 0, 0 } } },
		},
	},
}
