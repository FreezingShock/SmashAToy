--!strict
-- Charms: 28 little treasures, four to a rarity, that turn up in the Cores of toys the player won.
-- Pure data and rules: the pictures (9 by 9 cells, one letter a cell), what a Core may hold, and the
-- boxes a picture is drawn from. Drawn by src/client/CharmArt.luau. Odds and coins: Economy.Charms.
-- Ids are saved with the player (`charms`), so never rename one.

local Charms = {}

Charms.GRID = 9 -- cells across and up

export type Charm = { id: string, name: string, rarity: string, art: { string } }
export type Row = { rarity: string, name: string, charms: { Charm } }
-- cells from the picture's top left corner
export type Box = { x: number, y: number, w: number, h: number, color: { number }, neon: boolean }

-- a letter's color; a * in front glows
local PALETTE: { [string]: string } = {
	r = "EF4358", R = "B82D4A", o = "FF8A33", a = "F7AE1B", y = "FFD23F", l = "9BDB4D", g = "4CB44C",
	f = "2F7D4C", t = "1FA7A0", s = "5CC8F5", b = "3D7DF0", n = "2C3A78", p = "7B4BE0", v = "B79CFF",
	k = "FF5FA2", h = "FF9DB8", e = "FFC79A", c = "FFEFC9", w = "FFFFFF", d = "E4E9F7", T = "D9A066",
	B = "8C5A3B", H = "5A3A31", i = "232433", S = "AEB9C7", G = "6B7388", A = "FFC23A", N = "*35F2D0",
	Y = "*FFF04D", K = "*FF4FB0", V = "*B45CFF",
}

local function row(rarity: string, name: string, list: { { any } }): Row
	local charms = {}
	for i, entry in list do
		charms[i] = { id = entry[1], name = entry[2], rarity = rarity, art = entry[3] }
	end
	return { rarity = rarity, name = name, charms = charms }
end

