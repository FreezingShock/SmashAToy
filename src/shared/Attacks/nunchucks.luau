-- One stick in the hand; the other whips round it. Four strokes that run into each other: down,
-- up, down across, and a full spin.
return {
	hit = 0.11,
	grip = 0,
	tip = { 0, 3.75, 0 },
	tipOn = "stick",
	joints = {
		link1 = { at = { 0, 1, 0 } },
		link2 = { at = { 0, 1.3, 0 }, parent = "link1" },
		link3 = { at = { 0, 1.6, 0 }, parent = "link2" },
		stick = { at = { 0, 1.95, 0 }, parent = "link3" },
	},
	chain = { "link1", "link2", "link3", "stick" },
	carry = { right = { 10, 0, 6 }, rightElbow = { 80 }, tool = { -20, 0, 0 }, left = { 35, 0, -4 }, leftElbow = { 85 } },
	trail = { a = { 0, 2.4, 0 }, b = { 0, 3.75, 0 }, on = "stick", from = 0.03, to = 0.2, color = { 140, 255, 170 }, life = 0.13 },
	freeze = 0.02,
	jolt = { 0.2, 0.05 },
	moves = {
		{
			{ 0.05, { right = { 140, 0, 10 }, rightElbow = { 50 }, tool = { 20, 0, 0 }, waist = { 4, -20, 0 }, flail = { 235, 10 } }, "out" },
			{ 0.11, {
				right = { 72, 0, -6 }, rightElbow = { 12 }, tool = { -40, 0, 0 }, waist = { -12, 16, 0 }, flail = { 95, 0 },
				left = { 60, 0, -10 }, leftElbow = { 90 }, rightLeg = { 20, 0, 0 }, leftLeg = { -18, 0, 0 }, rightKnee = { -24 }, hop = { 0, -0.15, 0 },
			} },
			{ 0.27, { right = { 40, 0, -10 }, rightElbow = { 40 }, flail = { 5, -20 } }, "out" },
		},
		{
			{ 0.05, { right = { 15, 0, -20 }, rightElbow = { 40 }, tool = { -30, 0, 0 }, waist = { -6, 24, 0 }, flail = { -35, -20 } }, "out" },
			{ 0.11, {
				right = { 82, 0, 0 }, rightElbow = { 12 }, tool = { -50, 0, 0 }, waist = { -4, -10, 0 }, flail = { 85, 0 },
				rightLeg = { -14, 0, 0 }, leftLeg = { 20, 0, 0 }, leftKnee = { -24 }, hop = { 0, 0.1, 0 },
			} },
			{ 0.27, { right = { 120, 0, 12 }, rightElbow = { 40 }, flail = { 175, 20 } }, "out" },
		},
		{
			{ 0.05, { right = { 125, 0, -35 }, rightElbow = { 60 }, tool = { 10, 0, 0 }, waist = { 0, 34, 0 }, flail = { 230, -40 } }, "out" },
			{ 0.11, {
				right = { 74, 0, 12 }, rightElbow = { 10 }, tool = { -40, 0, 0 }, waist = { -10, -18, 0 }, flail = { 95, 5 },
				rightLeg = { 22, 0, 0 }, leftLeg = { -16, 0, 0 }, rightKnee = { -26 }, hop = { 0, -0.15, 0 },
			} },
			{ 0.27, { right = { 40, 0, 40 }, rightElbow = { 30 }, flail = { -20, 40 } }, "out" },
		},
		{
			{ 0.11, {
				right = { 84, 0, 0 }, rightElbow = { 14 }, tool = { -30, 0, 0 }, waist = { -6, 20, 0 }, flail = { -270, 0 },
				rightLeg = { -10, 0, 0 }, leftLeg = { 14, 0, 0 }, hop = { 0, 0.3, 0 },
			}, "linear" },
			{ 0.27, { right = { 60, 0, 0 }, rightElbow = { 50 }, waist = { 0, 0, 0 }, flail = { -480, 0 }, hop = { 0, 0, 0 } }, "out" },
		},
	},
}
