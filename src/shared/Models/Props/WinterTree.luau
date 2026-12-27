-- The Great Tree in the middle of the plaza: a 22 stud evergreen on a snowed-in plinth, hung with
-- baubles in the seven rarity colours, little toys, a spiral of fairy lights and a turning star, with
-- presents all round its foot.
local Frost = require(script.Parent.Frost)
local Kit = require(script.Parent.Kit)
local Shared = script.Parent.Parent.Parent
local Rarity = require(Shared.Rarity)
local Winter = require(Shared.Winter)

local WinterTree = {}

WinterTree.Plinth = 22 -- studs across
local FLOOR = 1.5 -- the snow on top of the plinth
local LOW, TOP = 5.2, 19 -- where the lowest boughs leave the trunk, and the tip
local WIDE = 9.6 -- how far the lowest boughs reach
local TIERS = 9

-- how far out the tree reaches at height y
local function reach(y: number): number
	return WIDE * math.clamp((TOP + 0.9 - y) / (TOP + 0.9 - LOW), 0, 1) ^ 0.92
end

local function rarityColor(i: number): { number }
	return Rarity.Info[Rarity.Order[(i - 1) % #Rarity.Order + 1]].color
end

local STAR = {
	"....#....",
	"....#....",
	"...###...",
	"#########",
	".#######.",
	"..#####..",
	"..#####..",
	".###.###.",
	".#.....#.",
}

local function plinth(s: any, fine: boolean)
	local w = WinterTree.Plinth
	s.box("Plinth", 0, 0.4, 0, w, 0.8, w, Frost.NIGHT)
	s.box("PlinthGlow", 0, 0.62, 0, w + 0.24, 0.16, w + 0.24, Winter.CYAN, Kit.NEON)
	s.box("PlinthTop", 0, 1, 0, w - 1.6, 0.5, w - 1.6, Kit.PLUM)
	s.box("PlinthTrim", 0, 1.13, 0, w - 1.4, 0.12, w - 1.4, Winter.GOLD, Kit.NEON)
	s.box("Snow", 0, 1.34, 0, w - 2.4, 0.32, w - 2.4, Winter.SNOW[2], { material = "Snow" })
	-- snow spilling over the edge, heavier at the corners, and icicles where it hangs
	local roll = Frost.dice(11)
	for side = 0, 3 do
		local turn = side * 90
		local t = math.rad(turn)
		local c, n = math.cos(t), math.sin(t)
		for i, at in { -8.6, -6, 6.2, 8.8 } do
			local long, deep, tall = roll(2.2, 3.8), roll(1.3, 1.9), roll(0.45, 0.8)
			local along, out = at + roll(-0.4, 0.4), w / 2 - deep / 2 - 0.15 + i * 0.03
			s.box("Spill", along * c + out * n, 1.02 + tall / 2, -along * n + out * c, long, tall, deep, Winter.SNOW[i % 3 + 1],
				{ material = "Snow", collide = false, rot = { 0, turn, 0 } })
		end
		s.box("Sign", (w / 2 - 0.6) * n, 1.55, (w / 2 - 0.6) * c, 7.4, 1.5, 0.36, Frost.NIGHT,
			{ collide = false, rot = { 0, turn, 0 }, text = "MERRY SMASHMAS", textColor = Winter.GOLD })
		s.box("SignSnow", (w / 2 - 0.6) * n, 2.36, (w / 2 - 0.6) * c, 7.7, 0.26, 0.62, Winter.SNOW[1], { material = "Snow", collide = false, rot = { 0, turn, 0 } })
		Frost.icicles(s, -9.5 * c + (w / 2 + 0.05) * n, 9.5 * n + (w / 2 + 0.05) * c, 9.5 * c + (w / 2 + 0.05) * n, -9.5 * n + (w / 2 + 0.05) * c, 0.55, if fine then 16 else 6, 0.5, 40 + side)
	end
	-- a drift round the trunk
	for i = 0, 5 do
		local t = math.rad(i * 60 + 12)
		s.box("Drift", math.cos(t) * 1.7, 1.7, math.sin(t) * 1.7, roll(1.8, 2.6), roll(0.5, 1), roll(1.6, 2.3), Winter.SNOW[i % 3 + 1],
			{ material = "Snow", collide = false, rot = { 0, i * 60 + roll(-15, 15), 0 } })
	end
end

local function boughs(s: any, fine: boolean)
	local roll = Frost.dice(5)
	s.box("Trunk", 0, FLOOR + 2.4, 0, 1.9, 5, 1.9, Frost.BARK)
	s.box("Trunk", 0, FLOOR + 2.3, 0, 1.5, 4.8, 2.2, Frost.BARK_DARK)
	s.box("TrunkTop", 0, 12, 0, 1.1, 11, 1.1, Frost.BARK_DARK, Kit.SOFT)
	for tier = 1, TIERS do
		local a = (tier - 1) / (TIERS - 1)
		local y = LOW + (TOP - 1.6 - LOW) * a ^ 0.94
		local far = reach(y)
		local count = math.max(5, math.floor((if fine then 19 else 15) - a * (if fine then 12 else 9.5) + 0.5))
		local green = Winter.PINE[tier % 3 + 1]
		-- the dark heart, so nobody sees through to the trunk
		s.box("Heart", 0, y + 0.25, 0, far * 1.12, 1.15, far * 1.12, Winter.PINE[1], { collide = false, rot = { 0, tier * 19, 0 } })
		s.box("Heart", 0, y + 0.55, 0, far * 0.94, 1.15, far * 0.94, Winter.PINE[1], { collide = false, rot = { 0, tier * 19 + 45, 0 } })
		for i = 1, count do
			local turn = (i + tier * 0.5) * 360 / count + roll(-5, 5)
			local out = far * roll(0.9, 1.06)
			Frost.bough(s, 0, 0, turn, y + 1 - a * 0.2, far * 0.32, out, 1.7 - a * 0.75, math.max(0.9, far * 0.42 * roll(0.85, 1.1)),
				if i % 3 == 0 then Winter.PINE[(tier + 1) % 3 + 1] else green, if (i + tier) % 4 ~= 0 or fine then Winter.SNOW[(i + tier) % 2 + 1] else nil, fine, roll)
		end
	end
	s.box("Tip", 0, TOP - 0.7, 0, 0.9, 2.2, 0.9, Winter.PINE[2], { collide = false, rot = { 0, 45, 0 } })
	s.box("TipSnow", 0, TOP - 0.1, 0, 1.15, 0.5, 1.15, Winter.SNOW[1], Frost.SNOWY)
end

-- toys small enough to hang: a mallet, a prize capsule, a ticket, a gift
local function trinket(s: any, kind: number, x: number, y: number, z: number, turn: number)
	local look = { collide = false, rot = { 0, turn, 0 } }
	if kind == 0 then
		s.box("Charm", x, y - 0.75, z, 0.24, 1.3, 0.24, Kit.WOOD, look)
		s.box("Charm", x, y - 0.25, z, 0.7, 0.65, 1.25, Winter.RED, look)
		s.box("Charm", x, y - 0.25, z, 0.76, 0.71, 0.4, Winter.WHITE, look)
	elseif kind == 1 then
		s.ball("Charm", x, y - 0.6, z, 1.15, Winter.WHITE, Kit.SOFT)
		s.box("Charm", x, y - 0.6, z, 1.2, 0.2, 1.2, Kit.INK, look)
	elseif kind == 2 then
		s.box("Charm", x, y - 0.55, z, 0.14, 0.75, 1.35, Winter.GOLD, look)
		s.box("Charm", x, y - 0.55, z, 0.2, 0.4, 0.4, Winter.RED, look)
	else
		s.box("Charm", x, y - 0.6, z, 0.85, 0.85, 0.85, Kit.PLUM, look)
		s.box("Charm", x, y - 0.6, z, 0.24, 0.93, 0.93, Winter.GOLD, look)
		s.box("Charm", x, y - 0.6, z, 0.9, 0.9, 0.24, Winter.GOLD, look)
	end
end

local function dressing(s: any, fine: boolean)
	local roll = Frost.dice(23)
	-- one string of lights, wound five times round from the bottom to the top
	local lights, turns = 112, 6.2
	local lx, ly, lz
	for i = 0, lights do
		local a = (i / lights) ^ 0.82
		local y = LOW + 0.1 + (TOP - 1.6 - LOW) * a
		local r = reach(y) * 0.95 + 0.25
		local t = a * turns * math.pi * 2
		local x, z = math.cos(t) * r, math.sin(t) * r
		y += math.sin(i * 1.9) * 0.12
		Frost.bulb(s, x, y, z, 0.4, i)
		if fine and lx then
			local dx, dy, dz = x - lx, y - ly, z - lz
			local flat = math.sqrt(dx * dx + dz * dz)
			s.box("Wire", (x + lx) / 2, (y + ly) / 2 + 0.26, (z + lz) / 2, math.sqrt(flat * flat + dy * dy), 0.09, 0.09, Winter.WIRE,
				{ collide = false, rot = { 0, math.deg(math.atan2(-dz, dx)), math.deg(math.atan2(dy, flat)) } })
		end
		lx, ly, lz = x, y, z
	end
	-- baubles by rarity: the common ones low down, the divine ones near the star
	local hung = 0
	for ring, count in { 12, 11, 9, 8, 7, 5, 4 } do
		local y = LOW - 0.5 + (ring - 1) * 1.86
		for i = 1, count do
			hung += 1
			local t = (i + ring * 0.37) / count * math.pi * 2
			local r = reach(y + 0.7) + 0.1
			local x, z = math.cos(t) * r, math.sin(t) * r
			if (i + ring) % 4 == 0 then
				trinket(s, hung // 3 % 4, x, y, z, math.deg(-t))
			else
				local size = 1.5 - ring * 0.08
				s.ball("Bauble", x, y - size / 2, z, size, rarityColor(ring), { collide = false })
				s.box("BaubleCap", x, y + 0.04, z, 0.3, 0.24, 0.3, Winter.GOLD, { material = "Metal", collide = false })
			end
		end
	end
	-- the star turns, and lights the snow under it
	for r, row in STAR do
		local from, to = string.find(row, "#+")
		while from do
			s.box("Star", ((from + to) / 2 - 5) * 0.36, TOP + 0.35 + (#STAR - r + 0.5) * 0.36, 0, (to - from + 1) * 0.36, 0.36, 0.72 + (5 - math.abs(r - 5)) * 0.05,
				Winter.GOLD, { material = "Neon", collide = false, anim = { kind = "spin", speed = 22 }, light = if r == 5 then 30 else nil })
			from, to = string.find(row, "#+", to + 1)
		end
	end
	-- two rings of presents
	local wraps = { Winter.RED, Winter.CYAN, Kit.PLUM, Winter.GOLD, Kit.GREEN, Kit.PINK, Winter.WHITE }
	for i = 1, 17 do
		local outer = i <= 10
		local t = math.rad(if outer then i * 36 + 14 else (i - 10) * 51.4)
		local r = if outer then 7.9 + roll(-0.4, 0.5) else 4.7 + roll(-0.3, 0.3)
		local w = if outer then roll(1.3, 2) else roll(1.7, 2.4)
		local wrap = wraps[i % #wraps + 1]
		Frost.present(s, math.cos(t) * r, FLOOR - 0.06, math.sin(t) * r, w, w * roll(0.65, 1.1), roll(0, 90), wrap,
			if wrap == Winter.GOLD or wrap == Winter.WHITE then Winter.RED else Winter.GOLD)
	end
end

function WinterTree.props(add: (string, string, { any }) -> (), fine: boolean)
	local s = Kit.new()
	plinth(s, fine)
	boughs(s, fine)
	dressing(s, fine)
	add("winter_great_tree", "The Great Tree", s.parts)
end

return WinterTree
