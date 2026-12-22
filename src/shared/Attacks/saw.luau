-- Held out in both hands and leaned into; the blade spins for as long as the button is down.
return {
	hit = 0.1,
	grip = -0.1,
	off = { 0, 1.75, -0.35 },
	tip = { 0, 0.65, -2.6 },
	joints = { blade = { at = { 0, 0.65, -1.7 } } },
	spins = { blade = { -2200, 0, 0 } },
	carry = { right = { 5, 0, 0 }, rightElbow = { 70 }, tool = { 10, 0, 0 } },
	buzz = 0.03,
	jolt = { 0.12, 0 },
	combo = {
		length = 20, per = 5, hold = true, twist = 14, lean = 15,
		kinds = { "smash", "wheel", "chop", "kick", "slash", "rise" },
		touch = { right = { 30, 0, -8 }, rightElbow = { 52 }, tool = { 6, 0, 0 } },
	},
}
