-- What each bag of shared/Bags looks like in 3D, one shape for every bag, in the pieces of
-- ToolModels: { size, offset, color, material, shape?, rot? }. The front is towards -Z and the
-- lowest piece stands near y 0. `BagModels[id](color, trim)` takes the bag's own colors.
-- The biggest piece carries what a tier adds (TierLook), so it is always the body.
type Color = { number }
type Specs = { any }

local STEEL, DARK, INK = { 186, 196, 220 }, { 92, 98, 124 }, { 40, 36, 66 }
local PINK, GOLD, RED, WHITE = { 255, 92, 190 }, { 255, 200, 56 }, { 235, 64, 84 }, { 255, 255, 255 }
local GREEN, CYAN, ORANGE, BLUE = { 86, 214, 98 }, { 80, 232, 255 }, { 255, 150, 50 }, { 66, 135, 245 }
local PLAIN, LIT = "SmoothPlastic", "Neon"

local function shade(color: Color, share: number): Color
	return { color[1] * share, color[2] * share, color[3] * share }
end

-- adds the same piece on the left and the right; `rot` is for the right one
local function both(out: Specs, size: { number }, at: { number }, color: Color, material: string, shape: string?, rot: { number }?)
	for _, side in { -1, 1 } do
		local turn = rot and { rot[1], rot[2] * side, rot[3] * side }
		table.insert(out, { size, { at[1] * side, at[2], at[3] }, color, material, shape, rot = turn })
	end
end

-- the two straps on the back of a pack
local function straps(out: Specs, y: number, tall: number, back: number, color: Color)
	both(out, { 0.46, tall, 0.26 }, { 0.85, y, back + 0.2 }, color, PLAIN)
	both(out, { 0.5, 0.3, 0.34 }, { 0.85, y - tall * 0.3, back + 0.22 }, STEEL, PLAIN)
end

