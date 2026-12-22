-- Economy.luau: starting numbers for the claw machine destruction game (MVP).
-- Tuned with design/economy_sim.py. Tables are indexed by level + 1 (level 0 = first entry).
-- Times are in seconds, money in coins. Bag capacity counts voxels.
-- A collected piece is worth its voxel share of 80% of the toy value; the hidden Core is the other 20%.

local Economy = {}

Economy.ToyTiers = {
	-- value = coins for all parts at x1.0, health = total for the toy, voxels = target solid voxel count
	{ value = 40, health = 60, voxels = 200, rarity = "Common", carryBeats = 1, unlockCost = 0 },
	{ value = 110, health = 190, voxels = 300, rarity = "Uncommon", carryBeats = 1, unlockCost = 150 },
	{ value = 300, health = 600, voxels = 430, rarity = "Rare", carryBeats = 2, unlockCost = 900 },
	{ value = 800, health = 1800, voxels = 640, rarity = "Epic", carryBeats = 2, unlockCost = 4000 },
	{ value = 2100, health = 5400, voxels = 850, rarity = "Legendary", carryBeats = 3, unlockCost = 14000 },
	{ value = 5500, health = 16000, voxels = 1100, rarity = "Mythic", carryBeats = 3, unlockCost = 50000 },
	{ value = 14000, health = 48000, voxels = 1400, rarity = "Divine", carryBeats = 4, unlockCost = 160000 },
}
Economy.CoreShare = 0.2 -- the last piece, the Core, holds 20% of the toy's value

-- permanent extra on every sale, earned the first time each toy is won. Duplicates add nothing.
Economy.ToyBonus = { Common = 0.005, Uncommon = 0.005, Rare = 0.01, Epic = 0.01, Legendary = 0.02, Mythic = 0.025, Divine = 0.04 }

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

Economy.Upgrades = {
	hammer = {
		cost = { 30, 55, 110, 205, 390, 745, 1410, 2680, 5095, 9680, 18395, 34945, 66400, 126160, 239700, 455435 }, -- price of level 1, 2, ...
		damage = { 10, 14, 21, 30, 44, 64, 93, 135, 195, 283, 411, 596, 864, 1253, 1816, 2633, 3818 },
	},
	claw = {
		cost = { 45, 85, 160, 310, 585, 1115 }, -- price of level 1, 2, ...
		perfectWindow = { 0.06, 0.066, 0.072, 0.078, 0.084, 0.09, 0.096 }, -- +/- seconds
		goodWindow = { 0.15, 0.165, 0.18, 0.195, 0.21, 0.225, 0.24 },
	},
	bag = {
		cost = { 35, 65, 115, 205, 365, 660, 1190, 2145, 3855, 6945 }, -- price of level 1, 2, ...
		capacity = { 160, 256, 352, 448, 544, 640, 736, 832, 928, 1024, 1120 },
	},
	buyer = {
		cost = { 80, 170, 355, 740, 1555, 3265, 6860, 14410, 30260, 63540 }, -- price of level 1, 2, ...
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
