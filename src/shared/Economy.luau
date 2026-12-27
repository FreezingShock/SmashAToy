-- Economy.luau: starting numbers for the claw machine destruction game (MVP).
-- Tuned with design/economy_sim.py. Tables are indexed by level + 1 (level 0 = first entry).
-- Times are in seconds, money in coins. Bag capacity counts voxels.
-- A collected piece is worth its voxel share of 80% of the toy value; the hidden Core is the other 20%,
-- times CoreBonus.

local Economy = {}

-- What a new player begins with. The levels are free, and a save from before is raised to them
-- (Rules.sanitize). Coins are for new saves only.
Economy.Start = {
	coins = 500,
	toy = "sir_quackers", -- the free first toy: the starting hammer can never break it in one hit
	weapons = { hammer = 4 }, -- Steel: a plain Common takes about two hits
	upgrades = { magnet = 3 },
	built = { "pad", "sell" }, -- what stands in their Arcade (shared/Builds)
	-- the free first toy is the first smash of the game, so it lasts: about 7 hits, each a bigger chunk
	-- than the last (shared/Starter). Later Commons keep ToyTiers[1].health.
	first = { toughness = 600, ramp = 1, finish = 0.25 },
	-- the first Common won from the claw lasts too: about 5 hits, paced the same way (2 without it)
	prize = { toughness = 400, ramp = 1, finish = 0.25 },
}

Economy.ToyTiers = {
	-- playCost = coins for one go on the claw: about a tenth to a fifth of what a typical toy from that machine
	-- sells for, so a play always pays for itself (python design/economy_sim.py --levels shows every level)
	-- the claw machine goes stage 1, 2, 3, then the next rarity: stageCost = price of stages 2 and 3,
	-- unlockCost = price of this rarity once the one before it is at stage 3
	-- value = coins for all parts at x1.0, health = base breaking power, voxels = target solid voxel count
	{
		value = 1200,
		health = 75,
		voxels = 200,
		rarity = "Common",
		unlockCost = 0,
		stageCost = { 600, 1000 },
		playCost = 200,
	},
	{
		value = 4200,
		health = 190,
		voxels = 300,
		rarity = "Uncommon",
		unlockCost = 4800,
		stageCost = { 8400, 13200 },
		playCost = 1500,
	},
	{
		value = 11000,
		health = 600,
		voxels = 430,
		rarity = "Rare",
		unlockCost = 36000,
		stageCost = { 60000, 96000 },
		playCost = 6000,
	},
	{
		value = 31000,
		health = 1800,
		voxels = 640,
		rarity = "Epic",
		unlockCost = 216000,
		stageCost = { 360000, 540000 },
		playCost = 22000,
	},
	{
		value = 84000,
		health = 5400,
		voxels = 850,
		rarity = "Legendary",
		unlockCost = 1680000,
		stageCost = { 2160000, 3120000 },
		playCost = 90000,
	},
	{
		value = 220000,
		health = 16000,
		voxels = 1100,
		rarity = "Mythic",
		unlockCost = 10800000,
		stageCost = { 10800000, 16800000 },
		playCost = 360000,
	},
	{
		value = 600000,
		health = 48000,
		voxels = 1400,
		rarity = "Divine",
		unlockCost = 60000000,
		stageCost = { 48000000, 84000000 },
		playCost = 1500000,
	},
}
-- The rarities past Divine (Rarity.Beyond), in order: tiers 8 to 15. No machine is one. A toy of one comes
-- from a Divine machine once the player has rebirthed `rebirths` times (0: no rebirth needed). `oneIn` is its
-- chance before any rebirth; each rebirth doubles it until it is one in `best` (Pool.beyond). So every rebirth
-- up to the fifth opens a new rarity at 1 in 2,500 and doubles the ones already open.
-- health steps by Pool.ease, so beside a Divine machine each is that much tougher and no more.
Economy.Beyond = {
	{ rarity = "Astral", value = 1500000, health = 72000, voxels = 1400, rebirths = 0, oneIn = 200, best = 40 },
	{ rarity = "Primal", value = 3750000, health = 108000, voxels = 1400, rebirths = 0, oneIn = 1000, best = 60 },
	{ rarity = "Abyssal", value = 9000000, health = 162000, voxels = 1400, rebirths = 0, oneIn = 4000, best = 90 },
	{ rarity = "Eternal", value = 25000000, health = 243000, voxels = 1400, rebirths = 1, oneIn = 5000, best = 130 },
	{ rarity = "Paradox", value = 60000000, health = 364500, voxels = 1400, rebirths = 2, oneIn = 10000, best = 200 },
	{ rarity = "Infinite", value = 150000000, health = 546750, voxels = 1400, rebirths = 3, oneIn = 20000, best = 300 },
	{ rarity = "Cosmic", value = 400000000, health = 820000, voxels = 1400, rebirths = 4, oneIn = 40000, best = 500 },
	{
		rarity = "Singularity",
		value = 1000000000,
		health = 1230000,
		voxels = 1400,
		rebirths = 5,
		oneIn = 80000,
		best = 800,
	},
}

