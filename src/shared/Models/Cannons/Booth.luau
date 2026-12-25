-- What every Toy Cannon shares: a shooting booth with the gun at the front, five shelves climbing to the
-- back wall, and a shaft under a trapdoor between them, exactly where Config.Cannon says. Rarity looks
-- are drawn around it (Looks). It has no roof, so the camera looks in from above the gun.
--
-- Parts the client moves are in groups: "Barrel" (turns with the aim), "Ring", "Bumper" and "Doors".
-- "Front" is hidden while playing.
local Config = require(script.Parent.Parent.Parent.Config)
local Economy = require(script.Parent.Parent.Parent.Economy)
local Intake = require(script.Parent.Parent.Intake)
local Kit = require(script.Parent.Parent.Claws.Kit)

local K = Config.Cannon
local D = K.Deck
local SX, SY, SZ = K.Scale[1], K.Scale[2], K.Scale[3]
local INNER, OUTER = 6.2, 6.8 -- the side walls
local BACK, FRONT = -7, 7
local TOP = 14.2 -- of the back wall
local HATCH = K.Hatch
local RISE = 37 -- how steep the barrel looks

local Booth = {}

Booth.Top, Booth.Back, Booth.Rise = TOP, BACK, RISE
-- where the barrel turns, and how far the muzzle is from there
Booth.Pivot, Booth.Reach = Vector3.new(0, D + 0.42, K.Mouth + 1.5), 1.75

local NEON, METAL = { material = "Neon" }, { material = "Metal" }

local function rowZ(z: number): number
	return K.Mouth - z * SZ
end

-- the top of a row's shelf, under its toys
function Booth.shelf(row: any): number
	return D + row.y * SY - K.ToySize / 2
end

