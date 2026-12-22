-- Economy.luau: starting numbers for the claw machine destruction game (MVP).
-- Tuned with design/economy_sim.py. Tables are indexed by level + 1 (level 0 = first entry).
-- Times are in seconds, money in coins. Bag capacity counts voxels.
-- A collected piece is worth its voxel share of 80% of the toy value; the hidden Core is the other 20%.

local Economy = {}

Economy.ToyTiers = {
	-- playCost = coins for one go on the claw, squeezes = timing beats once it has the toy
	-- value = coins for all parts at x1.0, health = total for the toy, voxels = target solid voxel count
	{ value = 40, health = 60, voxels = 200, rarity = "Common", squeezes = 1, unlockCost = 0, playCost = 10 },
	{ value = 110, health = 190, voxels = 300, rarity = "Uncommon", squeezes = 1, unlockCost = 150, playCost = 25 },
	{ value = 300, health = 600, voxels = 430, rarity = "Rare", squeezes = 2, unlockCost = 900, playCost = 65 },
	{ value = 800, health = 1800, voxels = 640, rarity = "Epic", squeezes = 2, unlockCost = 4000, playCost = 170 },
	{ value = 2100, health = 5400, voxels = 850, rarity = "Legendary", squeezes = 3, unlockCost = 14000, playCost = 450 },
	{ value = 5500, health = 16000, voxels = 1100, rarity = "Mythic", squeezes = 3, unlockCost = 50000, playCost = 1150 },
	{ value = 14000, health = 48000, voxels = 1400, rarity = "Divine", squeezes = 4, unlockCost = 160000, playCost = 2900 },
}
Economy.CoreShare = 0.2 -- the last piece, the Core, holds 20% of the toy's value

-- permanent extra on every sale, earned the first time each toy is won. Duplicates add nothing.
Economy.ToyBonus = { Common = 0.005, Uncommon = 0.005, Rare = 0.01, Epic = 0.01, Legendary = 0.02, Mythic = 0.025, Divine = 0.04 }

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

Economy.Qte = {
	-- scored once for how centred the claw is on the toy, then once per squeeze
	points = { Perfect = 2, Good = 1, Miss = 0 },
	aimTime = 20, -- the claw drops by itself after this
	-- studs from the toy's centre, before claw upgrades (they grow with the timing windows)
	aimPerfect = 0.32,
	aimGood = 0.7,
	-- share of the maximum score needed, and the multiplier on part value.
	-- The claw always keeps what it touches, so the lowest grade is still a win.
	grades = {
		{ name = "Mint", minShare = 1, multiplier = 1.25 },
		{ name = "Clean", minShare = 0.6, multiplier = 1.1 },
		{ name = "Win", minShare = 0, multiplier = 1 },
	},
}

-- one swing removes damage * voxels / health voxels (before merging leftovers)
Economy.Smash = { swingInterval = 0.55 }

return Economy
