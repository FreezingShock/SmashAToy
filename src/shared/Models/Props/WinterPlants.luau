-- The winter greens: pines in planters, frosted ferns, holly with red berries, and the big lit pines
-- by the doors of the hall. Recipes come from Frost, plain for the game and `fine` for the meshes.
local Frost = require(script.Parent.Frost)
local Kit = require(script.Parent.Kit)
local Winter = require(script.Parent.Parent.Parent.Winter)

local WinterPlants = {}

local FERN = { { 74, 150, 138 }, { 104, 176, 164 }, { 148, 206, 200 } } -- from the heart of a frond to its frosted tip
local HOLLY = { { 24, 92, 62 }, { 34, 116, 76 }, { 54, 140, 92 } }
local BERRY = { 232, 34, 48 }
local TERRACOTTA = { 168, 84, 62 }

-- a wooden planter with a snowed-over top and a line of neon; returns the height of the snow
local function planter(s: any, w: number, d: number, h: number, band: { number }, seed: number): number
	s.box("Planter", 0, h / 2, 0, w, h, d, Kit.WOOD_DARK, Kit.WOODEN)
	s.box("PlanterFoot", 0, 0.14, 0, w + 0.2, 0.28, d + 0.2, Frost.NIGHT)
	s.box("PlanterGlow", 0, 0.36, 0, w + 0.14, 0.13, d + 0.14, band, Kit.NEON)
	s.box("PlanterRim", 0, h - 0.06, 0, w + 0.36, 0.3, d + 0.36, Kit.WOOD, Kit.WOODEN)
	Frost.cap(s, 0, h + 0.09, 0, w - 0.1, d - 0.1, seed, 3, 0.26)
	return h + 0.3
end

-- a tree of `tiers` rings of boughs standing at height y
local function pine(s: any, y: number, tall: number, wide: number, tiers: number, seed: number, fine: boolean)
	local roll = Frost.dice(seed)
	s.box("Trunk", 0, y + tall * 0.2, 0, wide * 0.18, tall * 0.4, wide * 0.18, Frost.BARK)
	for tier = 1, tiers do
		local a = (tier - 1) / tiers
		local at = y + tall * (0.2 + 0.72 * a)
		local far = wide * (1 - a) ^ 0.85
		local step = tall * 0.72 / tiers
		s.box("Heart", 0, at + step * 0.35, 0, far * 0.95, step * 0.95, far * 0.95, Winter.PINE[1], { collide = false, rot = { 0, tier * 31 % 90, 0 } })
		local count = if fine then math.floor(9 - a * 4) else math.floor(6 - a * 2.5)
		for i = 1, count do
			Frost.bough(s, 0, 0, (i + tier * 0.5) * 360 / count + roll(-7, 7), at + step * 0.7, far * 0.25, far * roll(0.9, 1.08), step * (0.95 - a * 0.3),
				math.max(0.5, far * 0.62), Winter.PINE[(i + tier) % 3 + 1], if fine or (i + tier) % 3 ~= 0 then Winter.SNOW[i % 2 + 1] else nil, fine, roll)
		end
	end
	s.box("Tip", 0, y + tall * 0.95, 0, wide * 0.2, tall * 0.14, wide * 0.2, Winter.PINE[2], { collide = false, rot = { 0, 45, 0 } })
	s.box("TipSnow", 0, y + tall, 0, wide * 0.26, tall * 0.045, wide * 0.26, Winter.SNOW[1], Frost.SNOWY)
end

-- fairy lights wound round such a tree
local function string_(s: any, y: number, tall: number, wide: number, count: number, turns: number, size: number)
	for i = 0, count - 1 do
		local a = i / count
		local t = a * turns * math.pi * 2
		local r = wide * (1 - a) ^ 0.85 * 0.98 + 0.08
		Frost.bulb(s, math.cos(t) * r, y + tall * (0.2 + 0.7 * a), math.sin(t) * r, size, i)
	end
end

