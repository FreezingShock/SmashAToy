-- Economy.luau: starting numbers for the claw machine destruction game (MVP).
-- Tuned with design/economy_sim.py. Tables are indexed by level + 1 (level 0 = first entry).
-- Times are in seconds, money in coins. Bag capacity counts voxels.
-- A collected piece is worth its voxel share of 80% of the toy value; the hidden Core is the other 20%.

local Economy = {}

Economy.ToyTiers = {
	-- playCost = coins for one go on the claw, squeezes = timing beats once it has the toy
	-- the claw machine goes stage 1, 2, 3, then the next rarity: stageCost = price of stages 2 and 3,
	-- unlockCost = price of this rarity once the one before it is at stage 3
	-- value = coins for all parts at x1.0, health = base breaking power, voxels = target solid voxel count
	{ value = 120, health = 60, voxels = 200, rarity = "Common", squeezes = 1, unlockCost = 0, stageCost = { 30, 45 }, playCost = 10 },
	{ value = 330, health = 190, voxels = 300, rarity = "Uncommon", squeezes = 1, unlockCost = 75, stageCost = { 360, 540 }, playCost = 25 },
	{ value = 900, health = 600, voxels = 430, rarity = "Rare", squeezes = 2, unlockCost = 900, stageCost = { 1600, 2400 }, playCost = 65 },
	{ value = 2400, health = 1800, voxels = 640, rarity = "Epic", squeezes = 2, unlockCost = 4000, stageCost = { 5600, 8400 }, playCost = 170 },
	{ value = 6300, health = 5400, voxels = 850, rarity = "Legendary", squeezes = 3, unlockCost = 42000, stageCost = { 60000, 90000 }, playCost = 450 },
	{ value = 16500, health = 16000, voxels = 1100, rarity = "Mythic", squeezes = 3, unlockCost = 150000, stageCost = { 192000, 288000 }, playCost = 1150 },
	{ value = 42000, health = 48000, voxels = 1400, rarity = "Divine", squeezes = 4, unlockCost = 320000, stageCost = { 240000, 360000 }, playCost = 2900 },
}
Economy.StageValue = { 1, 1.05, 1.1 } -- multiplier on toys won from a machine at stage 1, 2, 3
Economy.CoreShare = 0.2 -- the last piece, the Core, holds 20% of the toy's value

-- permanent extra on every sale, earned the first time each toy is won. Duplicates add nothing.
Economy.ToyBonus = { Common = 0.005, Uncommon = 0.005, Rare = 0.01, Epic = 0.01, Legendary = 0.02, Mythic = 0.025, Divine = 0.04 }