-- parts poking out of the top, so it reads as a bag of toy pieces
local function loot(out: Specs, y: number, colors: { Color }, wide: number)
	for i, color in colors do
		local x = ((i - 0.5) / #colors - 0.5) * wide
		table.insert(out, { { 0.6, 0.6, 0.6 }, { x, y + 0.16 * (i % 2), 0.12 * (if i % 2 == 0 then 1 else -1) }, color, PLAIN,
			rot = { 20 * (i % 3), 25 * i, 14 * (if i % 2 == 0 then 1 else -1) } })
	end
end

local BagModels: { [string]: (Color, Color) -> Specs } = {}

function BagModels.sack(color, trim)
	local out: Specs = {
		{ { 3, 3.3, 1.8 }, { 0, 1.65, 0 }, color, PLAIN },
		{ { 3.14, 0.22, 1.94 }, { 0, 0.7, 0 }, shade(color, 0.88), PLAIN }, -- a crease
		{ { 1.5, 1.3, 0.12 }, { 0, 1.75, -0.92 }, WHITE, PLAIN, rot = { 0, 0, -5 } }, -- a label with a smile
		{ { 0.8, 0.16, 0.12 }, { 0, 1.45, -1 }, trim, PLAIN, rot = { 0, 0, -5 } },
		{ { 0.5, 0.5, 0.14 }, { 1.1, 2.65, -0.9 }, trim, PLAIN, rot = { 0, 0, 12 } }, -- a patch
	}
	both(out, { 0.2, 0.3, 0.12 }, { 0.3, 1.98, -1 }, trim, PLAIN)
	-- the torn, folded top: a zigzag of teeth front and back
	for i = 0, 4 do
		local x = -1.2 + 0.6 * i
		local tall = if i % 2 == 0 then 0.7 else 0.4
		table.insert(out, { { 0.56, tall, 0.2 }, { x, 3.28 + tall / 2, -0.78 }, shade(color, 1.1), PLAIN })
		table.insert(out, { { 0.56, 1.1 - tall, 0.2 }, { x, 3.28 + (1.1 - tall) / 2, 0.78 }, shade(color, 0.86), PLAIN })
	end
	loot(out, 3.45, { RED, CYAN, GOLD }, 2.3)
	return out
end

function BagModels.lunchbox(color, trim)
	local out: Specs = {
		{ { 4.2, 2.5, 1.7 }, { 0, 1.4, 0 }, color, PLAIN },
		{ { 3.8, 0.4, 1.5 }, { 0, 2.8, 0 }, shade(color, 0.86), PLAIN }, -- the lid
		{ { 4.34, 0.22, 1.84 }, { 0, 2.3, 0 }, trim, PLAIN }, -- where it opens
		{ { 4.34, 0.22, 1.84 }, { 0, 0.3, 0 }, trim, PLAIN },
		{ { 1.8, 0.26, 0.36 }, { 0, 3.76, 0 }, trim, PLAIN }, -- handle
		{ { 0.6, 0.62, 0.2 }, { 0, 2.32, -0.98 }, STEEL, PLAIN }, -- latch
		{ { 0.3, 0.2, 0.14 }, { 0, 2.2, -1.1 }, DARK, PLAIN },
		-- a pixel star on the front
		{ { 1.3, 0.42, 0.14 }, { 0, 1.22, -0.88 }, GOLD, PLAIN },
		{ { 0.42, 1.3, 0.18 }, { 0, 1.22, -0.88 }, GOLD, PLAIN },
		{ { 0.86, 0.86, 0.22 }, { 0, 1.22, -0.88 }, WHITE, PLAIN },
	}
	both(out, { 0.26, 0.7, 0.36 }, { 0.78, 3.3, 0 }, STEEL, PLAIN)
	both(out, { 0.5, 0.5, 0.16 }, { 1.6, 1.22, -0.86 }, trim, PLAIN, nil, { 0, 0, 45 })
	return out
end

function BagModels.schoolbag(color, trim)
	local out: Specs = {
		{ { 3, 3.3, 1.6 }, { 0, 1.75, 0 }, color, PLAIN },
		{ { 2.5, 0.5, 1.4 }, { 0, 3.6, 0 }, color, PLAIN },
		{ { 1.9, 0.4, 1.1 }, { 0, 4, 0 }, shade(color, 0.86), PLAIN },
		{ { 2.4, 1.5, 0.6 }, { 0, 1.1, -1.05 }, shade(color, 0.82), PLAIN }, -- front pocket
		{ { 2.2, 0.16, 0.12 }, { 0, 1.62, -1.38 }, trim, PLAIN }, -- its zip
		{ { 0.16, 0.44, 0.14 }, { 0.9, 1.4, -1.43 }, GOLD, PLAIN },
		{ { 2.7, 0.18, 0.14 }, { 0, 2.95, -0.84 }, trim, PLAIN }, -- the big zip
		{ { 0.9, 0.24, 0.24 }, { 0, 4.62, 0.1 }, trim, PLAIN },
		{ { 0.8, 0.8, 0.12 }, { -0.7, 2.35, -0.84 }, GREEN, PLAIN, rot = { 0, 0, 10 } }, -- a patch
		{ { 0.36, 0.36, 0.18 }, { -0.7, 2.35, -0.85 }, WHITE, PLAIN, rot = { 0, 0, 10 } },
		{ { 0.26, 1.5, 0.26 }, { 1.72, 2, -0.2 }, GOLD, PLAIN }, -- a pencil in the side pocket
		{ { 0.18, 0.3, 0.18 }, { 1.72, 2.88, -0.2 }, PINK, PLAIN },
	}
	both(out, { 0.24, 0.4, 0.24 }, { 0.38, 4.38, 0.1 }, trim, PLAIN)
	both(out, { 0.5, 1.2, 1.1 }, { 1.7, 0.9, -0.1 }, trim, PLAIN)
	straps(out, 1.95, 2.8, 0.8, trim)
	return out
end

function BagModels.magnet(color, trim)
	local out: Specs = {
		{ { 3.5, 2.3, 1.4 }, { 0, 1.35, 0 }, DARK, PLAIN }, -- the satchel
		{ { 3.64, 1.2, 1.56 }, { 0, 2.1, 0 }, color, PLAIN }, -- its flap
		{ { 3, 0.24, 0.24 }, { 0, 4.86, 0.3 }, INK, PLAIN }, -- the shoulder strap
		-- a horseshoe magnet on the front
		{ { 2, 0.6, 0.5 }, { 0, 2.2, -1.02 }, color, PLAIN },
		{ { 1.3, 0.34, 0.44 }, { 0, 2.62, -1.02 }, color, PLAIN },
	}
	both(out, { 0.24, 2.3, 0.24 }, { 1.5, 3.72, 0.3 }, INK, PLAIN)
	both(out, { 0.6, 0.9, 0.5 }, { 0.7, 1.5, -1.02 }, color, PLAIN)
	both(out, { 0.66, 0.44, 0.56 }, { 0.7, 0.86, -1.02 }, trim, PLAIN)
	both(out, { 0.4, 0.12, 0.4 }, { 0.7, 0.56, -1.02 }, CYAN, LIT)
	-- parts on their way in
	both(out, { 0.36, 0.36, 0.36 }, { 1.45, 0.3, -1.7 }, GOLD, PLAIN, nil, { 25, 30, 15 })
	table.insert(out, { { 0.42, 0.42, 0.42 }, { 0.1, 0.15, -1.85 }, CYAN, PLAIN, rot = { 40, 20, 30 } })
	both(out, { 0.5, 0.5, 0.3 }, { 1.5, 2.5, 0.72 }, trim, PLAIN)
	return out
end

function BagModels.toolbox(color, trim)
	local out: Specs = {
		{ { 4.3, 1.9, 2 }, { 0, 1.05, 0 }, color, PLAIN },
		{ { 4.44, 0.26, 2.14 }, { 0, 0.3, 0 }, trim, PLAIN },
		{ { 4.44, 0.3, 2.14 }, { 0, 1.95, 0 }, trim, PLAIN },
		{ { 3.5, 0.34, 0.34 }, { 0, 3.85, 0 }, trim, PLAIN }, -- the bar you carry it by
		{ { 1.4, 0.44, 0.44 }, { 0, 3.85, 0 }, RED, PLAIN },
		{ { 1.5, 0.8, 0.14 }, { 0, 1.15, -1.04 }, trim, PLAIN }, -- a drawer
		{ { 0.8, 0.18, 0.2 }, { 0, 1.15, -1.16 }, STEEL, PLAIN },
		-- a hammer, a wrench and a screwdriver standing in it
		{ { 0.24, 1.5, 0.24 }, { -1.1, 2.7, 0.35 }, { 180, 120, 70 }, PLAIN, rot = { 0, 0, 8 } },
		{ { 0.9, 0.42, 0.42 }, { -1.22, 3.42, 0.35 }, STEEL, PLAIN, rot = { 0, 0, 8 } },
		{ { 0.26, 1.2, 0.18 }, { 0.2, 2.6, 0.45 }, STEEL, PLAIN, rot = { 0, 0, -6 } },
		{ { 0.7, 0.36, 0.2 }, { 0.27, 3.25, 0.45 }, STEEL, PLAIN, rot = { 0, 0, -6 } },
		{ { 0.36, 0.8, 0.36 }, { 1.1, 2.6, -0.4 }, GREEN, PLAIN, rot = { 0, 0, -10 } },
	}
	both(out, { 0.3, 2, 0.6 }, { 1.85, 2.95, 0 }, shade(color, 0.84), PLAIN)
	both(out, { 0.5, 0.5, 0.14 }, { 1.55, 1.95, -1.1 }, STEEL, PLAIN)
	both(out, { 0.4, 0.4, 0.14 }, { 1.55, 0.95, -1.02 }, GOLD, PLAIN, nil, { 0, 0, 45 })
	return out
end

function BagModels.duffel(color, trim)
	local out: Specs = {
		{ { 4.8, 2.2, 2.2 }, { 0, 1.35, 0 }, color, PLAIN },
		{ { 4.5, 0.4, 1.7 }, { 0, 2.62, 0 }, color, PLAIN },
		{ { 4.5, 0.3, 1.7 }, { 0, 0.12, 0 }, shade(color, 0.8), PLAIN },
		{ { 3.9, 0.14, 0.24 }, { 0, 2.88, 0 }, GOLD, PLAIN }, -- the zip along the top
		{ { 0.5, 0.16, 0.16 }, { 1.7, 3, -0.14 }, STEEL, PLAIN, rot = { 0, 30, 0 } },
		{ { 1.7, 1.1, 0.24 }, { 0, 1.15, -1.18 }, trim, PLAIN }, -- a pocket
		{ { 1.4, 0.14, 0.12 }, { 0, 1.5, -1.34 }, GOLD, PLAIN },
		{ { 1.9, 0.26, 0.3 }, { 0, 3.86, 0 }, trim, PLAIN }, -- handles, held together
		{ { 0.7, 0.4, 0.42 }, { 0, 3.86, 0 }, WHITE, PLAIN },
	}
	both(out, { 0.24, 1.8, 1.8 }, { 2.5, 1.35, 0 }, trim, PLAIN) -- the round ends
	both(out, { 0.12, 0.9, 0.9 }, { 2.66, 1.35, 0 }, WHITE, PLAIN)
	both(out, { 0.44, 2.34, 2.34 }, { 1.2, 1.35, 0 }, trim, PLAIN) -- bands round it
	both(out, { 0.28, 1.05, 0.28 }, { 1.05, 3.36, 0 }, trim, PLAIN, nil, { 0, 0, 14 })
	return out
end

function BagModels.vacuum(color, trim)
	local out: Specs = {
		{ { 2.7, 3.3, 1.8 }, { 0, 2, 0 }, color, PLAIN },
		{ { 2.3, 0.44, 1.5 }, { 0, 3.86, 0 }, shade(color, 0.8), PLAIN },
		{ { 2.9, 0.4, 2 }, { 0, 0.3, 0 }, INK, PLAIN },
		{ { 1.6, 1.7, 0.3 }, { 0, 2.3, -0.98 }, INK, PLAIN }, -- a window with the parts whirling behind it
		{ { 1.3, 1.4, 0.16 }, { 0, 2.3, -1.12 }, trim, LIT },
		{ { 0.34, 0.34, 0.2 }, { -0.3, 2.6, -1.2 }, GOLD, PLAIN, rot = { 0, 0, 20 } },
		{ { 0.34, 0.34, 0.2 }, { 0.28, 2.25, -1.2 }, PINK, PLAIN, rot = { 0, 0, 50 } },
		{ { 0.3, 0.3, 0.2 }, { -0.16, 1.88, -1.2 }, WHITE, PLAIN, rot = { 0, 0, 10 } },
		{ { 1.6, 0.2, 0.14 }, { 0, 1.05, -0.95 }, trim, LIT },
		-- the hose: up over the shoulder, down the side, out to a wide mouth
		{ { 1.1, 0.5, 0.5 }, { 1.2, 4.1, 0.1 }, DARK, PLAIN },
		{ { 0.54, 2.5, 0.54 }, { 1.95, 2.95, 0.1 }, DARK, PLAIN },
		{ { 0.5, 0.5, 1.5 }, { 1.95, 1.5, -0.62 }, DARK, PLAIN },
		{ { 1.1, 1.1, 0.5 }, { 1.95, 1.4, -1.55 }, color, PLAIN },
		{ { 1.3, 1.3, 0.26 }, { 1.95, 1.4, -1.9 }, trim, PLAIN },
		{ { 0.9, 0.9, 0.12 }, { 1.95, 1.4, -2.03 }, INK, PLAIN },
	}
	for i = 0, 2 do -- rings on the hose
		table.insert(out, { { 0.66, 0.18, 0.66 }, { 1.95, 2.2 + 0.7 * i, 0.1 }, trim, PLAIN })
	end
	straps(out, 2.2, 2.6, 0.9, INK)
	return out
end

function BagModels.camper(color, trim)
	local out: Specs = {
		{ { 2.9, 3.6, 1.7 }, { 0, 2, 0 }, color, PLAIN },
		{ { 3.04, 0.7, 1.9 }, { 0, 3.9, -0.02 }, trim, PLAIN }, -- lid
		{ { 2.4, 1.3, 0.5 }, { 0, 1.1, -1.05 }, shade(color, 0.8), PLAIN },
		{ { 2.5, 0.36, 0.6 }, { 0, 1.8, -1.05 }, trim, PLAIN },
		-- a lantern on a hook, and a pan
		{ { 0.5, 0.7, 0.5 }, { -1.98, 1.7, -0.5 }, GOLD, LIT },
		{ { 0.62, 0.18, 0.62 }, { -1.98, 2.12, -0.5 }, INK, PLAIN },
		{ { 0.62, 0.18, 0.62 }, { -1.98, 1.28, -0.5 }, INK, PLAIN },
		{ { 0.7, 0.14, 0.14 }, { -1.72, 2.4, -0.5 }, INK, PLAIN },
		{ { 0.24, 1.2, 1.2 }, { 1.62, 1.5, -0.1 }, DARK, PLAIN },
		{ { 0.12, 0.86, 0.86 }, { 1.78, 1.5, -0.1 }, STEEL, PLAIN },
		{ { 0.2, 1, 0.24 }, { 1.62, 2.55, -0.1 }, DARK, PLAIN },
	}
	-- the sleeping mat across the top, with its bands
	table.insert(out, { { 3.9, 1.1, 1.1 }, { 0, 4.85, 0 }, ORANGE, PLAIN, "Cylinder" })
	both(out, { 0.12, 0.6, 0.6 }, { 1.98, 4.85, 0 }, WHITE, PLAIN, "Cylinder")
	both(out, { 0.3, 1.24, 1.24 }, { 1.1, 4.85, 0 }, INK, PLAIN)
	both(out, { 0.3, 1.5, 0.16 }, { 0.8, 3.2, -0.95 }, INK, PLAIN)
	both(out, { 0.44, 0.34, 0.22 }, { 0.8, 2.75, -1 }, GOLD, PLAIN)
	straps(out, 2.1, 2.9, 0.85, INK)
	return out
end

function BagModels.chest(color, trim)
	local dark = shade(color, 0.72)
	local out: Specs = {
		{ { 4.2, 1.9, 2.4 }, { 0, 1.05, 0 }, color, PLAIN },
		-- the lid is open a little and leans back
		{ { 4.2, 0.6, 2.4 }, { 0, 3.12, 0.5 }, color, PLAIN, rot = { 24, 0, 0 } },
		{ { 4, 0.44, 1.7 }, { 0, 3.58, 0.72 }, dark, PLAIN, rot = { 24, 0, 0 } },
		{ { 3.8, 0.4, 2 }, { 0, 2, 0 }, GOLD, LIT }, -- the shine inside
		{ { 4.34, 0.26, 2.54 }, { 0, 0.26, 0 }, trim, PLAIN },
		{ { 4.34, 0.24, 2.54 }, { 0, 1.82, 0 }, trim, PLAIN },
		{ { 0.8, 0.8, 0.24 }, { 0, 1.5, -1.32 }, trim, PLAIN }, -- lock
		{ { 0.22, 0.36, 0.14 }, { 0, 1.46, -1.46 }, INK, PLAIN },
		{ { 3.9, 0.12, 0.1 }, { 0, 1.05, -1.22 }, dark, PLAIN }, -- a gap between planks
		{ { 0.62, 0.62, 0.62 }, { -0.2, 2.45, -0.45 }, CYAN, LIT, rot = { 35, 45, 0 } },
		{ { 0.5, 0.5, 0.5 }, { 0.75, 2.4, -0.4 }, RED, PLAIN, rot = { 20, 30, 45 } },
	}
	both(out, { 0.4, 1.98, 2.5 }, { 1.5, 1.05, 0 }, trim, PLAIN)
	both(out, { 0.4, 0.7, 2.5 }, { 1.5, 3.12, 0.5 }, trim, PLAIN, nil, { 24, 0, 0 })
	for i, x in { -1.15, 1.35, -0.75, 0.3 } do -- coins
		table.insert(out, { { 0.2, 0.8, 0.8 }, { x, 2.36 + 0.05 * i, -0.6 + 0.3 * (i % 2) }, GOLD, PLAIN, "Cylinder", rot = { 20 * i, 10, 70 + 12 * i } })
	end
	both(out, { 0.3, 0.7, 0.9 }, { 2.3, 1.15, 0 }, STEEL, PLAIN)
	return out
end

function BagModels.jetpack(color, trim)
	local out: Specs = {
		{ { 1.9, 3, 1.5 }, { 0, 2.6, 0 }, color, PLAIN }, -- the pack between two rockets
		{ { 1.5, 0.4, 1.2 }, { 0, 4.26, 0 }, trim, PLAIN },
		{ { 1.2, 1.2, 0.24 }, { 0, 3, -0.82 }, INK, PLAIN }, -- a dial
		{ { 0.8, 0.8, 0.16 }, { 0, 3, -0.94 }, CYAN, LIT },
		{ { 0.14, 0.44, 0.12 }, { 0.08, 3.08, -1.04 }, RED, PLAIN, rot = { 0, 0, -30 } },
		{ { 1.4, 0.22, 0.14 }, { 0, 1.9, -0.8 }, trim, PLAIN },
		{ { 1.4, 0.22, 0.14 }, { 0, 1.5, -0.8 }, GOLD, PLAIN },
	}
	both(out, { 2.9, 1.3, 1.3 }, { 1.65, 2.6, 0 }, color, PLAIN, "Cylinder", { 0, 0, 90 })
	both(out, { 0.3, 1.42, 1.42 }, { 1.65, 3.3, 0 }, trim, PLAIN, "Cylinder", { 0, 0, 90 })
	both(out, { 0.3, 1.42, 1.42 }, { 1.65, 1.9, 0 }, trim, PLAIN, "Cylinder", { 0, 0, 90 })
	-- noses in three steps
	both(out, { 0.36, 1.06, 1.06 }, { 1.65, 4.23, 0 }, trim, PLAIN, "Cylinder", { 0, 0, 90 })
	both(out, { 0.34, 0.74, 0.74 }, { 1.65, 4.57, 0 }, trim, PLAIN, "Cylinder", { 0, 0, 90 })
	both(out, { 0.32, 0.4, 0.4 }, { 1.65, 4.88, 0 }, GOLD, PLAIN, "Cylinder", { 0, 0, 90 })
	-- nozzles and flames
	both(out, { 0.5, 1.06, 1.06 }, { 1.65, 0.92, 0 }, DARK, PLAIN, "Cylinder", { 0, 0, 90 })
	both(out, { 0.7, 0.8, 0.8 }, { 1.65, 0.34, 0 }, ORANGE, LIT, "Cylinder", { 0, 0, 90 })
	both(out, { 0.6, 0.44, 0.44 }, { 1.65, -0.28, 0 }, GOLD, LIT, "Cylinder", { 0, 0, 90 })
	both(out, { 0.9, 1.2, 0.2 }, { 2.55, 1.6, 0 }, trim, PLAIN, nil, { 0, 0, 18 }) -- fins
	straps(out, 2.7, 2.4, 0.75, INK)
	return out
end

function BagModels.galaxy(color, trim)
	local out: Specs = {
		{ { 3.1, 3.4, 1.7 }, { 0, 2, 0 }, color, PLAIN },
		{ { 2.6, 0.5, 1.5 }, { 0, 3.92, 0 }, shade(color, 1.5), PLAIN },
		-- the open zip, and the universe behind it
		{ { 1.9, 2.3, 0.2 }, { 0, 2.1, -0.9 }, INK, PLAIN },
		{ { 1.5, 1.9, 0.14 }, { 0, 2.1, -0.98 }, { 96, 48, 196 }, LIT },
		{ { 0.76, 0.76, 0.3 }, { 0.1, 2.15, -1.08 }, ORANGE, PLAIN, rot = { 0, 0, 20 } }, -- a planet and its ring
		{ { 1.5, 0.16, 0.44 }, { 0.1, 2.15, -1.1 }, CYAN, LIT, rot = { 0, 0, 20 } },
		{ { 0.18, 0.18, 0.12 }, { -0.5, 2.8, -1.06 }, WHITE, LIT },
		{ { 0.14, 0.14, 0.12 }, { 0.52, 1.4, -1.06 }, WHITE, LIT },
		{ { 0.14, 0.14, 0.12 }, { -0.42, 1.45, -1.06 }, trim, LIT },
		{ { 0.4, 0.4, 0.24 }, { 0, 0.82, -0.98 }, GOLD, PLAIN }, -- the zip's pull
		{ { 0.9, 0.24, 0.24 }, { 0, 4.72, 0 }, trim, PLAIN },
		{ { 3.24, 0.2, 1.84 }, { 0, 0.55, 0 }, trim, LIT },
		-- moons that go along with it
		{ { 0.7, 0.7, 0.7 }, { -2.35, 3.7, -0.3 }, BLUE, PLAIN, rot = { 30, 45, 0 } },
		{ { 0.5, 0.5, 0.5 }, { 2.4, 1.2, -0.6 }, PINK, PLAIN, rot = { 20, 30, 40 } },
		{ { 0.3, 0.3, 0.3 }, { 2.2, 4.1, 0.2 }, WHITE, LIT, rot = { 45, 45, 0 } },
		{ { 0.3, 0.3, 0.3 }, { -2.2, 1.1, 0.2 }, trim, LIT, rot = { 45, 45, 0 } },
	}
	both(out, { 0.16, 2.3, 0.18 }, { 0.98, 2.1, -0.98 }, trim, LIT)
	both(out, { 0.24, 0.5, 0.24 }, { 0.38, 4.4, 0 }, trim, PLAIN)
	both(out, { 0.5, 1.5, 1.2 }, { 1.72, 1.5, 0 }, shade(color, 1.5), PLAIN)
	straps(out, 2.1, 2.7, 0.85, trim)
	return out
end

return BagModels
