-- Rare, "Tide Claw": an octopus. A small one peeks over the roof, then it holds the desk beside
-- tubes of bubbles, then a captain with eight arms hugs the whole machine.
local Face = require(script.Parent.Parent.Face)
local Kit = require(script.Parent.Parent.Kit)

local WHITE, DARK, GOLD = Kit.White, Kit.Dark, Kit.Gold
local DEEP, SEA, AQUA, FOAM = { 16, 44, 128 }, { 34, 110, 222 }, { 84, 214, 246 }, { 214, 246, 255 }
local SAND, CORAL, ORANGE = { 246, 214, 150 }, { 255, 112, 130 }, { 255, 158, 58 }
local INK, SUCKER = { 236, 72, 120 }, { 255, 178, 196 }

local REEF = {
	"ddddddddddddddd",
	"ddddddddddddddd",
	"mmmmmddddddmmmm",
	"mmoommmdddmmmmm",
	"moooomommmmmmmm",
	"mmoommmmmmmyymm",
	"mmmmmmmmmyyyymy",
	"ammmmmmmmmmyymm",
	"aaamcmmmgmmmmaa",
	"aaaacccagaaaaaa",
	"sssscssssgsssss",
}

-- a tube of rising bubbles
local function tube(k: any, x: number, z: number, high: number)
	k.cyl("TubeBase", "y", x, 0.9, z, 0.9, 1.9, GOLD, { material = "Metal" })
	k.cyl("Tube", "y", x, 1.3 + high / 2, z, high, 1.4, AQUA, { material = "Glass", transparency = 0.6 })
	k.cyl("TubeCap", "y", x, 1.5 + high, z, 0.5, 1.8, GOLD, { material = "Metal" })
	for i = 0, 4 do
		k.ball("Bubble", x + (i % 2) * 0.36 - 0.18, 2.2 + i * (high - 1.8) / 4, z, 0.34 + (i % 3) * 0.16, FOAM, { material = "Neon", anim = Kit.bob(0.6, 1.5 + i * 0.3, i / 5) })
	end
end