-- How hard each voxel kind is to break (the toy's "type"), beside plastic. A toy's breaking power
-- is its rarity's health x this averaged over its voxels x trait x size (shared/Breaking).
Economy.Materials = { Plastic = 1, Trim = 1, Metal = 1.8, Rubber = 1.4, Neon = 0.85, Glass = 0.6 }

-- What a prize can roll on top of its rarity: at most one trait and one size, two separate rolls.
-- oneIn = one toy in this many has it, value = multiplier on the toy's parts. Looks are in Traits.luau.
Economy.Traits = {
	poisonous = { oneIn = 60, value = 1.5, health = 1.1 },
	zombified = { oneIn = 70, value = 1.6, health = 1.15 },
	frozen = { oneIn = 85, value = 1.8, health = 1.2 },
	candied = { oneIn = 100, value = 2, health = 1.2 },
	fiery = { oneIn = 120, value = 2.3, health = 1.3 },
	electric = { oneIn = 160, value = 2.75, health = 1.4 },
	shadow = { oneIn = 220, value = 3.25, health = 1.5 },
	golden = { oneIn = 300, value = 5, health = 1.6 },
	emerald = { oneIn = 450, value = 6, health = 1.8 },
	diamond = { oneIn = 800, value = 9, health = 2 },
	rainbow = { oneIn = 1500, value = 13, health = 2.25 },
	galaxy = { oneIn = 3000, value = 22, health = 2.5 },
}
-- health = multiplier on the toy's breaking power (shared/Breaking). Only a Colossal toy takes more bag space.
Economy.Sizes = {
	small = { oneIn = 15, value = 1.2, health = 0.65 },
	large = { oneIn = 20, value = 1.5, health = 1.15 },
	tiny = { oneIn = 50, value = 1.75, health = 0.4 },
	huge = { oneIn = 80, value = 2.5, health = 1.3 },
	colossal = { oneIn = 500, value = 5, health = 1.6 },
}
Economy.ColossalBulk = 2.5 -- times the bag space of a normal toy, so it takes more than one trip
Economy.AnnounceOneIn = 400 -- a win at least this rare is told to the whole server

-- one-time coins for filling the collection book: { half the set, the whole set }.
-- Coins only, so sets never stack onto the sell bonus above.
Economy.CodexRewards = {
	toys = {
		Common = { 30, 120 },
		Uncommon = { 90, 330 },
		Rare = { 270, 900 },
		Epic = { 700, 2400 },
		Legendary = { 1900, 6300 },
		Mythic = { 5000, 16500 },
		Divine = { 12500, 42000 },
	},
	tools = { 500, 5000 },
	machines = { 100, 500 },
}

-- prices of 500 or more were doubled on 2026-12-22 to pay for toy bonuses, traits and sizes. Later that day
-- payouts were tripled, and prices from 10,000 climbed with them (x3, or x2 from 100,000).
Economy.Upgrades = {
	hammer = {
		cost = { 30, 55, 110, 205, 390, 1490, 2820, 5360, 30570, 58080, 110370, 209670, 265600, 504640, 958800, 1821740 }, -- price of level 1, 2, ...
		damage = { 10, 14, 21, 30, 44, 64, 93, 135, 195, 283, 411, 596, 864, 1253, 1816, 2633, 3818 },
	},
	claw = {
		cost = { 45, 85, 160, 310, 1170, 2230 }, -- price of level 1, 2, ...
		perfectWindow = { 0.06, 0.066, 0.072, 0.078, 0.084, 0.09, 0.096 }, -- +/- seconds
		goodWindow = { 0.15, 0.165, 0.18, 0.195, 0.21, 0.225, 0.24 },
	},
	bag = {
		cost = { 35, 65, 115, 205, 365, 1320, 2380, 4290, 7710, 41670 }, -- price of level 1, 2, ...
		-- a whole toy of the rarity you are on fits in the bag you have by then (see ToyTiers voxels)
		capacity = { 220, 330, 460, 600, 750, 950, 1200, 1500, 1900, 2400, 3000 },
	},
	buyer = {
		cost = { 80, 170, 355, 1480, 3110, 6530, 41160, 86460, 181560, 254160 }, -- price of level 1, 2, ...
		sellMultiplier = { 1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8, 1.9, 2.0 },
	},
}

-- bigger rooms (sizes are in MapLayout.json roomLevels): price of level 1, 2, 3.
-- Switched off for now (Nate 2026-12-22): every room is the level 0 size and nothing offers a
-- bigger one. Saved levels are kept, so `open = true` brings them all back.
Economy.RoomExpansions = { open = false, cost = { 600, 6000, 45000 } }

Economy.Qte = {
	-- scored once for how centred the claw is on the toy, then once per squeeze
	points = { Perfect = 2, Good = 1, Miss = 0 },
	aimTime = 20, -- the claw drops by itself after this
	freshToys = 2, -- plain toys swapped for new ones after a win, besides the one won
	-- studs from the toy's centre, before claw upgrades (they grow with the timing windows)
	aimPerfect = 0.32,
	aimGood = 0.7,
	-- One of three games tightens the claw, picked for each grab (shared/Grip). The rings use the claw
	-- upgrade's own windows; these two grow by the same share. Sized so an average player gets
	-- about the same grades from each (design/economy_sim.py).
	dots = { perSqueeze = 2, extra = 1, perfect = 0.72, good = 1.15, limit = 1.5 }, -- circles, and seconds per circle
	-- stretches graded, board units off the line, seconds before the fuse is lit, and its speed in units a second
	path = { perSqueeze = 2, extra = 1, perfect = 0.1, good = 0.2, head = 1.2, fuse = 1.35 },
	-- share of the maximum score needed, and the multiplier on part value.
	-- The claw always keeps what it touches, so the lowest grade is still a win.
	grades = {
		{ name = "Mint", minShare = 1, multiplier = 1.25 },
		{ name = "Clean", minShare = 0.6, multiplier = 1.1 },
		{ name = "Win", minShare = 0, multiplier = 1 },
	},
}

-- Arrows that push the claw between the drop and the grab (shared/Drift). Each card is rolled on its own.
Economy.Drift = {
	cards = 4,
	blank = 0.25, -- chance of an X, which does nothing
	gold = 0.08, -- chance of a gold arrow: it pushes goldPush times as far and adds goldValue to the toy's worth
	goldPush = 1.8,
	goldValue = 0.25,
	push = 1, -- studs one arrow moves the claw; toys stand 2.2 apart
	tierGrow = 0.05, -- pushes grow this much with each rarity
	steady = 0.06, -- and shrink this much with each claw upgrade
	perfect = 0.08, -- +/- seconds around the hit to brace, before claw upgrades
	good = 0.18,
	brace = { Perfect = 0.8, Good = 0.5 }, -- share of the push a brace takes away
}

-- one swing removes damage * voxels / health voxels (before merging leftovers)
Economy.Smash = { swingInterval = 0.55 }

return Economy