local function barrel(k: any, look: any)
	local t, s = k.theme, k.stage
	local pivot, turn = Booth.Pivot, { RISE, 90, 0 }
	local up, out = math.sin(math.rad(RISE)), math.cos(math.rad(RISE))
	local function tube(name: string, from: number, to: number, wide: number, color: any, extra: any?)
		local mid = (from + to) / 2
		k.cyl(name, "z", pivot.X, pivot.Y + mid * up, pivot.Z - mid * out, to - from, wide, color, Kit.with({ group = "Barrel", collide = false }, extra))
		k.parts[#k.parts].rot = turn
	end
	tube("Barrel", -0.5, 1.6, 1.12, t.trim)
	tube("BarrelMouth", 1.5, Booth.Reach, 1.36, look.frame, if look.metal then METAL else nil)
	tube("BarrelBore", Booth.Reach - 0.02, Booth.Reach + 0.02, 0.86, Kit.Pit)
	tube("BarrelBand", 0.1, 0.3, 1.24, t.glow, NEON)
	tube("BarrelBand", 0.95, 1.1, 1.22, t.glow, NEON)
	if s >= 2 then
		tube("BarrelBand", 0.5, 0.72, 1.28, Kit.Gold, METAL)
	end
	-- a bead on the muzzle to aim over
	k.ball("BarrelSight", pivot.X, pivot.Y + 1.62 * up + 0.7 * out, pivot.Z - 1.62 * out + 0.7 * up, 0.24, Kit.Gold, { group = "Barrel", collide = false, material = "Neon" })
	k.ball("Breech", pivot.X, pivot.Y - 0.34 * up, pivot.Z + 0.5 * out, 1.14, t.body, { group = "Barrel", collide = false })
	-- the socket in the breech that the fuse goes into (Intake)
	local hole = Intake.Breech
	k.cyl("FuseSocket", "y", hole.X, hole.Y - 0.2, hole.Z, 0.44, 0.76, Kit.Gold, { group = "Barrel", collide = false, material = "Metal" })
	k.cyl("FuseGlow", "y", hole.X, hole.Y + 0.02, hole.Z, 0.06, 0.66, t.glow, { group = "Barrel", collide = false, material = "Neon", anim = Kit.blink(0, 1) })
	k.cyl("FuseHole", "y", hole.X, hole.Y + 0.05, hole.Z, 0.06, 0.52, Kit.Pit, { group = "Barrel", collide = false })
	-- the carriage: cheeks and wheels
	k.sides(function(side)
		k.box("Cheek", side * 0.74, D + 0.36, pivot.Z + 0.05, 0.22, 0.9, 1.5, t.body, { group = "Barrel", collide = false })
		k.cyl("Wheel", "x", side * 1.02, D + 0.42, pivot.Z + 0.1, 0.24, 1.14, Kit.Dark, { group = "Barrel", collide = false })
		k.cyl("WheelRim", "x", side * 1.1, D + 0.42, pivot.Z + 0.1, 0.16, 0.86, look.frame, Kit.with(if look.metal then METAL else nil, { group = "Barrel", collide = false }))
		for _, tilt in { 0, 90 } do
			k.box("WheelSpoke", side * 1.19, D + 0.42, pivot.Z + 0.1, 0.06, 0.84, 0.14, Kit.Dark, { group = "Barrel", collide = false, rot = { tilt, 0, 0 } })
		end
		k.cyl("WheelHub", "x", side * 1.17, D + 0.42, pivot.Z + 0.1, 0.14, 0.34, t.glow, { group = "Barrel", collide = false, material = "Neon" })
	end)
end

-- `look`: name (on the marquee), ink, plate and frame colors for it, art (nine rows of nine), wall (a material),
-- extra (draws what only this rarity has)
function Booth.draw(k: any, look: any)
	local t, s = k.theme, k.stage
	local box, span, cyl, neon = k.box, k.span, k.cyl, k.neon
	local wall = { material = look.wall }
	local deep = Kit.mix(t.body, Kit.Pit, 0.45)

	-- plinth: low enough to walk onto, wider at every stage
	local w = 13.6 + s * 0.3
	box("Plinth", 0, 0.14, 0.25, w, 0.28, 14.3, Kit.Dark)
	neon("PlinthGlow", 0, 0.2, 7.43, w - 0.4, 0.12, 0.1, t.glow)
	if s >= 2 then
		box("Plinth", 0, 0.4, 0.1, w - 0.5, 0.24, 14.1, t.trim)
	else
		box("Under", 0, 0.38, 0, 13, 0.24, 13.6, Kit.Dark)
	end

	-- the base, hollow where the toy goes down
	local hx, z0, z1 = HATCH.w / 2, HATCH.z - HATCH.d / 2, HATCH.z + HATCH.d / 2
	span("Base", -OUTER, OUTER, 0.5, D - 0.3, BACK, z0, t.body, wall)
	span("Base", -OUTER, OUTER, 0.5, D - 0.3, z1, FRONT, t.body, wall)
	k.sides(function(side)
		span("Base", math.min(side * hx, side * OUTER), math.max(side * hx, side * OUTER), 0.5, D - 0.3, z0, z1, t.body, wall)
		span("Deck", math.min(side * hx, side * OUTER), math.max(side * hx, side * OUTER), D - 0.3, D, z0, z1, t.floor)
	end)
	span("Deck", -OUTER, OUTER, D - 0.3, D, BACK, z0, t.floor)
	span("Deck", -OUTER, OUTER, D - 0.3, D, z1, FRONT, t.floor)
	neon("DeckGlow", 0, D - 0.15, FRONT + 0.04, 13.4, 0.16, 0.08, t.glow)
	span("ShaftBottom", -hx, hx, 0.52, 0.6, z0, z1, Kit.Pit)
	for i, y in { 2.5, 1.8, 1.1 } do
		neon("ShaftRung", 0, y, z0 + 0.05, HATCH.w, 0.1, 0.08, t.glow, { transparency = i * 0.2 - 0.1 })
		neon("ShaftRung", 0, y, z1 - 0.05, HATCH.w, 0.1, 0.08, t.glow, { transparency = i * 0.2 - 0.1 })
	end
	for _, side in { -1, 1 } do
		box(if side < 0 then "DoorL" else "DoorR", side * hx / 2, D - 0.1, HATCH.z, hx - 0.05, 0.18, HATCH.d - 0.06, t.trim, { group = "Doors", collide = false })
		neon("HatchEdge", side * (hx + 0.08), D + 0.03, HATCH.z, 0.12, 0.08, HATCH.d + 0.28, t.glow)
		neon("HatchEdge", 0, D + 0.03, HATCH.z + side * (HATCH.d / 2 + 0.08), HATCH.w + 0.04, 0.08, 0.12, t.glow)
	end

	-- five shelves; the toys come in and out through a tunnel at each end
	for i, row in Economy.Cannon.rows do
		local y, z = Booth.shelf(row), rowZ(row.z)
		local hue = if row.traits then Kit.mix(t.trim, t.floor, (5 - i) * 0.14) else Kit.Gold
		box("Shelf", 0, y - 0.11, z, INNER * 2, 0.22, 1.1, hue)
		neon("ShelfGlow", 0, y - 0.11, z + 0.58, INNER * 2 - 0.1, 0.1, 0.08, if row.traits then t.glow else { 255, 224, 90 }, { anim = if s >= 2 then Kit.blink(i / 5, 0.5) else nil })
		k.sides(function(side)
			box("Tunnel", side * 5.7, y + 0.8, z, 1, 1.6, 1.02, deep, wall)
			neon("TunnelEdge", side * 5.17, y + 0.8, z + 0.53, 0.1, 1.6, 0.08, t.glow)
			-- the row's number, the same as on the power bar
			box("RowPlate", side * 5.74, y + 0.8, z + 0.54, 0.74, 0.74, 0.1, Kit.Dark,
				{ text = tostring(i), textColor = if row.traits then t.glow else Kit.Gold, font = "heading", collide = false })
			if y - 0.22 > D then
				box("ShelfLeg", side * 5.9, (D + y - 0.22) / 2, z, 0.3, y - 0.22 - D, 0.3, Kit.Steel, METAL)
			end
		end)
		if not row.traits then
			for j = -4, 4 do
				neon("GoldLamp", j * 1.1, y - 0.11, z + 0.62, 0.22, 0.16, 0.1, { 255, 246, 190 }, { anim = Kit.blink((j + 4) / 9, 1) })
			end
		end
	end

	-- the walls, lower toward the player so everything can be seen from the front corners
	k.sides(function(side)
		local low, high = math.min(side * INNER, side * OUTER), math.max(side * INNER, side * OUTER)
		for i, part in { { BACK, -2.8, 11.2 }, { -2.8, 1.4, 8.6 }, { 1.4, FRONT, 5.6 } } do
			span("SideWall", low, high, D, part[3], part[1], part[2], if i % 2 == 0 then t.trim else t.body, wall)
			neon("WallGlow", side * (INNER + OUTER) / 2, part[3] + 0.06, (part[1] + part[2]) / 2, 0.4, 0.12, part[2] - part[1] - 0.1, t.glow)
		end
		for i = 0, 2 do
			box("SideStripe", side * (OUTER + 0.04), 1.85, -4.6 + i * 4.6, 0.1, 1.9, 2.6, if i % 2 == 0 then t.trim else deep)
		end
		box("Post", side * 6.5, 4.1, FRONT - 0.3, 0.9, D - 0.6 + 0.5, 0.9, t.trim)
		k.ball("PostLamp", side * 6.5, 6.05, FRONT - 0.3, 0.8, t.glow, { material = "Neon", anim = Kit.blink(if side < 0 then 0 else 0.5, 1) })
	end)

	-- the back wall and its big dim picture
	span("Back", -OUTER, OUTER, D, TOP, BACK, BACK + 0.4, t.floor)
	k.pixels("BackArt", 0, 6.9, BACK + 0.42, 0.72, 0.1, look.art, { ["#"] = Kit.mix(t.floor, t.trim, 0.28) })
	for i = 0, 11 do
		neon("BackStar", ((i * 37) % 23) / 2 - 5.5, 7.3 + ((i * 53) % 13) / 2, BACK + 0.44, 0.16, 0.16, 0.08, t.glow, { transparency = 0.4, anim = Kit.blink(i / 7, 0.4) })
	end

	-- targets either side of the picture, and an awning under the marquee
	k.sides(function(side)
		for i, wide in { 1.9, 1.3, 0.66 } do
			cyl("Target", "z", side * 4.7, 12.3, BACK + 0.42 + i * 0.05, 0.1, wide, if i % 2 == 0 then Kit.White else Kit.Red, { collide = false })
		end
	end)
	for i = 0, 10 do
		local x = (i - 5) * 1.16
		box("Awning", x, TOP - 0.24, BACK + 1.5, 1.16, 0.12, 1.6, if i % 2 == 0 then look.frame else Kit.White, { rot = { 24, 0, 0 }, collide = false })
	end

	-- lines across the floor beside the trapdoor
	k.sides(function(side)
		for i = 0, 2 do
			box("FloorStripe", side * (2.3 + i * 1.3), D + 0.02, HATCH.z, 0.55, 0.05, 1.5, Kit.mix(t.floor, t.trim, 0.45), { rot = { 0, side * 24, 0 }, collide = false })
		end
	end)

	-- the bumper and the gold ring, on a rail each
	for _, rail in { { "BumperRail", 3.9, 8.8 }, { "RingRail", 4, 5 } } do
		cyl(rail[1], "x", 0, D + rail[2] * SY, rowZ(rail[3]) - 0.02, INNER * 2, 0.09, Kit.Steel, { material = "Metal", collide = false })
	end
	for i = 0, 5 do
		box("Bumper", (i - 2.5) * 0.25, D + 3.9 * SY, rowZ(8.8), 0.25, 0.86, 0.46, if i % 2 == 0 then Kit.Red else Kit.White, { group = "Bumper", collide = false })
	end
	k.sides(function(side)
		cyl("BumperEnd", "x", side * 0.82, D + 3.9 * SY, rowZ(8.8), 0.14, 0.98, Kit.Gold, { group = "Bumper", collide = false, material = "Metal" })
	end)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		neon("Ring", math.cos(a) * 0.62, D + 4 * SY + math.sin(a) * 0.62, rowZ(5), 0.36, 0.17, 0.2, Kit.Gold, { group = "Ring", collide = false, rot = { 0, 0, math.deg(a) + 90 } })
	end

	barrel(k, look)
	-- a pile of cannonballs on each side of the gun
	k.sides(function(side)
		box("Crate", side * 3.6, D + 0.22, 5.8, 2, 0.44, 1.5, t.body, wall)
		for i = 0, 2 do
			k.ball("Shot", side * 3.6 + (i - 1) * 0.6, D + 0.66, 5.75, 0.58, if i % 2 == 0 then t.glow else t.trim)
		end
		if s >= 2 then
			for i = 0, 1 do
				k.ball("Shot", side * 3.6 + (i - 0.5) * 0.6, D + 1.14, 5.75, 0.58, Kit.Gold)
			end
		end
		if s >= 3 then
			k.ball("Shot", side * 3.6, D + 1.6, 5.75, 0.58, t.glow, NEON)
		end
	end)

	-- the front of the base: the picture, the price of a round, the machine's stage, and running lights
	box("Emblem", 0, 1.75, FRONT + 0.05, 2.4, 2.1, 0.16, t.trim)
	box("Emblem", 0, 1.75, FRONT + 0.11, 2.1, 1.85, 0.16, Kit.Dark)
	k.pixels("EmblemPicture", 0, 0.98, FRONT + 0.23, 0.17, 0.12, look.art, { ["#"] = { t.glow, NEON } })
	box("PlayPlate", -3.4, 1.8, FRONT + 0.05, 2.4, 0.9, 0.14, Kit.Dark, { text = "1 FUSE", textColor = t.glow, font = "heading" })
	for i = 1, Kit.MaxStage do
		local lit = i <= s
		box("StagePip", 2.6 + (i - 1) * 0.9, 1.8, FRONT + 0.05, 0.52, 0.52, 0.2, if lit then t.glow else Kit.Dark,
			{ rot = { 0, 0, 45 }, material = if lit then "Neon" else nil, anim = if lit then Kit.blink(i / 3, 0.7) else nil })
	end
	k.sides(function(side)
		neon("FrontStripe", side * 3.9, 0.85, FRONT + 0.04, 4, 0.12, 0.1, t.glow)
		box("Vent", side * 5.95, 1.8, FRONT + 0.03, 1, 1.5, 0.14, Kit.Dark)
	end)

	-- the marquee over the back wall, ringed in bulbs that run round it
	span("MarqueeBox", -6.4, 6.4, TOP, TOP + 2.9, BACK, BACK + 1.9, deep)
	span("MarqueeCap", -6.8, 6.8, TOP + 2.9, TOP + 3.2, BACK, BACK + 2.2, t.trim)
	local middle, face = TOP + 1.45, BACK + 2
	box("MarqueeFrame", 0, middle, face, 12.2, 2.5, 0.24, look.frame, if look.metal then METAL else nil)
	box("Marquee", 0, middle, face + 0.14, 11, 1.7, 0.2, look.plate, { text = look.name, textColor = look.ink, font = "heading" })
	local lamps = 0
	local function bulb(x: number, y: number)
		lamps += 1
		k.ball("Bulb", x, y, face + 0.16, 0.28, if lamps % 2 == 0 then t.glow else { 255, 236, 150 }, { material = "Neon", collide = false, anim = Kit.blink(lamps % 3 / 3, 1.4) })
	end
	for i = 0, 10 do
		bulb(-5.6 + i * 1.12, middle + 1.05)
		bulb(-5.6 + i * 1.12, middle - 1.05)
	end
	for _, side in { -1, 1 } do
		bulb(side * 5.8, middle + 0.4)
		bulb(side * 5.8, middle - 0.4)
	end

	-- the crown: the picture again, bigger at each stage and turning from stage 2
	local cell = ({ 0.26, 0.3, 0.34 })[s]
	k.pixels("Topper", 0, TOP + 3.2, BACK + 1, cell, cell * 2, look.art, { ["#"] = { t.glow, NEON } }, { anim = if s >= 2 then Kit.spin(0, BACK + 1, 32) else nil })

	look.extra(k, s, Booth)
	box("PromptPoint", 0, 3, 8.4, 1, 1, 1, Kit.Dark, { transparency = 1, collide = false })
end

return Booth
