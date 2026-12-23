-- Braced in both hands with the body's weight behind it, rattling as the bit chews in.
return {
	hit = 0.12,
	grip = -0.1,
	off = { 0, 1.75, -0.05 },
	tip = { 0, 0.75, -2.7 },
	joints = { bit = { at = { 0, 0.75, -0.6 } } },
	spins = { bit = { 0, 0, 1500 } },
	carry = { right = { 0, 0, 0 }, rightElbow = { 70 }, tool = { 15, 0, 0 } },
	buzz = 0.07,
	jolt = { 0.16, 0 },
	combo = {
		length = 16, per = 4, stay = 3, hold = true, twist = 12, lean = 20,
		kinds = { "smash", "chop", "rise", "slash", "wheel", "kick" },
		touch = { right = { 24, 0, -8 }, rightElbow = { 58 }, tool = { 8, 0, 0 } },
	},
}
