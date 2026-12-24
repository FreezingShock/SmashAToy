-- Bare hands or gloves: quick alternating punches, and both fists down to finish. Shared/Combo makes
-- the punches up from this; nothing is held, so `tip` is the knuckles of whichever hand is punching.
return {
	hit = 0.13,
	grip = 0,
	bare = true, -- no model in the hand: client/Attack poses the empty arms
	tip = { 0, -0.2, 0 },
	carry = {},
	trail = { a = { -0.6, -0.3, 0 }, b = { 0.6, -0.3, 0 }, from = 0.04, to = 0.19, life = 0.2, sheds = "punch_shed" },
	swirl = { axis = "y", out = 0.85, long = 0.7 },
	aura = "punch_aura",
	freeze = 0.045,
	jolt = { 0.45, 0.15 },
	combo = { length = 8, per = 2, punch = true, twist = 36, lean = 12, kinds = { "straight", "hook", "upper", "haymaker" } },
}
