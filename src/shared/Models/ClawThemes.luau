-- The claw machine's colors for each rarity. One machine is recolored to the rarity being
-- played, so every tier shares the same model. Roles match `role` in claw_machine.luau.
export type Theme = { body: { number }, trim: { number }, glow: { number }, floor: { number } }

local Themes: { [string]: Theme } = {
	Common = { body = { 112, 66, 224 }, trim = { 255, 79, 176 }, glow = { 53, 242, 208 }, floor = { 74, 52, 150 } },
	Uncommon = { body = { 18, 142, 86 }, trim = { 150, 236, 70 }, glow = { 255, 236, 90 }, floor = { 18, 92, 74 } },
	Rare = { body = { 34, 78, 226 }, trim = { 70, 196, 255 }, glow = { 150, 240, 255 }, floor = { 26, 52, 142 } },
	Epic = { body = { 92, 26, 170 }, trim = { 220, 60, 255 }, glow = { 255, 130, 240 }, floor = { 62, 22, 116 } },
	Legendary = { body = { 196, 48, 34 }, trim = { 255, 184, 40 }, glow = { 255, 226, 110 }, floor = { 122, 30, 36 } },
	Mythic = { body = { 214, 32, 138 }, trim = { 255, 150, 224 }, glow = { 255, 96, 255 }, floor = { 128, 22, 100 } },
	Divine = { body = { 214, 232, 255 }, trim = { 70, 216, 255 }, glow = { 130, 255, 255 }, floor = { 72, 120, 186 } },
}

return Themes
