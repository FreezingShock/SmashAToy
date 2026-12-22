-- Feel and performance numbers. Money, health and QTE windows live in Economy.luau.
local Config = {}

Config.VoxelSize = 0.7 -- studs per voxel of a toy on the smash pad
Config.MaxToyWidth = 21 -- studs; the room the smash bay has for a Huge or Colossal toy
Config.MaxToyHeight = 23
Config.MaxMergeEdge = 4 -- voxels; longer runs are split into more parts

Config.Debris = {
	MaxPerPlayer = 60, -- loose pieces; past this, new voxels are folded into existing pieces
	MaxPerSwing = 10, -- pieces one swing may create
	MaxEdge = 2.8, -- studs, so a Colossal toy does not drop boulders
	CollectRadius = 6,
	PickupDelay = 0.6, -- seconds a new piece flies before it can be collected
	SettleSpeed = 1.5,
	SettleTime = 0.8,
	Gravity = 196.2, -- studs/s^2, Roblox's default
	LobSpeed = 26, -- upward speed of a piece tossed to a spot
}

Config.PullRange = 11 -- studs from the pad centre that pulled pieces may land

Config.Qte = {
	Lead = 0.9, -- seconds from a beat starting to the needle reaching a centred target
	Intro = 1.0, -- pause before the first beat
	Latency = 0.6, -- how late a press message may arrive
	ClawRange = 4.5, -- studs either side of centre
	SlotSpacing = 2.8, -- studs between prizes in the machine
	Slots = 4, -- prizes on a shelf; a bigger pool shows a random few each play
	ClawPeriod = 3.2, -- seconds for one full sweep
}

-- the store gains decorations as total upgrade levels (plus unlocked tiers) reach these
Config.StoreStages = { 3, 7, 12, 18 }

-- the arcade map (positions are in MapLayout.json)
Config.StarterToy = true -- a new player finds one free toy on their pad
Config.TrophySize = 2.8 -- studs, the longest side of a toy on the shelves
Config.TrophyMax = 3.4 -- the most a big size can stretch that
Config.PrizeSize = 2.5 -- studs, the longest side of a toy in the claw machine
Config.PrizeMaxWidth = 2.75 -- just under Qte.SlotSpacing
Config.PrizeMaxHeight = 2.9 -- the lowered claw hangs right above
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

-- the toy's reactions
Config.WinceTime = 0.45 -- seconds the "ouch" face shows after a hit
Config.WobbleTime = 0.4
Config.WobbleDegrees = 4
Config.ShiverDegrees = 1.6 -- constant trembling when nearly smashed
Config.SqueakGap = 0.35 -- seconds between squeaks, so fast tools do not chatter

-- the smash meter
Config.Frenzy = {
	Seconds = 6,
	Full = 100,
	PerToy = 70, -- meter filled by smashing one whole toy
	MaxPerHit = 34, -- so one huge blast cannot fill it alone
	Interval = 0.5, -- tools swing this much sooner during a frenzy
	Cooldown = 0.35, -- and recharge in this share of the time
}

return Config