-- An arching frond: it climbs, bends over and frosts toward its tip.
local function frond(s: any, x: number, y: number, z: number, turn: number, long: number, rise: number, fine: boolean, roll: (number?, number?) -> number)
	local cuts = if fine then 7 else 2
	local function at(a: number): (number, number)
		return long * a, y + rise * math.sin(a * math.pi * 0.72) - rise * 0.18 * a
	end
	local t = math.rad(turn)
	for i = 1, cuts do
		local r0, y0 = at((i - 1) / cuts)
		local r1, y1 = at(i / cuts)
		local color = FERN[math.min(3, math.ceil(i / cuts * 3))]
		local wide = if fine then 0.16 else long * (0.36 - 0.24 * (i - 1) / cuts)
		Frost.ray(s, "Frond", x, z, turn, r0, y0, r1 + 0.03, y1, wide, 0.14, color)
		if fine and i > 1 then
			for half = 0, 1 do
				local a = (i - 0.75 + half * 0.5) / cuts
				local r, yy = at(a)
				local leaf = long * 0.34 * math.sin(math.min(1, a * 1.25) * math.pi * 0.86) * roll(0.85, 1.1) + 0.08
				for _, side in { -1, 1 } do
					s.box("Leaflet", x + r * math.cos(t) + side * leaf * 0.48 * math.sin(t), yy + 0.02, z - r * math.sin(t) + side * leaf * 0.48 * math.cos(t),
						long * 0.07, 0.1, leaf, FERN[math.min(3, math.ceil(a * 3.3))], { collide = false, rot = { side * 14, turn + side * 30, 0 } })
				end
			end
		end
	end
	if rise > long and not fine then
		return
	end
	-- snow caught where it bends
	local r0, y0 = at(0.42)
	local r1, y1 = at(0.74)
	Frost.ray(s, "FrondSnow", x, z, turn, r0, y0, r1, y1, long * 0.13, 0.13, Winter.SNOW[1], Frost.SNOWY, 0.13)
end

local function fern(s: any, y: number, size: number, count: number, seed: number, fine: boolean)
	local roll = Frost.dice(seed)
	for i = 1, count do
		local upright = i % 2 == 0
		frond(s, 0, y, 0, i * 360 / count + roll(-9, 9), size * (if upright then roll(0.68, 0.82) else roll(0.95, 1.12)), size * (if upright then 0.95 else 0.55), fine, roll)
	end
end

-- A holly bush filling w by d from height y: rosettes of stiff leaves on a dark heart, red berries where
-- the leaves meet and snow caught on top.
local function holly(s: any, y: number, w: number, d: number, clumps: number, seed: number, fine: boolean)
	local roll = Frost.dice(seed)
	for i = 1, clumps do
		local a = (i - 0.5) / clumps * 2 - 1
		local x, z = a * w * 0.4, (i % 2 - 0.5) * d * 0.16
		local size = math.min(w, d) * roll(0.86, 1.04)
		local mid = y + size * 0.3
		s.box("Bush", x, mid, z, size * 0.5, size * 0.6, size * 0.5, HOLLY[1], { collide = false, rot = { 0, i * 37 % 90, 0 } })
		for ring, r in { { if fine then 9 else 4, 8, 0.82 }, { if fine then 9 else 3, 42, 0.76 }, { if fine then 7 else 0, 62, 0.62 } } do
			local count = r[1]
			for k = 1, count do
				local turn = (k + ring * 0.5) * 360 / count + i * 23 + roll(-8, 8)
				local lift, long = r[2] + roll(-8, 8), size * r[3] * roll(0.88, 1.1)
				local color = HOLLY[(k + ring) % 3 + 1]
				local wide = size * (if fine then 0.22 else 0.48)
				Kit.leaf(s, x, mid, z, turn, lift, long, wide, color, 0.1)
				if fine then
					-- spines: three short bars across the leaf, and a pale vein down it
					local t, l = math.rad(turn), math.rad(lift)
					for n, along in { 0.5, 0.72, 0.9 } do
						local out = long * along * math.cos(l)
						s.box("HollySpine", x + out * math.cos(t), mid + long * along * math.sin(l) - 0.01 * n, z - out * math.sin(t), long * 0.09, 0.08,
							wide * ({ 1.75, 1.6, 1.15 })[n], color, { collide = false, rot = { 0, turn, lift } })
					end
					local out = long * 0.56 * math.cos(l)
					s.box("HollyVein", x + out * math.cos(t) - 0.05 * math.sin(l) * math.cos(t), mid + long * 0.56 * math.sin(l) + 0.05 * math.cos(l), z - out * math.sin(t) + 0.05 * math.sin(l) * math.sin(t),
						long * 0.8, 0.05, wide * 0.16, { 120, 184, 130 }, { collide = false, rot = { 0, turn, lift } })
				end
			end
		end
		for b = 1, if fine then 5 else 3 do
			local t, lift = math.rad(b * 137 + i * 60), math.rad(38 + b * 7)
			local r = size * 0.52
			local berry = if fine then 0.25 else 0.34
			local bx, by, bz = x + r * math.cos(lift) * math.cos(t), mid + r * math.sin(lift) + 0.08, z + r * math.cos(lift) * math.sin(t)
			for n = 0, if fine then 2 else 0 do
				s.box("Berry", bx + math.cos(n * 2.1 + b) * 0.16, by + n * 0.08, bz + math.sin(n * 2.1 + b) * 0.16, berry, berry, berry, BERRY, { collide = false, rot = { 20, n * 40 + b * 9, 10 } })
			end
		end
		s.box("BushSnow", x, mid + size * 0.5, z, size * 0.4, 0.2, size * 0.34, Winter.SNOW[1], { material = "Snow", collide = false, rot = { 0, i * 50, 0 } })
		for _ = 1, if fine then 7 else 0 do
			local t = roll(0, math.pi * 2)
			s.box("SnowCrumb", x + math.cos(t) * size * 0.4, mid + size * roll(0.26, 0.4), z + math.sin(t) * size * 0.4, roll(0.25, 0.5), 0.16, roll(0.22, 0.4), Winter.SNOW[2],
				{ material = "Snow", collide = false, rot = { 0, math.deg(t), 0 } })
		end
	end