-- what a toy of this tier is, 1 (Common) to 15 (Singularity)
function Economy.toy(tier: number): any
	return Economy.ToyTiers[tier] or Economy.Beyond[tier - #Economy.ToyTiers]
end

Economy.StageValue = { 1, 1, 1 } -- one entry a stage; what a machine pays on top is Economy.Pool.pay
Economy.CoreShare = 0.2 -- the last piece, the Core, holds 20% of the toy's value
Economy.CoreBonus = 2.5 -- and pays this much extra on it, so a Core is 50% of the toy and worth the walk
Economy.Worth = 1 + Economy.CoreShare * (Economy.CoreBonus - 1) -- what a whole toy pays, x its value

-- The mixed pool every toy machine draws from (shared/Pool). A machine's level is its rarity and stage, and
-- each upgrade changes how often each rarity comes, never what a toy of that rarity is.
Economy.Pool = {
	-- by stage, in percent: the rarities two below, one below, one above and two above the machine's own.
	-- Its own rarity is what is left. A rarity further below never comes.
	shape = {
		{ 8, 32, 7.5, 0.5 },
		{ 5, 22, 11, 1 },
		{ 3, 14, 16, 2 },
	},
	-- three rarities above and further: this many percent, and ten times less for each one more
	beyond = 0.05,
	-- the top rarity has a ladder of its own (Nate): 1 in 10,000,000 on the first machine, 1 in 100 on its
	-- own first one, about twice as likely with every upgrade, then these on its stages, in percent
	top = { first = 0.00001, stages = { 1, 2, 4 } },
	-- the top machine's share of the rarity two below its own, by stage (one below is what is left)
	topLow = { 14, 10, 7 },
	-- what every toy from a machine pays on top, by rarity and stage: the best machines give few top toys.
	-- Never less on a later stage of the same rarity: the UPGRADE card shows it (tests/claw_machines)
	pay = {
		{ 1, 1, 1 },
		{ 1.25, 1.25, 1.25 },
		{ 1.2, 1.2, 1.2 },
		{ 1.05, 1.05, 1.05 },
		{ 1.15, 1.3, 1.5 },
		{ 1.3, 1.55, 1.85 },
		{ 2.4, 3.1, 4 },
	},
	ease = 1.5, -- each rarity above the machine's own is only this much tougher to break
	stay = 3, -- plays a toy above the machine's rarity waits in the claw before it leaves
	pity = 10, -- wins in a row without a toy above its rarity (on the top one: without a top toy), then a golden play
}

-- Claw tickets: one is one free play on the highest rarity unlocked. A new save starts with `start`,
-- one more arrives every `every` seconds in the game (`premium` for Roblox Plus and Premium members), and a
-- smashed toy's Core drops one by chance, Common to Divine.
Economy.Tickets = {
	start = 3,
	every = 180,
	premium = 60,
	max = 999,
	chance = { 0.35, 0.4, 0.46, 0.54, 0.62, 0.72, 0.85 },
}

-- Toy Drop, the peg board machine beside the claw (shared/Drop). It is played with capsules, which only
-- smashing toys makes: never sold, never swapped for coins, and every drop wins a toy. Keep it so, or
-- it becomes a game of chance for something of value, which Roblox does not allow.
Economy.Drop = {
	start = 2,
	every = 3, -- toys smashed by the player for one capsule
	max = 99,
	priceShare = 0.25, -- its stages and rarities cost this share of the claw machine's
	chute = { 0, 12 }, -- the first and last column the chute can let go over: wall to wall
	sweep = 1.5, -- seconds from one end to the other
	-- between the chute and the fall the player's dice roll (Economy.Drift, deck "drop")
	gust = 0.1, -- how much more often a bounce goes with the wind, for each gust
	dicePegs = 2, -- pegs a Gold Pegs roll lights
	litPegs = { 5, 6, 7 }, -- gold pegs at the start, by stage of the machine
	pegValue = 0.1, -- what each gold peg touched adds to the toy's worth
	nudges = 3, -- pushes in one drop
	perfect = 0.1, -- seconds before a bounce: always works
	good = 0.21, -- works this often:
	goodChance = 0.75,
}

-- Toy Cannon, the late machine that gives toys fast (shared/Cannon). It is played with fuses, which only
-- the player's own frenzies make: never sold and never swapped for coins, and every round wins a toy.
-- The same rule as the capsules above, for the same reason. Lengths are the field's units.
Economy.Cannon = {
	needs = 6, -- the claw machine's rarity before it can be built (Mythic)
	build = 440000, -- its button, which builds it as Legendary I (Nate, 2026-12-23)
	priceShare = 0.5, -- later stages and rarities cost this share of the claw machine's
	start = 3, -- fuses waiting when it is built
	max = 99,
	balls = 3, -- for one fuse; the first toy hit ends the round
	-- front to back, each a step higher, so a ball too far can still land on a toy
	-- traits = times the usual chance of one; nil: always one
	rows = {
		{ z = 7, y = 1, count = 5, speed = 1, size = 1.6, traits = 1 },
		{ z = 10.5, y = 2, count = 5, speed = 1.3, size = 1.6, traits = 1 },
		{ z = 14, y = 3, count = 5, speed = 1.7, size = 1.55, traits = 2 },
		{ z = 17.5, y = 4, count = 4, speed = 2.2, size = 1.55, traits = 3 },
		{ z = 21, y = 5, count = 4, speed = 2.8, size = 1.5 },
	} :: { { z: number, y: number, count: number, speed: number, size: number, traits: number? } },
	reach = 0.6, -- how far beside a toy a ball still counts
	deep = 0.9, -- and how far in front or behind
	charge = 1.2, -- seconds from no power to full, and as long back down
	speed = { 9, 23 }, -- of the ball with no power and with full
	rise = math.pi / 6, -- the barrel's angle
	turn = 0.65, -- the furthest it turns to a side
	gravity = 14,
	calm = 0.25, -- balls without wind
	wind = 3.2, -- the hardest it blows
	ring = 0.7, -- the gold ring's radius
	ringValue = 0.25, -- what going through it adds to the toy's worth
	-- what the player's dice do before the first ball (Economy.Drift, deck "cannon")
	gust = 1.1, -- added to every ball's wind, for each gust
	fuse = 0.85, -- a Short Fuse makes `charge` this much of what it was
	bigger = 0.15, -- a Big Ball adds this to `reach`
	slower = 0.8, -- Slow Shelves make the toys this much of their speed
	most = { charge = 0.5, reach = 1.2, slow = 0.4, balls = 6 }, -- as far as any number of dice can push each
}

-- permanent extra on every sale, earned the first time each toy is won. Duplicates add nothing.
Economy.ToyBonus = {
	Common = 0.005,
	Uncommon = 0.005,
	Rare = 0.01,
	Epic = 0.01,
	Legendary = 0.01,
	Mythic = 0.0125,
	Divine = 0.015,
	Astral = 0.02,
	Primal = 0.025,
	Abyssal = 0.03,
	Eternal = 0.03,
	Paradox = 0.03,
	Infinite = 0.03,
	Cosmic = 0.03,
	Singularity = 0.03,
}

-- How hard each voxel kind is to break (the toy's "type"), beside plastic. A toy's breaking power
-- is its rarity's health x this averaged over its voxels x trait x size (shared/Breaking).
Economy.Materials = { Plastic = 1, Trim = 1, Metal = 1.8, Rubber = 1.4, Neon = 0.85, Glass = 0.6 }

-- What a prize can roll on top of its rarity: at most one trait and one size, two separate rolls.
-- oneIn = one toy in this many has it, value = multiplier on the toy's parts. Looks are in Traits.luau.
Economy.Traits = {
	-- winter only (Winter.enabled), on top of the usual traits and never from a sure trait
	snowcapped = { oneIn = 30, value = 1.3, health = 1.05 },
	wooden = { oneIn = 65, value = 1.4, health = 1.05 },
	poisonous = { oneIn = 80, value = 1.5, health = 1.1 },
	zombified = { oneIn = 95, value = 1.6, health = 1.15 },
	rusty = { oneIn = 100, value = 1.7, health = 1.15 },
	frozen = { oneIn = 115, value = 1.8, health = 1.2 },
	candied = { oneIn = 135, value = 2, health = 1.2 },
	fiery = { oneIn = 160, value = 2.3, health = 1.3 },
	inked = { oneIn = 190, value = 2.5, health = 1.35 },
	electric = { oneIn = 215, value = 2.75, health = 1.4 },
	shadow = { oneIn = 300, value = 3.25, health = 1.5 },
	chrome = { oneIn = 350, value = 4, health = 1.55 },
	golden = { oneIn = 400, value = 5, health = 1.6 },
	emerald = { oneIn = 600, value = 6, health = 1.8 },
	ruby = { oneIn = 800, value = 7.5, health = 1.9 },
	diamond = { oneIn = 1100, value = 9, health = 2 },
	glitched = { oneIn = 1500, value = 11, health = 2.1 },
	rainbow = { oneIn = 2000, value = 13, health = 2.25 },
	aurora = { oneIn = 3000, value = 17, health = 2.4 },
	galaxy = { oneIn = 4000, value = 22, health = 2.5 },
	celestial = { oneIn = 8000, value = 35, health = 2.75 },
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
		Common = { 1000, 4000 },
		Uncommon = { 3000, 12000 },
		Rare = { 15000, 50000 },
		Epic = { 40000, 130000 },
		Legendary = { 100000, 350000 },
		Mythic = { 300000, 1000000 },
		Divine = { 700000, 2500000 },
		Astral = { 500000, 1500000 },
		Primal = { 1200000, 3750000 },
		Abyssal = { 3000000, 9000000 },
		Eternal = { 8000000, 25000000 },
		Paradox = { 20000000, 60000000 },
		Infinite = { 50000000, 150000000 },
		Cosmic = { 130000000, 400000000 },
		Singularity = { 330000000, 1000000000 },
	},
	tools = { 17000, 170000 },
	machines = { 3500, 17000 },
}

-- Charms (Charms.luau): how many Cores hold one, the coins a full row pays once (about 6 minutes of its
-- rarity's income), and what finding one pays on the spot (about one). Their powers are in Charms.luau.
Economy.Charms = {
	chance = 1 / 8,
	coins = {
		Common = 30000,
		Uncommon = 90000,
		Rare = 300000,
		Epic = 1000000,
		Legendary = 3600000,
		Mythic = 12000000,
		Divine = 42000000,
	},
	find = {
		Common = 5000,
		Uncommon = 15000,
		Rare = 50000,
		Epic = 170000,
		Legendary = 600000,
		Mythic = 2000000,
		Divine = 7000000,
	},
}

-- What a player on each rarity typically earns in a minute by hand, Common to Divine, traits and sizes
-- counted, without boosts or workers (design/economy_sim.py prints it). Upgrade prices are written as
-- { rarity, minutes } of this, and so are rewards, workers' pay and coin deals. It is a fixed table and
-- not the player's own income, so idling or hoarding never changes a price.
Economy.Income = { 5000, 15000, 50000, 170000, 600000, 2000000, 7000000 }

function Economy.price(tier: number, minutes: number): number
	local coins = Economy.Income[tier] * minutes
	-- two leading digits, so prices stay easy to read
	local step = math.max(5, 10 ^ (math.floor(math.log10(coins)) - 1))
	return math.floor(coins / step + 0.5) * step
end

-- What the buttons that build the Arcade cost, by id (shared/Builds): cheap. The first thirteen together
-- cost about three toys, so the first better claw machine still comes at two minutes (design/economy_sim.py). The Toy Cannon's is Economy.Cannon.build; the golden arch is a VIP's, free.
Economy.Builds = {
	claw = 500, -- what a new player starts with
	rail = 200,
	bench = 250,
	shelves = 300,
	bags = 300,
	drop = 500,
	plants = 300,
	chute = 600,
	zone1 = 400,
	buyer = 500,
	zone2 = 1500,
	charms = 1000,
	art = 1000,
	keepers = 2000,
	zone3 = Economy.price(4, 0.2),
	trim = Economy.price(4, 0.15),
	zone4 = Economy.price(5, 0.2),
	rebirth = Economy.price(7, 0.25),
	blueprint = Economy.price(5, 0.2),
} :: { [string]: number }

-- The Arcade's looks (shared/ArcadeStages): what a part costs to reach stage 2, 3, 4 and 5, the same for every
-- part, and what each step adds. All eleven together cost about 260 million: the long goal after the machines.
Economy.Arcade = {
	cost = { Economy.price(4, 3), Economy.price(5, 6), Economy.price(6, 15), Economy.price(7, 25) } :: { number },
	gives = { sales = 0.01, damage = 0.025, gear = 0.025, toys = 0.02, crew = 0.025 } :: { [string]: number },
}

-- Keepers: toys bought once for coins, which rebuild after every smash (shared/Keepers). One stands on the pad
-- at a time, only while no won toy is waiting. It is as tough as a plain toy of the newest rarity and pays
-- `share` of one, with no Core bonus: winning toys must always pay more.
Economy.Keepers = {
	share = 0.25,
	rebuild = 60, -- seconds from the smash until it stands again
	cost = {
		pinata_pal = Economy.price(3, 10),
		bop_bear = Economy.price(4, 7),
		gumball_golem = Economy.price(5, 5.6),
		jester_box = Economy.price(6, 7.3),
	} :: { [string]: number },
}

-- Every weapon has its own level, 0 to 20. Damage is this x the tool's power (Tools.luau).
-- Four levels make a tier (Tiers.luau).
Economy.Weapon = {
	price = {
		{ 1, 0.2 },
		{ 1, 0.3 },
		{ 1, 0.4 },
		{ 1, 0.5 },
		{ 1, 0.6 },
		{ 1, 1.8 },
		{ 1, 4 },
		{ 2, 3 },
		{ 3, 2 },
		{ 3, 4.4 },
		{ 4, 2.94 },
		{ 5, 1.67 },
		{ 5, 3.67 },
		{ 6, 2.1 },
		{ 6, 4 },
		{ 7, 2.14 },
		{ 7, 5 },
		{ 7, 7.86 },
		{ 7, 12.14 },
		{ 7, 17.14 },
	},
	damage = {
		10,
		14,
		21,
		30,
		44,
		64,
		93,
		135,
		195,
		283,
		411,
		596,
		864,
		1253,
		1816,
		2633,
		3818,
		4770,
		5960,
		7450,
		9310,
	},
	-- levels your best weapon already has cost this share on the others, so trying a new one is cheap
	catchUp = 0.25,
	-- each tier adds one of these, by the kind of weapon
	bigHit = 0.05, -- chance that a hit counts double, for weapons that never recharge
	recharge = 0.06, -- share taken off the recharge time, for those that do
}

-- Everything in GEAR, in the order it is listed. Tiers are a fifth of the levels each.
Economy.GearOrder = { "bag", "buyer", "magnet", "core", "frenzy" }
Economy.Upgrades = {
	-- 17 bags: each holds about 1.4 times the last and costs about 2 times as much, up to 14 million (Nate: further apart)
	bag = {
		price = {
			{ 1, 0.4 },
			{ 1, 1 },
			{ 1, 2.4 },
			{ 1, 5 },
			{ 2, 3.33 },
			{ 3, 2 },
			{ 3, 4 },
			{ 4, 2.35 },
			{ 4, 4.71 },
			{ 5, 2.5 },
			{ 5, 5 },
			{ 6, 3 },
			{ 7, 1.71 },
			{ 7, 4.29 },
			{ 7, 10 },
			{ 7, 20 },
		},
		-- a whole toy of the rarity you are on fits in the bag you have by then (see ToyTiers voxels). Never lower one:
		-- a save only knows how many bags were bought
		capacity = {
			450,
			650,
			900,
			1250,
			1750,
			2400,
			3300,
			4500,
			6200,
			8500,
			11500,
			16000,
			22000,
			30000,
			42000,
			58000,
			80000,
		},
	},
	buyer = {
		price = {
			{ 1, 0.5 },
			{ 1, 1.2 },
			{ 1, 3 },
			{ 2, 2 },
			{ 2, 4 },
			{ 3, 2.4 },
			{ 3, 5 },
			{ 4, 3.53 },
			{ 5, 2 },
			{ 5, 4.17 },
			{ 6, 2.5 },
			{ 6, 4 },
			{ 7, 2.14 },
			{ 7, 3.57 },
			{ 7, 5.71 },
		},
		sellMultiplier = { 1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8, 1.9, 2.0, 2.1, 2.2, 2.3, 2.4, 2.5 },
	},
	magnet = {
		price = {
			{ 1, 0.6 },
			{ 1, 1.2 },
			{ 1, 2 },
			{ 2, 2.67 },
			{ 3, 2.4 },
			{ 4, 2.06 },
			{ 5, 1.5 },
			{ 5, 3.67 },
			{ 6, 3 },
			{ 7, 2 },
		},
		pull = { 1, 1.2, 1.35, 1.5, 1.6, 1.7, 1.8, 1.9, 2, 2.1, 2.2 }, -- times how far the bag reaches for loose parts
	},
	core = {
		price = {
			{ 1, 2 },
			{ 1, 5 },
			{ 2, 4 },
			{ 3, 2.8 },
			{ 4, 1.76 },
			{ 4, 4.12 },
			{ 5, 2.5 },
			{ 6, 1.6 },
			{ 6, 3.5 },
			{ 7, 2.14 },
		},
		coreValue = { 1, 1.05, 1.1, 1.15, 1.2, 1.25, 1.3, 1.35, 1.4, 1.45, 1.5 }, -- times what a Core sells for
	},
	frenzy = {
		price = {
			{ 1, 2 },
			{ 1, 5 },
			{ 2, 4 },
			{ 3, 2.8 },
			{ 4, 1.76 },
			{ 4, 4.12 },
			{ 5, 2.5 },
			{ 6, 1.6 },
			{ 6, 3.5 },
			{ 7, 2.14 },
		},
		seconds = { 6, 6.4, 6.8, 7.2, 7.6, 8, 8.4, 8.8, 9.2, 9.6, 10 }, -- how long a frenzy lasts
	},
}
-- Bags that are not bought with coins (Bags.Special): how much they hold, times the biggest bag bought. The one
-- that never fills has a number here because sums need one.
Economy.SpecialBags = { vip = 1.25, prism = 1.15, endless = 1e9 }
local function costs(list: { { number } }): { number }
	local out = {}
	for i, at in list do
		out[i] = Economy.price(at[1], at[2])
	end
	return out
end
for _, upgrade in Economy.Upgrades :: any do
	upgrade.cost = costs(upgrade.price) -- price of level 1, 2, ...
end
(Economy.Weapon :: any).cost = costs(Economy.Weapon.price)

-- what levels 2 to 10 of a worker cost, times Workers.weight below
Economy.WorkerPrice =
	{ { 2, 0.7 }, { 3, 0.4 }, { 3, 1 }, { 4, 0.5 }, { 4, 1.1 }, { 5, 1 }, { 6, 1 }, { 7, 0.7 }, { 7, 1.5 } }

-- Rolling for workers at the Worker Chute (shared/WorkerRoll) and keeping them (shared/Workers).
-- Worker tickets only come from playing: never sold and never swapped for coins, and every ride brings
-- a worker. The same rule as Toy Drop's capsules, for the same reason.
Economy.Workers = {
	start = 2, -- tickets of a new save
	max = 99,
	-- chance of a ticket from a Core the player breaks, Common to Divine, and from a worker's own toy
	core = { 0.1, 0.12, 0.14, 0.16, 0.18, 0.2, 0.24 },
	toy = 0.02,
	dry = 10, -- the tenth Core in a row without one is sure to have it
	weight = { 0.6, 0.8, 1, 1.3, 1.7, 2.2, 3 }, -- of a level's price, by rarity
	farewell = { 2000, 7000, 25000, 90000, 280000, 850000, 3200000 }, -- coins for letting one go, before its levels
	room = { 20, 25, 30, 40, 50, 60 }, -- workers a player can keep
	roomCost = {
		Economy.price(2, 1),
		Economy.price(3, 1.5),
		Economy.price(4, 2),
		Economy.price(5, 3),
		Economy.price(7, 2),
	},
	roll = {
		floors = 6,
		up = { 0.16, 0.17, 0.17, 0.15, 0.12, 0.1 }, -- chance of a rarer door on each floor, by the rarity so far
		-- the other doors share the rest: a star, a trait, or else a level
		star = 0.35,
		spark = 0.1,
		gust = 0.3, -- how far wind blows, as a share of the row
		sure = 10, -- the tenth ride in a row below this rarity reaches it
		sureRarity = 3,
		-- up = times the chance of a rarer door, times = how often the door counts
		events = {
			{ id = "calm", name = "Calm", about = "Straight down", chance = 0.42, icon = "check" },
			{
				id = "wind_left",
				name = "Wind",
				about = "Blown to the left",
				chance = 0.13,
				icon = "drop_wind_left",
				wind = -1,
			},
			{
				id = "wind_right",
				name = "Wind",
				about = "Blown to the right",
				chance = 0.13,
				icon = "drop_wind_right",
				wind = 1,
			},
			{ id = "shift", name = "Shift", about = "The doors slide over", chance = 0.12, icon = "drop_cups_right" },
			{
				id = "gold",
				name = "Gold floor",
				about = "Twice the chance to go up",
				chance = 0.12,
				icon = "star",
				up = 2,
			},
			{
				id = "twin",
				name = "Twin floor",
				about = "This door counts twice",
				chance = 0.08,
				icon = "double",
				times = 2,
			},
		} :: {
			{
				id: string,
				name: string,
				about: string,
				chance: number,
				icon: string,
				wind: number?,
				up: number?,
				times: number?,
			}
		},
	},
}

-- bigger rooms (sizes are in MapLayout.json roomLevels): price of level 1, 2, 3.
-- Switched off for now (Nate 2026-12-22): every room is the level 0 size and nothing offers a
-- bigger one. Saved levels are kept, so `open = true` brings them all back.
Economy.RoomExpansions = { open = false, cost = { 6000, 60000, 450000 } }

Economy.Qte = {
	aimTime = 20, -- the claw drops by itself after this
	freshToys = 2, -- plain toys swapped for new ones after a win, besides the one won
	-- How centred the claw comes down on the toy is the grade: studs from the toy's centre, for the first
	-- machine. Each of its steps up reaches a little further, evenly, up to `wide` times that at Divine III
	-- (Claw.reachOf). The claw always keeps what it touches, so the lowest grade is still a win.
	aimPerfect = 0.32,
	aimGood = 0.7,
	wide = 1.87,
	points = { Perfect = 2, Good = 1, Miss = 0 },
	-- share of the points needed, and the multiplier on part value
	grades = {
		{ name = "Mint", minShare = 1, multiplier = 1.25 },
		{ name = "Clean", minShare = 0.5, multiplier = 1.1 },
		{ name = "Win", minShare = 0, multiplier = 1 },
	},
}

-- The light that chooses the claw's toy (Claw.call): the share the called toy gets, with the first dice and with the
-- best ones; every other toy shares the rest alike. A toy above the machine's rarity gets less of either.
Economy.Call = { first = 0.4, best = 0.6, rare = 0.75, stray = 0.5 }

-- The dice rolled between the pick and the grab (shared/Drift). Every die in a set is of the same kind.
Economy.Drift = {
	start = 3, -- dice a new player rolls; `slots` buys the others, one at a time
	step = 2.2, -- studs an arrow or a pull moves the claw: one toy
	goldValue = 0.15, -- a gold face adds this to the toy's worth
	sweetValue = 0.5, -- a Sweet Deal adds this
	chipValue = 0.1, -- a chipped die takes this off, never below `floor` of the worth
	floor = 0.5,
	divineValue = 3, -- a DIVINE ROLL also multiplies the worth by this; so does a roll for a rarity the toy already has
	cap = 1000, -- the most one play can multiply a toy by
	favor = 10, -- times as likely a kind's own trait is, against the others, when a die enchants
	-- Luck runs from 0 (first kind) to 1 (last kind): the best kind owned is all there is to it.
	-- chances of one die at luck 0 and at luck 1. What is left over is a hold.
	bad = { 0.44, 0.12 },
	star = 0.12, -- the same at any luck
	pull = { 0.04, 0.2 },
	gold = { 0.15, 0.2 },
	-- What the bad, gold and pull rolls are at each machine: the same dice, in that machine's own way. A list
	-- shares its chance out.
	decks = {
		-- the claw's dice only add: which toy comes up is the light's business (Economy.Call). `ups` is how much more
		-- often the everyday power-ups come than elsewhere, at luck 0 and at luck 1: it pays back what a freer light costs
		claw = { bad = {}, gold = { { "gold", 2 } }, pull = {}, ups = { 5, 1.2 } },
		drop = {
			bad = { { "gust_left", 0.3 }, { "gust_right", 0.3 }, { "shift", 0.4 } },
			gold = { { "pegs", 1 } },
			pull = { { "nudge", 1 } },
		},
		cannon = {
			bad = { { "gust_left", 0.35 }, { "gust_right", 0.35 }, { "fuse", 0.3 } },
			gold = { { "bigball", 1 } },
			pull = { { "slow", 0.5 }, { "extra", 0.5 } },
		},
	} :: { [string]: { [string]: { { any } } } },
	ups = { "sweet", "grow", "enchant", "rankup" }, -- what `ups` of a machine's deck counts for
	-- the rare rolls, one in so many dice at luck 0 and at luck 1, least rare first
	rare = {
		{ id = "sweet", from = 40, to = 16 },
		{ id = "grow", from = 150, to = 60 },
		{ id = "enchant", from = 400, to = 120 },
		{ id = "rankup", from = 3000, to = 400 },
		{ id = "jackpot", from = 20000, to = 1000 },
		{ id = "mythic", from = 100000, to = 2400 },
		{ id = "bigbang", from = 400000, to = 4000 },
		{ id = "vault", from = 1500000, to = 6000 },
		{ id = "divine", from = 3000000, to = 7000 },
	},
	-- what each kind costs, and each die past the first ones
	price = { { 1, 0 }, { 1, 1.6 }, { 2, 2.67 }, { 3, 3 }, { 4, 2.94 }, { 5, 2.5 }, { 6, 2.25 }, { 7, 2.14 }, { 7, 5 } },
	slotPrice = { { 1, 5 }, { 3, 4 }, { 5, 3.33 }, { 7, 2.14 } },
	cost = {} :: { number },
	slots = {} :: { number },
	-- a save from before kinds existed gets the kind and the number of dice it was already rolling
	legacy = { dice = 5, kinds = { 1, 3, 5, 7 } }, -- by five claw levels
}
for i, at in Economy.Drift.price do
	Economy.Drift.cost[i] = if at[2] == 0 then 0 else Economy.price(at[1], at[2])
end
for i, at in Economy.Drift.slotPrice do
	Economy.Drift.slots[i] = Economy.price(at[1], at[2])
end

-- one swing removes damage * voxels / health voxels (before merging leftovers)
Economy.Smash = { swingInterval = 0.55 }

return Economy
