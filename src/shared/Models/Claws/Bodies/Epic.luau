-- Epic, "Hex Claw": a witch's cat. Ears and slit eyes, then whiskers, paws and two ghosts,
-- then a hat, bat wings, a tail and floating crystals.
local Face = require(script.Parent.Parent.Face)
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

	-- the cat
	local FUR, EYE = { 104, 50, 170 }, { 255, 220, 70 }
	local wide, high = ({ 7.8, 10.4, 11 })[s], ({ 3.0, 3.7, 3.7 })[s]
	local top = 16.28 + high
	k.span("Head", -wide / 2, wide / 2, 16.28, top - 0.5, -2.8, Face.Front, FUR)
	k.span("HeadTop", -wide / 2 + 0.7, wide / 2 - 0.7, top - 0.5, top, -2.3, Face.Front - 0.4, FUR)
	local size = ({ 1.9, 2.5, 2.6 })[s]
	local ex, ey = ({ 1.75, 2.4, 2.5 })[s], 16.9 + size / 2
	Face.eyes(k, { x = ex, y = ey, z = Face.Front, w = size * 1.24, h = size, tilt = 10, socket = NIGHT, white = EYE, pw = size * 0.3, ph = size * 0.84, cross = 0.1, lid = VIOLET, joy = GOO })
	Face.teeth(k, { gum = NIGHT, color = WHITE, pointed = true, top = { { 0.5, 0.56, 0.5 }, { 1.7, 0.9, 1.5 }, { 2.9, 0.56, 0.5 }, { 4.1, 0.56, 0.5 } }, low = if s > 1 then { { 2.6, 0.7, 0.8 } } else nil })
	k.box("Nose", 0, 16.95, Face.Front + 0.1, 0.9, 0.4, 0.4, MAGENTA, { material = "Neon" })
	k.box("Nose", 0, 16.66, Face.Front + 0.08, 0.44, 0.3, 0.36, MAGENTA, { material = "Neon" })
	k.sides(function(side)
		-- an ear that flicks
		local flick = Kit.sway(side * (wide / 2 - 1.2), top, 3, 1.9, nil, side / 5)
		local x = side * (wide / 2 - 1.3)
		k.box("CatEar", x, top + 0.5, 0.6, 2.4, 1.2, 1.4, FUR, { anim = flick })
		k.box("CatEar", x + side * 0.24, top + 1.45, 0.6, 1.6, 0.8, 1.2, FUR, { anim = flick })
		k.box("CatEar", x + side * 0.44, top + 2.1, 0.6, 0.8, 0.6, 1, FUR, { anim = flick })
		k.box("EarInside", x, top + 0.6, 1.3, 1.3, 0.9, 0.2, MAGENTA, { anim = flick })
		k.box("EarInside", x + side * 0.24, top + 1.35, 1.2, 0.7, 0.7, 0.2, MAGENTA, { anim = flick })
	end)
	if s == 1 then
		return
	end

	Face.arms(k, { arm = FUR, joint = PLUM, hand = VIOLET, nail = WHITE })
	k.sides(function(side)
		for i = 0, 2 do
			k.box("Whisker", side * (wide / 2 + 0.7), 17.0 + i * 0.5, Face.Front - 0.1, 2.4, 0.14, 0.14, BONE, { rot = { 0, 0, side * (-10 + i * 12) }, anim = Kit.sway(side * wide / 2, 17.5, 3, 2.2, nil, i / 6) })
		end
		-- stripes over the brow
		k.box("Stripe", side * 1.1, top - 0.02, 0.6, 0.5, 0.16, 3, NIGHT)
		-- ghosts, or graves by the door
		if s == 2 then
			local float = Kit.bob(0.35, 1.3, side / 4)
			k.box("Ghost", side * 8.3, 3.2, 1.6, 1.5, 1.9, 1.1, WHITE, { transparency = 0.12, anim = float })
			k.box("Ghost", side * 8.3, 4.4, 1.6, 1.0, 0.5, 0.8, WHITE, { transparency = 0.12, anim = float })
			for i = -1, 1 do
				k.box("GhostHem", side * 8.3 + i * 0.52, 2.0, 1.6, 0.38, 0.5, 0.9, WHITE, { transparency = 0.12, anim = float })
			end
			for i = -1, 1, 2 do
				k.box("GhostEye", side * 8.3 + i * 0.3, 3.6, 2.18, 0.28, 0.46, 0.1, DARK, { anim = float })
			end
		end
	end)
	if s == 2 then
		return
	end

	-- its hat, between the ears
	local sway = Kit.sway(0, top, 2.4, 1.1)
	k.box("Brim", 0, top + 0.2, -0.2, 6.2, 0.4, 5, NIGHT, { anim = sway })
	k.box("HatBand", 0, top + 0.7, -0.2, 3.7, 0.6, 3.4, GOLD, { material = "Metal", anim = sway })
	k.box("Buckle", 0, top + 0.7, 1.56, 0.9, 0.6, 0.24, GOO, { material = "Neon", anim = sway })
	k.box("Hat", 0.1, top + 1.45, -0.2, 3.2, 1, 2.9, NIGHT, { anim = sway })
	k.box("Hat", 0.4, top + 2.3, -0.2, 2.2, 0.8, 2, NIGHT, { anim = sway })
	k.box("HatTip", 1.2, top + 2.85, -0.2, 1.9, 0.5, 1.2, VIOLET, { anim = sway })
	-- bat wings
	k.sides(function(side)
		local flap = Kit.sway(side * 6.2, 11, side * 5, 2.4)
		for i, w in { { 7.0, 11.6, 1.4, 5.8 }, { 8.0, 12.3, 1.0, 4.6 }, { 8.8, 12.9, 0.8, 3.2 } } do
			k.box("Wing", side * w[1], w[2], -1.6, w[3], w[4], 0.4, if i == 2 then VIOLET else PLUM, { anim = flap })
		end
		k.box("WingBone", side * 7.8, 14.8, -1.5, 3.2, 0.5, 0.6, BONE, { rot = { 0, 0, side * 14 }, anim = flap })
		k.box("Grave", side * 8.2, 1.5, 2.6, 1.6, 2.2, 0.7, { 128, 118, 160 })
		k.box("Grave", side * 8.2, 2.75, 2.6, 1.0, 0.5, 0.7, { 128, 118, 160 })
		k.neon("GraveMark", side * 8.2, 1.7, 2.98, 0.3, 1.1, 0.1, GOO)
		k.neon("GraveMark", side * 8.2, 1.9, 2.98, 0.9, 0.3, 0.14, GOO)
		crystal(k, side * 8.4, 8.2, 2.4, 0.9, if side < 0 then GOO else MAGENTA, Kit.bob(0.5, 1.5, side / 4))
	end)
	-- the tail curls up behind the right side
	for i, a in { { 6.8, 2.4, 1.0, 1.4 }, { 7.6, 3.4, 1.0, 2.6 }, { 7.9, 5.6, 0.9, 2.4 } } do
		k.box("Tail", a[1], a[2], -2.4, a[3], a[4], 0.9, if i == 2 then VIOLET else FUR)
	end
	k.box("TailTip", 8.0, 7.3, -2.4, 1.1, 1.4, 1.1, GOO, { material = "Neon", anim = Kit.sway(7.9, 5.6, 12, 1.7) })
end
