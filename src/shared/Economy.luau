-- Economy.luau: starting numbers for the claw machine destruction game (MVP).
-- Tuned with design/economy_sim.py. Tables are indexed by level + 1 (level 0 = first entry).
-- Times are in seconds, money in coins. Bag capacity counts voxels.
-- A collected piece is worth its voxel share of 80% of the toy value; the hidden Core is the other 20%.

local Economy = {}

Economy.ToyTiers = {
	-- value = coins for all parts at x1.0, health = total for the toy, voxels = target solid voxel count
	{ value = 40, health = 60, voxels = 200, rarity = "Common", carryBeats = 1, unlockCost = 0 },
	{ value = 110, health = 190, voxels = 300, rarity = "Uncommon", carryBeats = 1, unlockCost = 150 },
	{ value = 300, health = 600, voxels = 430, rarity = "Rare", carryBeats = 2, unlockCost = 1800 },
	{ value = 800, health = 1800, voxels = 640, rarity = "Epic", carryBeats = 2, unlockCost = 8000 },
	{ value = 2100, health = 5400, voxels = 850, rarity = "Legendary", carryBeats = 3, unlockCost = 28000 },
	{ value = 5500, health = 16000, voxels = 1100, rarity = "Mythic", carryBeats = 3, unlockCost = 100000 },
	{ value = 14000, health = 48000, voxels = 1400, rarity = "Divine", carryBeats = 4, unlockCost = 320000 },
}
Economy.CoreShare = 0.2 -- the last piece, the Core, holds 20% of the toy's value

-- permanent extra on every sale, earned the first time each toy is won. Duplicates add nothing.
Economy.ToyBonus = { Common = 0.005, Uncommon = 0.005, Rare = 0.01, Epic = 0.01, Legendary = 0.02, Mythic = 0.025, Divine = 0.04 }

-- What a prize can roll on top of its rarity: at most one trait and one size, two separate rolls.
-- oneIn = one toy in this many has it, value = multiplier on the toy's parts. Looks are in Traits.luau.
Economy.Traits = {
	poisonous = { oneIn = 60, value = 1.25 },
	zombified = { oneIn = 70, value = 1.3 },
	frozen = { oneIn = 85, value = 1.4 },
	candied = { oneIn = 100, value = 1.5 },
	fiery = { oneIn = 120, value = 1.75 },
	electric = { oneIn = 160, value = 2 },
	shadow = { oneIn = 220, value = 2.5 },
	golden = { oneIn = 300, value = 3.5 },
	emerald = { oneIn = 450, value = 5 },
	diamond = { oneIn = 800, value = 8 },
	rainbow = { oneIn = 1500, value = 12 },
	galaxy = { oneIn = 3000, value = 20 },
}
-- health = multiplier on how much hitting the whole toy takes. Bag space does not change.
Economy.Sizes = {
	small = { oneIn = 15, value = 1, health = 0.65 },
	large = { oneIn = 20, value = 1.2, health = 1.15 },
	tiny = { oneIn = 50, value = 1.3, health = 0.4 },
	huge = { oneIn = 80, value = 1.8, health = 1.3 },
	colossal = { oneIn = 500, value = 4, health = 1.6 },
}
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

-- prices of 500 or more were doubled on 2026-12-22 to pay for toy bonuses, traits and sizes
Economy.Upgrades = {
	hammer = {
		cost = { 30, 55, 110, 205, 390, 1490, 2820, 5360, 10190, 19360, 36790, 69890, 132800, 252320, 479400, 910870 }, -- price of level 1, 2, ...
		damage = { 10, 14, 21, 30, 44, 64, 93, 135, 195, 283, 411, 596, 864, 1253, 1816, 2633, 3818 },
	},
	claw = {
		cost = { 45, 85, 160, 310, 1170, 2230 }, -- price of level 1, 2, ...
		perfectWindow = { 0.06, 0.066, 0.072, 0.078, 0.084, 0.09, 0.096 }, -- +/- seconds
		goodWindow = { 0.15, 0.165, 0.18, 0.195, 0.21, 0.225, 0.24 },
	},
	bag = {
		cost = { 35, 65, 115, 205, 365, 1320, 2380, 4290, 7710, 13890 }, -- price of level 1, 2, ...
		capacity = { 160, 256, 352, 448, 544, 640, 736, 832, 928, 1024, 1120 },
	},
	buyer = {
		cost = { 80, 170, 355, 1480, 3110, 6530, 13720, 28820, 60520, 127080 }, -- price of level 1, 2, ...
		sellMultiplier = { 1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8, 1.9, 2.0 },
	},
}

-- bigger rooms (sizes are in MapLayout.json roomLevels): price of level 1, 2, 3
Economy.RoomExpansions = { cost = { 600, 6000, 45000 } }

Economy.Qte = {
	-- beats: Drop, Grip, then carryBeats from the toy tier. Perfect = 2, Good = 1, Miss = 0.
	points = { Perfect = 2, Good = 1, Miss = 0 },
	beatGap = 2.2,
	aimTime = 9, -- the claw drops by itself after this
	-- share of the maximum score needed, and the multiplier on part value
	grades = {
		{ name = "Mint", minShare = 1, multiplier = 1.25 },
		{ name = "Clean", minShare = 0.67, multiplier = 1.1 },
		{ name = "Win", minShare = 0.34, multiplier = 1 },
		{ name = "Slip", minShare = 0, multiplier = 0.15 }, -- no toy, pays a scrap bag instead
	},
	firstGrabAlwaysWins = true,
}

-- one swing removes damage * voxels / health voxels (before merging leftovers)
Economy.Smash = { swingInterval = 0.55 }

return Economy
