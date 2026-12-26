-- Braced in both hands with the body's weight behind it, rattling as the bit chews in.
return {
	hit = 0.12,
	grip = -0.1,
	off = { -1.02, 1.06, -0.36 },
	tip = { 0, 1.06, -2.8 },
	joints = { bit = { at = { 0, 1.06, -0.8 } }, orbit = { at = { 0, 1.06, 0.1 } } },
	idle = { orbit = { 0, 0, 120 } },
	spins = { bit = { 0, 0, 1500 } },
	carry = { right = { 38, 0, -3 }, rightElbow = { 37 }, tool = { -3, 19, 24 } },
	work = "drill_work",
	swirl = { at = { 0, 1.06, -1.3 }, axis = "z", out = 1.15, long = 2.2 },
	aura = "drill_aura",
	buzz = 0.07,
	jolt = { 0.16, 0 },
	combo = {
		length = 16, per = 4, hold = true, twist = 12, lean = 20,
		kinds = { "smash", "chop", "rise", "slash", "wheel", "kick" },
		touch = { right = { 56, 0, -15 }, rightElbow = { 28 }, tool = { -15, 1, 35 } },
	},
}
