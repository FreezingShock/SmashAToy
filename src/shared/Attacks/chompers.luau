-- Wound up with the free hand, then tossed underarm. client/Attacks/chompers walks them over the toy.
return {
	hit = 0.4,
	grip = 0,
	far = true,
	thrown = true,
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
		-- held up, wound, and tossed over the head with a hop
		{
			{ 0.06, {
				right = { 70, 0, -20 }, rightElbow = { 60 }, left = { 84, 0, 24 }, leftElbow = { 60 }, waist = { 4, 0, 0 }, head = { 8, 0, 0 },
				key = { 0, 0, 0 }, jaw = { 0, 0, 0 },
			}, "out" },
			{ 0.24, { key = { 1080, 0, 0 }, jaw = { 28, 0, 0 }, left = { 84, 0, 34 }, hop = { 0, -0.4, 0 }, leftLeg = { 34, 0, 0 }, rightLeg = { 34, 0, 0 }, leftKnee = { -58 }, rightKnee = { -58 } }, "linear" },
			{ 0.31, { right = { 178, 0, 4 }, rightElbow = { 40 }, left = { 60, 0, -10 }, waist = { 14, -14, 0 }, hop = { 0, 0.4, 0 } }, "out" },
			{ 0.4, {
				right = { 104, 0, -4 }, rightElbow = { 0 }, left = { -10, 0, -20 }, waist = { -14, 14, 0 }, head = { 4, 0, 0 }, jaw = { 5, 0, 0 }, hop = { 0, 0.9, -0.2 },
				leftLeg = { 10, 0, 0 }, rightLeg = { -24, 0, 0 }, leftKnee = { -20 }, rightKnee = { -40 },
			}, "into" },
			{ 0.55, { hop = { 0, -0.2, -0.2 }, leftLeg = { 20, 0, 0 }, rightLeg = { 20, 0, 0 }, leftKnee = { -36 }, rightKnee = { -36 } } },
			{ 0.75, {
				right = { 120, 0, -10 }, waist = { 0, 0, 0 }, left = { 0, 0, 0 }, leftElbow = { 0 }, leftLeg = { 0, 0, 0 }, rightLeg = { 0, 0, 0 }, leftKnee = { 0 }, rightKnee = { 0 }, hop = { 0, 0, 0 },
			}, "out" },
		},
	},
}
