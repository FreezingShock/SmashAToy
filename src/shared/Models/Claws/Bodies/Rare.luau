-- Rare, "Tide Claw": the sea floor. A wave, then a coral reef and a treasure chest, then an
-- octopus that hugs the whole machine.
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
local WAVE = {
	"....www.....",
	"..wwaaaw....",
	".waaaaaaw...",
	"waasss.aa...",
	"wasss...w...",
	"aasss......w",
	"aassss...www",
	"assssssssaaa",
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

	if s == 1 then
		k.pixels("Wave", 0, 16.2, 0, 0.42, 1.8, WAVE, { w = WHITE, a = AQUA, s = SEA }, { anim = Kit.sway(0, 16.2, 3, 1.5) }, { w = 2.1 })
		return
	end

	-- sand and coral on the roof
	k.box("Sand", 0, 16.5, 0.2, 11.6, 0.5, 6.6, SAND)
	k.sides(function(side)
		local x = side * 4.7
		for i, c in { { 0, 1.6 }, { -0.7, 1.1 }, { 0.7, 1.3 } } do
			k.box("Coral", x + c[1], 16.7 + c[2] / 2, 1 + i * 0.2, 0.5, c[2], 0.5, if side < 0 then CORAL else ORANGE)
			k.box("CoralTip", x + c[1], 16.8 + c[2], 1 + i * 0.2, 0.7, 0.34, 0.7, if side < 0 then SUCKER else { 255, 206, 120 })
		end
		k.box("Kelp", side * 3.2, 17.6, -1.2, 0.4, 2.2, 0.3, { 50, 180, 110 }, { anim = Kit.sway(side * 3.2, 16.5, 9, 1.3, nil, side / 4) })
	end)

	if s == 2 then
		tube(k, -7.05, 2.2, 8.4)
		tube(k, 7.05, 2.2, 8.4)
		-- an open treasure chest
		k.box("Chest", 0, 17.3, 0, 3.4, 1.3, 2, { 134, 82, 44 })
		k.box("ChestBand", 0, 17.3, 0, 0.6, 1.36, 2.1, GOLD, { material = "Metal" })
		k.box("ChestLid", 0, 18.7, -0.9, 3.4, 0.5, 1.9, { 160, 100, 54 }, { rot = { -62, 0, 0 } })
		k.box("Treasure", 0, 18.05, 0.05, 3, 0.4, 1.6, { 255, 214, 70 }, { material = "Neon" })
		for i = -1, 1 do
			k.ball("Pearl", i * 0.9, 18.4, 0.3, 0.6, if i == 0 then { 255, 70, 90 } else WHITE, { material = if i == 0 then "Neon" else nil })
		end
		for i = 0, 3 do
			k.ball("Bubble", -1.2 + i * 0.8, 19.6 + (i % 2) * 0.7, 0, 0.4, FOAM, { material = "Neon", anim = Kit.bob(0.5, 1.4 + i * 0.2, i / 4) })
		end
		return
	end

	-- the octopus: head on the roof, two arms down each side
	local bob = Kit.bob(0.14, 1.4)
	k.box("Head", 0, 19.1, -0.4, 5.6, 4.4, 4.4, INK, { anim = bob })
	k.box("Head", 0, 21.4, -0.4, 4, 0.8, 3.2, INK, { anim = bob })
	k.box("Head", 0, 18.6, -0.4, 6.6, 2.4, 4.8, INK, { anim = bob })
	k.box("Spot", -1.6, 21.2, 1.0, 0.9, 0.5, 0.5, SUCKER, { anim = bob })
	k.box("Spot", 1.7, 20.8, 1.75, 0.7, 0.7, 0.2, SUCKER, { anim = bob })
	k.sides(function(side)
		k.box("Eye", side * 1.35, 19.2, 1.95, 1.3, 1.7, 0.5, WHITE, { anim = bob })
		k.box("Pupil", side * 1.2, 19.0, 2.2, 0.7, 1.0, 0.3, DARK, { anim = bob })
		k.neon("Shine", side * 1.35, 19.35, 2.36, 0.26, 0.26, 0.1, WHITE, { anim = bob })
		k.box("Cheek", side * 2.5, 18.0, 2.02, 0.7, 0.4, 0.2, { 255, 128, 160 }, { anim = bob })
		-- an arm over the roof edge, down the side and curling out at the floor
		local arm = {
			{ 4.4, 17.0, 1.4, 3.6, 1.2, 1.4 }, { 6.8, 16.5, 1.4, 1.7, 1.6, 1.4 }, { 7.2, 14.2, 1.4, 1.2, 3.4, 1.3 }, { 7.0, 10.4, 1.4, 1.1, 4.6, 1.2 },
			{ 7.3, 6.4, 1.4, 1.1, 3.8, 1.2 }, { 7.1, 3.0, 1.4, 1.1, 3.4, 1.2 }, { 7.6, 1.0, 1.9, 1.5, 0.9, 1.6 },
			{ 6.9, 16.4, -2.4, 1.5, 1.5, 1.2 }, { 7.1, 12.6, -2.4, 1.0, 6.4, 1.1 }, { 7.4, 6.6, -2.4, 1.0, 6, 1.1 }, { 7.8, 2.2, -2.2, 1.2, 3.4, 1.2 },
		}
		for _, a in arm do
			k.box("Arm", side * a[1], a[2], a[3], a[4], a[5], a[6], INK)
		end
		for i = 0, 5 do
			k.box("Sucker", side * 7.2, 2.6 + i * 2.3, 2.1, 0.6, 0.6, 0.24, SUCKER)
		end
		k.box("ArmTip", side * 8.3, 1.9, 2.4, 0.8, 1.4, 0.8, INK, { anim = Kit.sway(side * 8.3, 1, 14, 1.8, nil, side / 4) })
		-- two front arms play with the marquee
		k.box("FrontArm", side * 2.6, 17.0, 3.2, 1.1, 1.1, 2.2, INK)
		k.box("FrontArm", side * 2.6, 16.75, 4.4, 1, 0.9, 0.8, INK, { anim = Kit.sway(side * 2.6, 17, 6, 1.8, nil, side / 4) })
	end)
	k.box("Mouth", 0, 17.9, 2.02, 0.9, 0.36, 0.2, DARK, { anim = bob })
end
