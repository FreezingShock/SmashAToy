-- a plain first version; see Shared/AttackPose for the format
return {
	hit = 0.15,
	grip = -0.2,
	far = true, -- its shot crosses the gap, so the body stays put
	tip = { 0, 1, -1 },
	points = { muzzle = { 0, 1, -1.5 } },
	moves = {
		{ { 0.15, { right = { 90, 0, 0 }, tool = { 0, 0, 0 } } }, { 0.21, { right = { 112, 0, 0 }, waist = { 0, -8, 0 } }, "out" }, { 0.45, { right = { 90, 0, 0 }, waist = { 0, 0, 0 } } } },
	},
}
