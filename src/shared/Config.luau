-- Feel and performance numbers. Money, health and QTE windows live in Economy.luau.
local Config = {}

Config.VoxelSize = 0.7 -- studs per voxel of a toy on the smash pad
Config.MaxMergeEdge = 4 -- voxels; longer runs are split into more parts

Config.Debris = {
	MaxPerPlayer = 60, -- loose pieces; past this, new voxels are folded into existing pieces
	MaxPerSwing = 10, -- pieces one swing may create
	CollectRadius = 6,
	PickupDelay = 0.6, -- seconds a new piece flies before it can be collected
	SettleSpeed = 1.5,
	SettleTime = 0.8,
}

Config.Qte = {
	Lead = 0.9, -- seconds from a beat starting to the needle reaching a centred target
	Intro = 1.0, -- pause before the first beat
	Latency = 0.6, -- how late a press message may arrive
	ClawRange = 4.5, -- studs either side of centre
	SlotSpacing = 2.8, -- studs between prizes in the machine
	Slots = 4, -- prizes on a shelf; a bigger pool shows a random few each play
	ClawPeriod = 3.2, -- seconds for one full sweep
}

-- player saves
Config.Save = {
	Store = "SmashAToy_Players", -- changing this name starts everyone over
	AutoSavePeriod = 120, -- seconds; leaving and shutdown save as well
	LoadTimeout = 90, -- seconds; long enough to take over from a server that still holds the save
}

-- the store gains decorations as total upgrade levels (plus unlocked tiers) reach these
Config.StoreStages = { 3, 7, 12, 18 }

-- the arcade map (positions are in MapLayout.json)
Config.StarterToy = true -- a new player finds one free toy on their pad
Config.TrophySize = 2.8 -- studs, the longest side of a toy on the shelves
Config.StatueSize = 9 -- studs, the showcase toy in the hall

-- how close (studs) a player walks to a machine to add it to the collection book
Config.Codex = { SeeRange = 12 }

Config.Rarity = {
	Common = { tier = 1, color = Color3.fromRGB(190, 196, 204) },
	Uncommon = { tier = 2, color = Color3.fromRGB(96, 200, 120) },
	Rare = { tier = 3, color = Color3.fromRGB(80, 150, 255) },
	Epic = { tier = 4, color = Color3.fromRGB(180, 100, 240) },
	Legendary = { tier = 5, color = Color3.fromRGB(255, 180, 40) },
	Mythic = { tier = 6, color = Color3.fromRGB(255, 80, 200) },
	Divine = { tier = 7, color = Color3.fromRGB(90, 235, 255) },
}

return Config
