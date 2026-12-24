-- Held out in both hands and leaned into; the blade spins for as long as the button is down.
return {
	hit = 0.1,
	grip = -0.1,
	off = { -1.02, 1.06, -0.36 },
	tip = { 0, 1, -2.95 },
	joints = { blade = { at = { 0, 1, -1.86 } } },
	spins = { blade = { -2200, 0, 0 } },
	carry = { right = { 7, 0, -2 }, rightElbow = { 64 }, tool = { 12, 8, 10 } },
	work = "saw_work",
	swirl = { at = { 0, 1, -1.86 }, axis = "x", out = 1.4, long = 0.7 },
	aura = "saw_aura",
	buzz = 0.03,
	jolt = { 0.12, 0 },
	combo = {
		length = 20, per = 5, hold = true, twist = 14, lean = 15,
		kinds = { "smash", "wheel", "chop", "kick", "slash", "rise" },
		touch = { right = { 33, 0, -1 }, rightElbow = { 57 }, tool = { -4, 10, 30 } },
	},
}
