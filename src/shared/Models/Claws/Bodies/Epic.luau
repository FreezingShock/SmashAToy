-- Epic, "Hex Claw": a witch's cabinet. A small hat, then a cauldron with ghosts, then a giant hat
-- with a face, bat wings and floating crystals.
local Kit = require(script.Parent.Parent.Kit)

local WHITE, DARK, GOLD = Kit.White, Kit.Dark, Kit.Gold
local NIGHT, PLUM, VIOLET, MAGENTA = { 38, 20, 66 }, { 78, 34, 132 }, { 138, 66, 220 }, { 226, 84, 255 }
local GOO, BONE = { 130, 255, 146 }, { 232, 222, 240 }

local MOON = {
	"nnnnnnnnnnnnnnn",
	"n*nnnnnmmmmnnnn",
	"nnnnnnmmmmmmnn*",
	"nnbnbnmmmommnnn",
	"nnbbbnmommmmnnn",
	"nnnbnnmmmmmmnnn",
	"nnnnnnnmmmmnbnb",
	"nnn*nnnnnnnnbbb",
	"nnnnpnnnnnnnnbn",
	"nnppppnnnppnpnn",
	"ppppppppppppppp",
}

local function crystal(k: any, x: number, y: number, z: number, size: number, color: any, anim: any)
	k.box("Crystal", x, y, z, size * 0.7, size * 1.5, size * 0.7, color, { material = "Neon", rot = { 0, 45, 0 }, anim = anim })
	k.box("CrystalTip", x, y + size * 0.95, z, size * 0.4, size * 0.5, size * 0.4, WHITE, { material = "Neon", rot = { 0, 45, 0 }, anim = anim })
	k.box("CrystalTip", x, y - size * 0.95, z, size * 0.4, size * 0.5, size * 0.4, color, { rot = { 0, 45, 0 }, anim = anim })
end

