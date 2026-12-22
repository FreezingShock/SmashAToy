-- a plain first version; see Shared/AttackPose for the format
return {
	hit = 0.22,
	grip = -0.2,
	far = true, -- its shot crosses the gap, so the body stays put
	tip = { 0, 1, -1 },
	points = { muzzle = { 0, 1, -1.5 } },
	moves = {
		{ { 0.12, { right = { 190, 0, 15 }, waist = { 0, -30, 0 } }, "out" }, { 0.22, { right = { 95, 0, 0 }, waist = { 0, 20, 0 } }, "into" }, { 0.47, { right = { 40, 0, -20 }, waist = { 0, 30, 0 } }, "out" } },
	},
}