-- Common to Divine
Charms.Rows = {
	row("Common", "Pocket Finds", {
		{ "lost_button", "Lost Button", {
			"..bbbbb..", ".bbsssbb.", "bbsssssbb", "bssisissb", "bsssssssb",
			"bssisissb", "bbsssssbb", ".bbsssbb.", "..bbbbb.." } },
		{ "lucky_die", "Lucky Die", {
			".........", ".wwwwwww.", ".wiwwwiw.", ".wwwwwww.", ".wwwrwww.",
			".wwwwwww.", ".wiwwwiw.", ".wwwwwww.", "........." } },
		{ "marble", "Marble", {
			"..ttttt..", ".ttwssst.", "ttwsskkst", "ttsskkkst", "tsskkksst",
			"tskkksstt", "tskkssstt", ".tssssst.", "..ttttt.." } },
		{ "spare_key", "Spare Key", {
			"...AAA...", "..AA.AA..", "..A...A..", "..AA.AA..", "...AAA...",
			"....A....", "....AAA..", "....A....", "....AAA.." } },
	}),
	row("Uncommon", "Snack Bar", {
		{ "cherry_pair", "Cherry Pair", {
			"......gg.", "....ggg..", "...g.g...", "..g...g..", ".rrr..rrr",
			"rwrrr.wrr", "rrrrr.rrr", "rrrrr....", ".rrr....." } },
		{ "pizza_slice", "Pizza Slice", {
			"TTTTTTTTT", "aTTTTTTTa", ".yyyyyyy.", ".yrryyyy.", "..yryyy..",
			"..yyyry..", "...yyy...", "...yry...", "....y...." } },
		{ "popcorn_tub", "Popcorn Tub", {
			"..c.cc...", ".cccwccc.", "cwccccwcc", "rwrwrwrwr", "rwrwrwrwr",
			".wrwrwrw.", ".wrwrwrw.", ".wrwrwrw.", "..rwrwr.." } },
		{ "fizz_cup", "Fizz Cup", {
			"......rr.", ".....r...", ".wwwwrww.", ".sssssss.", ".skksskk.",
			"..skkkks.", "..sskkss.", "..ssssss.", "...ssss.." } },
	}),
	row("Rare", "Arcade Bits", {
		{ "joystick", "Joystick", {
			"...rrr...", "..rrwrr..", "..rrrrr..", "...rrr...", "....S....",
			"....S....", ".nnnnnnn.", "nnYnnnKnn", "nnnnnnnnn" } },
		{ "prize_token", "Prize Token", {
			"..aaaaa..", ".aAAAAAa.", "aAAyyAAAa", "aAyAAyAAa", "aAAyyAAAa",
			"aAAAAyAAa", "aAAyyAAAa", ".aAAAAAa.", "..aaaaa.." } },
		{ "tiny_cabinet", "Tiny Cabinet", {
			".pppppp..", ".pYKNYp..", ".pppppp..", ".piiiip..", ".piNiip..",
			".piiKip..", "pppppppp.", ".prvvyp..", ".pppppp.." } },
		{ "headphones", "Headphones", {
			"..kkkkk..", ".kk...kk.", "kk.....kk", "k.......k", "k.......k",
			"vvv...vvv", "vKv...vKv", "vvv...vvv", ".v.....v." } },
	}),
	row("Epic", "Workshop", {
		{ "mini_mallet", "Mini Mallet", {
			".rrrrrrr.", "rrwrrrrrr", "rrrrrrrrr", ".rrrrrrr.", "....T....",
			"....T....", "....T....", "....B....", "....B...." } },
		{ "magnet", "Magnet", {
			"rrr...rrr", "rrr...rrr", "rrr...rrr", "rrr...rrr", "rrr...rrr",
			"rrrr.rrrr", ".rrrrrrr.", "..rrrrr..", "........." } },
		{ "boom_ball", "Boom Ball", {
			"......Y..", ".....T.Y.", "....T....", "..iiiii..", ".iiwiiii.",
			"iiwiiiiii", "iiiiiiiii", ".iiiiiii.", "..iiiii.." } },
		{ "zap_bolt", "Zap Bolt", {
			".....YYY.", "....YYY..", "...YYY...", "..YYYYYY.", ".YYYYYY..",
			"....YYY..", "...YYY...", "..YYY....", "..Y......" } },
	}),
	row("Legendary", "Treasure", {
		{ "tiny_crown", "Tiny Crown", {
			"A...A...A", "A...A...A", "AA.AAA.AA", "AAAAAAAAA", "AKAANAAKA",
			"AAAAAAAAA", "aaaaaaaaa", ".........", "........." } },
		{ "gem_ring", "Gem Ring", {
			"...NNN...", "..NNwNN..", "...NNN...", "..AAAAA..", ".AA...AA.",
			".A.....A.", ".A.....A.", ".AA...AA.", "..AAAAA.." } },
		{ "trophy", "Trophy", {
			"AAAAAAAAA", "A.AAwAA.A", "A.AAwAA.A", "AAAAAAAAA", "..AAAAA..",
			"...AAA...", "....a....", "..aaaaa..", "..HHHHH.." } },
		{ "star_blade", "Star Blade", {
			".......dd", "......ddS", ".....ddS.", "....ddS..", "A..ddS...",
			"AAddS....", ".AAS.....", ".BAA.....", "B..AA...." } },
	}),
	row("Mythic", "Spell Shelf", {
		{ "love_potion", "Love Potion", {
			"...TTT...", "...ddd...", "...d.d...", "..dddd...", ".dKKKKd..",
			"dKKwKKKd.", "dKwKKKKd.", "dKKKKKKd.", ".dddddd.." } },
		{ "glow_shroom", "Glow Shroom", {
			"..KKKKK..", ".KwKKKwK.", "KKKKwKKKK", "KwKKKKKwK", "KKKKKKKKK",
			"...ccc...", "...cic...", "...ccc...", "..ccccc.." } },
		{ "crystal_ball", "Crystal Ball", {
			"..VVVVV..", ".VVwVVVV.", "VVwVVYVVV", "VVVVYYYVV", "VVVVVYVVV",
			".VVVVVVV.", "..VVVVV..", ".aaaaaaa.", "aaaaaaaaa" } },
		{ "moon_wand", "Moon Wand", {
			".....YYY.", "....YY...", "....YY...", "....YY.Y.", ".....YYY.",
			"....p....", "...p.....", "..p......", ".p......." } },
	}),
	row("Divine", "Sky Box", {
		{ "wish_star", "Wish Star", {
			"....Y....", "....Y....", "...YYY...", "YYYYYYYYY", ".YYYwYYY.",
			"..YYYYY..", "..YYYYY..", ".YYY.YYY.", ".Y.....Y." } },
		{ "ring_planet", "Ring Planet", {
			"..ooooo..", ".oooooooo", "ooeoooooN", "oooooooNN", "oooooNNNo",
			"ooNNNoooo", "NNNoooooo", "NoooooooN", "..ooooo.." } },
		{ "pocket_rocket", "Pocket Rocket", {
			"....r....", "...rrr...", "..wwwww..", "..wNNww..", "..wNNww..",
			"..wwwww..", ".rwwwwwr.", "rr.ooo.rr", "....Y...." } },
		{ "halo_cloud", "Halo Cloud", {
			"..NNNNN..", ".N.....N.", "..NNNNN..", "....ww...", "..wwwwww.",
			".wwwwwwww", "wwiwwiwww", "wwwwwwwww", ".dddddddd" } },
	}),
} :: { Row }

