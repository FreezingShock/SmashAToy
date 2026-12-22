-- a plain first version; see Shared/AttackPose for the format
return {
	hit = 0.25,
	grip = -0.2,
	far = true, -- its shot crosses the gap, so the body stays put
	tip = { 0, 1, -1 },
	points = { muzzle = { 0, 1, -1.5 } },
	moves = {
		{ { 0.25, { right = { 165, 0, 0 }, left = { 150, 0, 0 }, body = { 6, 0, 0 } }, "out" }, { 0.55, { right = { 120, 0, 0 }, left = { 110, 0, 0 }, body = { 0, 0, 0 } } } },
	},
}