return function(k: any, s: number)
	Kit.cabinet(k, { button = { 90, 240, 110 } })
	Kit.emblem(k, { ".#####.", "#######", "#..#..#", "#######", ".##.##.", ".#.#.#." }, GOO)
	k.pixels("Moon", 0, 4.2, -3.82, 0.755, 0.08, MOON, { n = NIGHT, m = { { 255, 240, 190 }, { material = "Neon", transparency = 0.15 } }, o = { 226, 200, 150 }, b = VIOLET, p = PLUM, ["*"] = { WHITE, { material = "Neon" } } })
	-- arched windows glowing on the sides
	k.sides(function(side)
		for i = -1, 1 do
			k.box("Window", side * 6.03, 1.9, i * 2.3, 0.16, 1.9, 1.3, DARK)
			k.neon("WindowGlow", side * 6.08, 1.9, i * 2.3, 0.16, 1.4, 0.9, if i == 0 then GOO else { 255, 176, 70 }, { anim = Kit.blink(i / 3, 0.5) })
		end
	end)

	if s == 1 then
		local sway = Kit.sway(0, 16.3, 3, 1.2)
		k.box("Brim", 0, 16.5, 0, 5, 0.4, 4.4, PLUM)
		k.box("HatBand", 0, 17.0, 0, 3, 0.6, 3, GOLD, { material = "Metal" })
		k.box("Hat", 0, 17.8, 0, 2.6, 1.1, 2.6, PLUM, { anim = sway })
		k.box("Hat", 0.2, 18.8, 0, 1.8, 1, 1.8, PLUM, { anim = sway })
		k.box("HatTip", 0.8, 19.5, 0, 1.4, 0.6, 1, VIOLET, { anim = sway })
		return
	end

	-- crystals grow out of the roof corners
	k.sides(function(side)
		crystal(k, side * 4.9, 17.6, 1.6, 1.2, MAGENTA, nil)
		crystal(k, side * 3.9, 17.1, 2.4, 0.8, GOO, nil)
		crystal(k, side * 5.3, 17.0, 0, 0.8, VIOLET, nil)
		-- bone trim down the posts
		for i = 0, 3 do
			k.box("Bone", side * 5.95, 5.8 + i * 2.1, 4.24, 0.9, 0.34, 0.3, BONE)
		end
	end)

	if s == 2 then
		-- a bubbling cauldron and two ghosts
		k.cyl("Cauldron", "y", 0, 17.4, 0, 1.8, 4, NIGHT)
		k.cyl("CauldronRim", "y", 0, 18.4, 0, 0.4, 4.4, { 70, 46, 104 })
		k.cyl("Brew", "y", 0, 18.58, 0, 0.2, 3.7, GOO, { material = "Neon" })
		for i = 0, 4 do
			k.ball("BrewBubble", -1.2 + i * 0.6, 18.9 + (i % 2) * 0.5, 0.5 - (i % 3) * 0.5, 0.4 + (i % 3) * 0.2, GOO, { material = "Neon", anim = Kit.bob(0.5, 2 + i * 0.3, i / 5) })
		end
		k.box("Ladle", 1.5, 19.7, -0.4, 0.3, 3, 0.3, { 150, 96, 54 }, { rot = { 0, 0, -24 }, anim = Kit.spin(0, 0, 50) })
		k.pixels("CauldronFace", 0, 16.8, 2.0, 0.34, 0.2, { "#.#", "...", "###" }, { ["#"] = { GOO, { material = "Neon" } } })
		k.sides(function(side)
			local float = Kit.bob(0.35, 1.3, side / 4)
			k.box("Ghost", side * 7.3, 10, 2.4, 1.6, 2, 1.2, WHITE, { transparency = 0.12, anim = float })
			k.box("Ghost", side * 7.3, 11.2, 2.4, 1.1, 0.6, 0.9, WHITE, { transparency = 0.12, anim = float })
			for i = -1, 1 do
				k.box("GhostHem", side * 7.3 + i * 0.55, 8.8, 2.4, 0.4, 0.5, 1, WHITE, { transparency = 0.12, anim = float })
			end
			k.box("GhostEye", side * 7.3 - 0.32, 10.4, 3.02, 0.3, 0.5, 0.1, DARK, { anim = float })
			k.box("GhostEye", side * 7.3 + 0.32, 10.4, 3.02, 0.3, 0.5, 0.1, DARK, { anim = float })
		end)
		return
	end

	-- the giant hat, alive
	local sway = Kit.sway(0, 16.4, 2.4, 1.1)
	k.box("Brim", 0, 16.7, 0, 12.6, 0.6, 7.6, PLUM)
	k.box("BrimEdge", 0, 16.7, 0, 10.6, 0.56, 8.8, VIOLET)
	k.box("HatBand", 0, 17.4, -0.2, 7.4, 0.9, 5.8, GOLD, { material = "Metal" })
	k.box("Buckle", 0, 17.4, 2.75, 1.5, 0.9, 0.3, GOO, { material = "Neon" })
	k.box("Hat", 0, 18.6, -0.3, 6.6, 1.6, 5.2, PLUM, { anim = sway })
	k.box("Hat", 0.2, 19.9, -0.3, 5, 1.2, 4.2, PLUM, { anim = sway })
	k.box("Hat", 0.7, 20.9, -0.3, 3.4, 1, 3, PLUM, { anim = sway })
	k.box("HatTip", 1.9, 21.6, -0.3, 2.8, 0.7, 1.9, VIOLET, { anim = sway })
	k.box("HatTip", 3.4, 21.2, -0.3, 0.9, 0.8, 1.1, VIOLET, { anim = sway })
	k.sides(function(side)
		k.box("HatEye", side * 1.3, 19.95, 1.86, 1.4, 0.6, 0.2, { 255, 214, 80 }, { material = "Neon", rot = { 0, 0, side * 18 }, anim = sway })
	end)
	k.pixels("HatGrin", 0, 18.05, 2.36, 0.38, 0.2, { "#.......#", "##.#.#.##", ".#######." }, { ["#"] = { { 255, 214, 80 }, { material = "Neon" } } }, { anim = sway })
	-- bat wings
	k.sides(function(side)
		for i, w in { { 7.0, 10.6, 1.4, 6.2 }, { 8.0, 11.4, 1.0, 4.8 }, { 8.8, 12.0, 0.8, 3.2 } } do
			k.box("Wing", side * w[1], w[2], -1.6, w[3], w[4], 0.4, if i == 2 then VIOLET else PLUM, { anim = Kit.sway(side * 6.2, 11, side * 5, 2.4) })
		end
		k.box("WingBone", side * 7.8, 13.9, -1.5, 3.2, 0.5, 0.6, BONE, { rot = { 0, 0, side * 14 }, anim = Kit.sway(side * 6.2, 11, side * 5, 2.4) })
		-- gravestones by the door
		k.box("Grave", side * 7.8, 1.6, 2.8, 1.7, 2.4, 0.7, { 128, 118, 160 })
		k.box("Grave", side * 7.8, 2.95, 2.8, 1.1, 0.5, 0.7, { 128, 118, 160 })
		k.neon("GraveMark", side * 7.8, 1.9, 3.18, 0.3, 1.1, 0.1, GOO)
		k.neon("GraveMark", side * 7.8, 2.1, 3.18, 0.9, 0.3, 0.1, GOO)
		crystal(k, side * 7.6, 6.4, 2.6, 1.1, if side < 0 then GOO else MAGENTA, Kit.bob(0.5, 1.5, side / 4))
	end)
	for i = 0, 3 do
		local orbit = Kit.spin(0, 0.4, 36, 0.3)
		orbit.phase = i / 4
		local a = i * math.pi / 2
		crystal(k, math.cos(a) * 3.8, 20.2, math.sin(a) * 3.8 + 0.4, 0.6, if i % 2 == 0 then MAGENTA else GOO, orbit)
	end
end