local byId: { [string]: Charm } = {}
local rowOf: { [string]: Row } = {}
Charms.Total = 0
for _, info in Charms.Rows do
	rowOf[info.rarity] = info
	for _, charm in info.charms do
		byId[charm.id] = charm
		Charms.Total += 1
	end
end

function Charms.get(id: string): Charm?
	return byId[id]
end

function Charms.row(rarity: string): Row?
	return rowOf[rarity]
end

-- how many of a row the player has; of all of them without a rarity
function Charms.count(have: { [string]: boolean }, rarity: string?): number
	local found = 0
	for id, charm in byId do
		if have[id] == true and (not rarity or charm.rarity == rarity) then
			found += 1
		end
	end
	return found
end

-- The charm a Core of this rarity holds: always one the player misses, so a full row holds none.
-- `roll` says whether there is one and `pick` which, both 0 to 1.
function Charms.roll(have: { [string]: boolean }, rarity: string, chance: number, roll: number, pick: number): Charm?
	local info = rowOf[rarity]
	if not info or roll >= chance then
		return nil
	end
	local missing = {}
	for _, charm in info.charms do
		if have[charm.id] ~= true then
			table.insert(missing, charm)
		end
	end
	return missing[math.min(math.floor(pick * #missing) + 1, #missing)]
end

local function colorOf(letter: string): ({ number }, boolean)
	local hex = PALETTE[letter]
	local neon = string.sub(hex, 1, 1) == "*"
	local n = tonumber(string.sub(hex, -6), 16) :: number
	return { n // 65536, n // 256 % 256, n % 256 }, neon
end

local made: { [string]: { Box } } = {}

-- A picture as few boxes as it takes, or with `flat` its outline alone, all in one color.
function Charms.boxes(id: string, flat: boolean?): { Box }
	local key = if flat then id .. " flat" else id
	if made[key] then
		return made[key]
	end
	local art = (byId[id] :: Charm).art
	local used: { [number]: boolean } = {}
	local function at(x: number, y: number): string?
		if x > Charms.GRID or y > Charms.GRID or used[y * 16 + x] then
			return nil
		end
		local letter = string.sub(art[y], x, x)
		return if letter == "." then nil elseif flat then "#" else letter
	end
	local out: { Box } = {}
	for y = 1, Charms.GRID do
		for x = 1, Charms.GRID do
			local letter = at(x, y)
			if not letter then
				continue
			end
			local w, h = 1, 1
			while at(x + w, y) == letter do
				w += 1
			end
			local function full(line: number): boolean
				for i = x, x + w - 1 do
					if at(i, line) ~= letter then
						return false
					end
				end
				return true
			end
			while full(y + h) do
				h += 1
			end
			for line = y, y + h - 1 do
				for i = x, x + w - 1 do
					used[line * 16 + i] = true
				end
			end
			local color, neon = { 0, 0, 0 }, false
			if not flat then
				color, neon = colorOf(letter)
			end
			table.insert(out, { x = x - 1, y = y - 1, w = w, h = h, color = color, neon = neon })
		end
	end
	made[key] = out
	return out
end

return Charms
