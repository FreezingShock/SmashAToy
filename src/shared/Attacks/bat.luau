-- Big level swings from the hips that send parts flying. Shared/Combo makes them up from this.
return {
	hit = 0.26,
	grip = -0.2,
	off = { 0, -1.0, 0 },
	tip = { 0, 2.4, -0.2 },
	carry = { right = { 69, 0, -40 }, rightElbow = { 28 }, tool = { 3, -38, -42 } },
	trail = { a = { 0, 1.4, 0 }, b = { 0, 3.5, 0 }, from = 0.16, to = 0.36, color = { 255, 120, 120 }, life = 0.2 },
	freeze = 0.085,
	jolt = { 1.1, 0 },
	combo = {
		length = 4, per = 1, lift = 62, side = 60, coil = 112, twist = 62, lean = 10,
		kinds = { "cross", "wheel", "back", "rise", "chop", "kick", "slash" },
		touch = { right = { 80, 0, -19 }, rightElbow = { 4 }, tool = { -84, -2, -54 } }, turn = 50,
	},
}
