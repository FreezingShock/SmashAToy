-- Two heavy hands on one hammer. client/Attack asks Shared/Combo for the swings; this is their style.
return {
	hit = 0.2,
	grip = -0.4,
	off = { 0, -1.05, 0 },
	tip = { 0, 1.95, -1.36 },
	carry = { right = { 88, 0, -36 }, rightElbow = { 17 }, tool = { -34, -35, -47 } },
	trail = { a = { 0, 1.15, -1.1 }, b = { 0, 2.75, -1.1 }, from = 0.11, to = 0.26, color = { 255, 214, 90 } },
	freeze = 0.07,
	jolt = { 0.35, 0.5 },
	combo = {
		length = 5, per = 1, lift = 84, side = 52, coil = 112, twist = 44, lean = 16,
		touch = { right = { 77, 0, -17 }, rightElbow = { 11 }, tool = { -79, -3, -57 } }, turn = 52,
	},
}
