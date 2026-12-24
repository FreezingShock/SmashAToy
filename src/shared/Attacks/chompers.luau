-- Wound up with the free hand, then tossed underarm. client/Attacks/chompers walks them over the toy.
return {
	hit = 0.4,
	grip = 0,
	far = true,
	tip = { 0, 1.5, -0.8 },
	points = { muzzle = { 0, 0.5, 0 } },
	joints = {
		lower = { at = { 0, 0, 0 } },
		jaw = { at = { 0, 1.5, 0.66 } },
		key = { at = { 1.42, 1.12, 0.3 } },
	},
	carry = { right = { 10, 0, -4 }, rightElbow = { 80 }, tool = { 0, 0, 0 } },
	events = { { 0.02, "wind" }, { 0.12, "wind" }, { 0.22, "wind" } },
	moves = {
		{
			{ 0.06, {
				right = { 30, 0, -14 }, rightElbow = { 72 }, left = { 42, 0, 22 }, leftElbow = { 70 }, waist = { -4, -10, 0 }, head = { -14, 0, 0 },
				key = { 0, 0, 0 }, jaw = { 0, 0, 0 },
			}, "out" },
			{ 0.24, { key = { 1080, 0, 0 }, jaw = { 28, 0, 0 }, left = { 42, 0, 30 } }, "linear" },
			{ 0.31, { right = { -30, 0, 0 }, rightElbow = { 20 }, left = { 20, 0, -10 }, waist = { -12, -22, 0 }, leftLeg = { 18, 0, 0 } }, "out" },
			{ 0.4, {
				right = { 95, 0, -4 }, rightElbow = { 5 }, waist = { 4, 22, 0 }, head = { 4, 0, 0 }, jaw = { 5, 0, 0 },
				leftLeg = { 24, 0, 0 }, rightLeg = { -20, 0, 0 },
			}, "into" },
			{ 0.7, {
				right = { 120, 0, -10 }, waist = { 0, 0, 0 }, left = { 0, 0, 0 }, leftElbow = { 0 }, leftLeg = { 0, 0, 0 }, rightLeg = { 0, 0, 0 },
			}, "out" },
		},
	},
}