return function(k: any, s: number)
	Kit.cabinet(k)
	Kit.emblem(k, { "...##...", "#.#####.", "#######o", "#.#####.", "...##..." }, ORANGE)
	k.pixels("Reef", 0, 4.2, -3.82, 0.755, 0.08, REEF, { d = SEA, m = DEEP, a = { 24, 74, 176 }, o = ORANGE, y = { 255, 226, 92 }, c = CORAL, g = { 70, 206, 130 }, s = SAND })
	-- waves painted along the sides
	k.sides(function(side)
		for i = 0, 4 do
			k.box("SideWave", side * 6.05, 1.3 + (i % 2) * 0.5, -3 + i * 1.5, 0.2, 1.2, 1.4, if i % 2 == 0 then AQUA else FOAM)
		end
	end)

	-- the octopus
	local wide, high = ({ 6.6, 9.2, 10 })[s], ({ 3.6, 4.4, 4.5 })[s]
	local top = 16.28 + high
	k.span("Head", -wide / 2, wide / 2, 16.28, 16.28 + high * 0.62, -2.8, Face.Front, INK)
	k.span("Head", -wide / 2 + 0.6, wide / 2 - 0.6, 16.28 + high * 0.62, top - 0.6, -2.4, Face.Front - 0.02, INK)
	k.span("HeadTop", -wide / 2 + 1.4, wide / 2 - 1.4, top - 0.6, top, -1.8, Face.Front - 0.7, INK)
	local w, h = ({ 1.8, 2.4, 2.6 })[s], ({ 2.3, 2.9, 3.0 })[s]
	Face.eyes(k, { x = ({ 1.5, 2.1, 2.3 })[s], y = 16.75 + h / 2 + 0.1, z = Face.Front, w = w, h = h, socket = { 150, 30, 84 }, pw = w * 0.62, ph = h * 0.4, lid = SUCKER, joy = ORANGE })
	k.sides(function(side)
		k.box("Cheek", side * (wide / 2 - 0.6), 16.95, Face.Front + 0.05, 0.8, 0.46, 0.3, { 255, 140, 170 })
		k.box("Spot", side * (wide / 2 - 0.9) - 0.3, top - 0.95, Face.Front, 0.7, 0.5, 0.2, SUCKER)
	end)
	Face.teeth(k, { gum = INK, color = FOAM, top = { { 0.62, 1.1, 0.9 }, { 2.0, 0.8, 0.5 }, { 3.1, 0.8, 0.5 }, { 4.2, 0.8, 0.5 } }, low = if s > 1 then { { 3.6, 0.8, 0.4 } } else nil })
	if s == 1 then
		k.box("Tuft", 0, top + 0.3, 0.4, 1.4, 0.6, 1.2, SUCKER, { anim = Kit.bob(0.12, 1.8) })
		return
	end
	Face.arms(k, { arm = INK, joint = Kit.mix(INK, SUCKER, 0.35), hand = INK, nail = SUCKER })
	if s == 2 then
		tube(k, -7.2, -1.6, 9.6)
		tube(k, 7.2, -1.6, 9.6)
		-- coral grown on its head
		k.sides(function(side)
			for i, c in { { 0, 1.5 }, { -0.7, 1.0 }, { 0.7, 1.2 } } do
				k.box("Coral", side * 2 + c[1], top + c[2] / 2, -0.4, 0.5, c[2], 0.5, if side < 0 then CORAL else ORANGE)
				k.box("CoralTip", side * 2 + c[1], top + c[2], -0.4, 0.7, 0.34, 0.7, if side < 0 then SUCKER else { 255, 206, 120 })
			end
		end)
		return
	end

	-- the captain's hat
	local tip = Kit.sway(0, top, 1.6, 1.4)
	k.box("Hat", 0, top + 0.25, 0.4, 8.4, 0.7, 4.4, DARK, { anim = tip })
	k.box("Hat", 0, top + 1.0, 0.9, 6.6, 1.1, 1.6, DARK, { anim = tip })
	k.box("Hat", 0, top + 1.8, 0.9, 3.8, 0.7, 1.4, DARK, { anim = tip })
	k.box("HatTrim", 0, top + 0.62, 2.0, 7.4, 0.24, 1.3, GOLD, { material = "Metal", anim = tip })
	k.pixels("HatSkull", 0, top + 0.8, 1.72, 0.26, 0.24, { ".###.", "#.#.#", "#####", ".#.#." }, { ["#"] = WHITE }, { anim = tip })
	k.sides(function(side)
		-- an arm over the roof edge, down the side and curling out at the floor
		local arm = {
			{ 6.9, 16.4, -2.4, 1.5, 1.5, 1.2 }, { 7.1, 12.6, -2.4, 1.0, 6.4, 1.1 }, { 7.4, 6.6, -2.4, 1.0, 6, 1.1 }, { 7.8, 2.2, -2.2, 1.2, 3.4, 1.2 },
		}
		for _, a in arm do
			k.box("Arm", side * a[1], a[2], a[3], a[4], a[5], a[6], INK)
		end
		for i = 0, 5 do
			k.box("Sucker", side * 7.75, 2.8 + i * 1.9, -2.4, 0.4, 0.6, 0.6, SUCKER)
		end
		k.box("ArmTip", side * 8.3, 1.5, 0.4, 1.0, 1.0, 4.4, INK)
		k.box("ArmTip", side * 8.4, 2.4, 2.6, 0.9, 1.8, 0.9, INK, { anim = Kit.sway(side * 8.3, 1, 12, 1.8, nil, side / 4) })
	end)
	-- a treasure chest it keeps an eye on
	k.box("Chest", 8.1, 1.1, 4.4, 2.2, 1.2, 1.6, { 134, 82, 44 })
	k.box("ChestBand", 8.1, 1.1, 4.4, 0.4, 1.26, 1.7, GOLD, { material = "Metal" })
	k.box("Treasure", 8.1, 1.8, 4.4, 1.9, 0.3, 1.3, { 255, 214, 70 }, { material = "Neon" })
end
