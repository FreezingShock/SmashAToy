-- One stick in the hand; the other whips round it. Shared/Combo makes up the flurries from this.
return {
	hit = 0.11,
	grip = 0,
	tip = { 0, 3.85, 0 },
	tipOn = "stick",
	joints = {
		link1 = { at = { 0, 1, 0 } },
		link2 = { at = { 0, 1.28, 0 }, parent = "link1" },
		link3 = { at = { 0, 1.58, 0 }, parent = "link2" },
		stick = { at = { 0, 1.95, 0 }, parent = "link3" },
	},
	chain = { "link1", "link2", "link3", "stick" },
	carry = { right = { 10, 0, 6 }, rightElbow = { 80 }, tool = { -20, 0, 0 }, left = { 35, 0, -4 }, leftElbow = { 85 } },
	trail = { a = { 0, 2.4, 0 }, b = { 0, 3.9, 0 }, on = "stick", from = 0.03, to = 0.2, life = 0.13, sheds = "chuck_shed" },
	swirl = { at = { 0, 3, 0 }, axis = "y", out = 0.65, long = 1.4, on = "stick" },
	aura = "chuck_aura",
	freeze = 0.025,
	jolt = { 0.2, 0.05 },
	combo = {
		length = 12, per = 3, whip = true, lift = 66, side = 44, coil = 60, twist = 30, lean = 11,
		touch = { right = { 74, 0, 0 }, rightElbow = { 12 }, tool = { -40, 0, 0 } },
	},
}