end

local function clayPot(s: any, w: number, h: number, color: { number }, band: { number }, seed: number): number
	s.box("PotFoot", 0, h * 0.1, 0, w * 0.72, h * 0.2, w * 0.72, Frost.NIGHT)
	s.box("Pot", 0, h * 0.52, 0, w * 0.88, h * 0.7, w * 0.88, color)
	s.box("PotLip", 0, h * 0.9, 0, w, h * 0.2, w, color)
	s.box("PotBand", 0, h * 0.46, 0, w * 0.91, 0.13, w * 0.91, band, Kit.NEON)
	Frost.cap(s, 0, h + 0.03, 0, w * 0.82, w * 0.82, seed, 1, 0.2)
	return h + 0.12
end

function WinterPlants.props(add: (string, string, { any }) -> (), fine: boolean)
	do -- the plaza's pines: a square planter with a ledge, holly round the foot, a string of lights
		local s = Kit.new()
		local top = planter(s, 5, 5, 1.7, Winter.CYAN, 3)
		pine(s, top - 0.1, 9.4, 3.1, if fine then 5 else 4, 4, fine)
		string_(s, top, 9.4, 3.1, 18, 3.2, 0.34)
		for i, at in { { -1.75, -1.75 }, { 1.75, 1.75 }, { 1.75, -1.75 }, { -1.75, 1.75 } } do
			s.box("Sprig", at[1], top + 0.35, at[2], 1, 0.7, 0.9, HOLLY[i % 3 + 1], { collide = false, rot = { 0, i * 25, 0 } })
			for b = 0, if fine then 1 else 0 do
				s.box("Berry", at[1] + b * 0.3 - 0.1, top + 0.76 + b * 0.05, at[2] + 0.2 - b * 0.3, 0.26, 0.26, 0.26, BERRY, Kit.SOFT)
			end
		end
		add("winter_pine_planter", "Lit pine", s.parts)
	end
	do -- a sapling in a wooden box, for along the walls
		local s = Kit.new()
		local top = planter(s, 2.6, 2.6, 1.3, Winter.GOLD, 7)
		pine(s, top - 0.1, 6, 1.95, if fine then 4 else 3, 8, fine)
		add("winter_sapling", "Pine sapling", s.parts)
	end
	do -- the tall pair by the entrance and the leaderboard
		local s = Kit.new()
		local top = planter(s, 5.6, 5.6, 1.5, Winter.RED, 13)
		pine(s, top - 0.1, 14, 4.4, if fine then 6 else 5, 14, fine)
		string_(s, top, 14, 4.4, 30, 4, 0.4)
		add("winter_pine_tall", "Tall pine", s.parts)
	end
	do -- growing out of a snowbank, no pot
		local s = Kit.new()
		s.box("Mound", 0, 0.2, 0, 2.6, 0.5, 2.4, Winter.SNOW[1], { material = "Snow", collide = false, rot = { 0, 20, 0 } })
		s.box("Mound", 0.2, 0.42, 0.1, 1.5, 0.45, 1.5, Winter.SNOW[2], { material = "Snow", collide = false, rot = { 0, 50, 0 } })
		fern(s, 0.4, 2.7, if fine then 9 else 7, 21, fine)
		add("winter_fern", "Frosted fern", s.parts)
	end
	for _, pot in { { "winter_fern_pot", TERRACOTTA, Winter.CYAN, 31 }, { "winter_fern_pot_blue", { 44, 70, 168 }, Winter.GOLD, 33 } } do
		local s = Kit.new()
		local top = clayPot(s, 2.5, 1.9, pot[2] :: { number }, pot[3] :: { number }, pot[4] :: number)
		fern(s, top, 2.7, if fine then 10 else 8, pot[4] :: number, fine)
		add(pot[1] :: string, "Potted fern", s.parts)
	end
	do -- a long planter of holly
		local s = Kit.new()
		local top = planter(s, 7.6, 2.3, 1.5, Winter.CYAN, 41)
		holly(s, top - 0.1, 7.6, 2.3, if fine then 4 else 3, 42, fine)
		add("winter_holly", "Holly planter", s.parts)
	end
	do -- one round bush for a corner
		local s = Kit.new()
		local top = clayPot(s, 2.7, 1.6, Kit.PLUM, Winter.RED, 51)
		holly(s, top - 0.1, 2.5, 2.5, 1, 52, fine)
		add("winter_holly_pot", "Holly bush", s.parts)
	end
end

return WinterPlants
