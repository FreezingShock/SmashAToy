-- Smash tools: what each one costs and how it breaks a toy. Damage is power x what the
-- weapon's own level does (Economy.Weapon), and each weapon is levelled up by itself. Tools only change how fast a toy
-- breaks; what its parts sell for never changes.
--   interval  seconds before any tool can be used again
--   cooldown  seconds before this same tool can be used again
--   shape     weights for x, y, z distance: a bigger number makes the cut thinner that way
--   delay     seconds between using it and the hit (fuse or flight time)
--   cut       which voxels it takes (see Cuts.luau); left out means `shape` around the hit
--   bites     hits it keeps making on its own, biteGap seconds apart
--   bare      it is the player's own hands: in use while nothing is held
--   pull      pieces are tossed toward the player, along with those already on the floor
--   blast     it explodes, this big: a shockwave, and the pieces come off glowing

local Config = require(script.Parent.Config)

local Tools = {}

export type Tool = {
	id: string,
	name: string,
	about: string,
	cost: number,
	power: number,
	interval: number,
	cooldown: number,
	reach: number,
	shape: { number },
	pieces: number,
	fling: number,
	delay: number,
	kind: string, -- what it looks like: "swing", "throw", "rocket", "zap", "nuke", "shot", "drop", "disc", "chomp" or "void"
	shake: number,
	cut: string?,
	bare: boolean?, -- no weapon at all: used with the hands empty, and the upgrades are gloves
	bigHit: number?, -- its own chance of a double hit for each tier, over Economy.Weapon.bigHit
	bites: number?,
	biteGap: number?,
	pull: boolean?,
	blast: number?,
}

local ROUND = { 1, 1, 1 }

Tools.List = {
	-- what a player hits with when holding nothing; its tiers are gloves (Models/Gloves)
	{ id = "fists", name = "Fists", about = "Quick punches. Upgrade for gloves", cost = 0, power = 0.4, interval = 0.24,
		cooldown = 0, reach = 18, shape = ROUND, pieces = 5, fling = 1.1, delay = 0, kind = "swing", shake = 0.3,
		cut = "knuckles", bare = true, bigHit = 0.08 },
	{ id = "hammer", name = "Hammer", about = "Trusty and steady", cost = 0, power = 1, interval = 0.55,
		cooldown = 0, reach = 18, shape = ROUND, pieces = 10, fling = 1, delay = 0, kind = "swing", shake = 0.5 },
	{ id = "nunchucks", name = "Noodle Nunchucks", about = "Very fast little whacks", cost = 3000, power = 0.65,
		interval = 0.25, cooldown = 0, reach = 18, shape = ROUND, pieces = 5, fling = 0.8, delay = 0, kind = "swing",
		shake = 0.25, cut = "pair" },
	{ id = "bat", name = "Slugger Bat", about = "Wide hit that sends parts flying", cost = 12000, power = 3.6,
		interval = 0.9, cooldown = 0, reach = 18, shape = { 0.4, 2, 1 }, pieces = 12, fling = 1.8, delay = 0,
		kind = "swing", shake = 0.9 },
	{ id = "drill", name = "Pogo Driller", about = "Hold to bore right through", cost = 30000, power = 1,
		interval = 0.25, cooldown = 0, reach = 18, shape = ROUND, pieces = 4, fling = 0.9, delay = 0, kind = "swing",
		shake = 0.2, cut = "tunnel" },
	{ id = "saw", name = "Buzz Saw", about = "Hold to slice straight through", cost = 60000, power = 0.75,
		interval = 0.15, cooldown = 0, reach = 18, shape = { 12, 0.3, 0.6 }, pieces = 4, fling = 0.7, delay = 0,
		kind = "swing", shake = 0.15 },
	{ id = "blaster", name = "Marble Blaster", about = "Peppers the whole side with holes", cost = 150000, power = 7,
		interval = 0.7, cooldown = 0, reach = 32, shape = ROUND, pieces = 21, fling = 1.3, delay = 0.2, kind = "shot",
		shake = 0.7, cut = "scatter" },
	{ id = "dynamite", name = "Boom Bundle", about = "Toss it, wait, boom", cost = 300000, power = 9,
		interval = 0.5, cooldown = 6, reach = 32, shape = ROUND, pieces = 16, fling = 1.7, delay = 1.3, kind = "throw",
		shake = 1.4, blast = 0.8 },
	{ id = "anvil", name = "Jumbo Anvil", about = "Squashes it flat from above", cost = 600000, power = 12,
		interval = 0.5, cooldown = 6, reach = 32, shape = ROUND, pieces = 18, fling = 0.9, delay = 0.8, kind = "drop",
		shake = 2, cut = "crush" },
	{ id = "zapper", name = "Zap Rod", about = "Lightning drills from top to bottom", cost = 1200000, power = 14,
		interval = 0.5, cooldown = 5, reach = 32, shape = { 3, 0.08, 3 }, pieces = 12, fling = 1.2, delay = 0.35,
		kind = "zap", shake = 1 },
	{ id = "chompers", name = "Chatter Chompers", about = "Wind-up teeth that eat on their own", cost = 2000000,
		power = 2.1, interval = 0.5, cooldown = 7, reach = 32, shape = ROUND, pieces = 4, fling = 0.9, delay = 0.5,
		kind = "chomp", shake = 0.3, cut = "nibble", bites = 10, biteGap = 0.5 },
	{ id = "disc", name = "Slicer Disc", about = "Cuts it level and the top drops off", cost = 4000000, power = 10,
		interval = 0.65, cooldown = 0, reach = 32, shape = ROUND, pieces = 16, fling = 0.8, delay = 0.35, kind = "disc",
		shake = 0.8, cut = "layer" },
	{ id = "rocket", name = "Pocket Rocket", about = "Fast, far and loud", cost = 12000000, power = 35,
		interval = 0.5, cooldown = 10, reach = 40, shape = ROUND, pieces = 18, fling = 2, delay = 0.6, kind = "rocket",
		shake = 1.8, cut = "burrow", blast = 1 },
	{ id = "blackhole", name = "Pocket Black Hole", about = "Sucks parts out and tosses them to you", cost = 70000000,
		power = 55, interval = 0.5, cooldown = 15, reach = 32, shape = ROUND, pieces = 24, fling = 1, delay = 1.2,
		kind = "void", shake = 1.2, pull = true },
	{ id = "nuke", name = "Mini Nuke", about = "Flattens almost anything", cost = 150000000, power = 100,
		interval = 1, cooldown = 25, reach = 40, shape = ROUND, pieces = 30, fling = 2.4, delay = 2.5, kind = "nuke",
		shake = 3, blast = 2.4 },
} :: { Tool }

local byId: { [string]: Tool } = {}
for _, tool in Tools.List do
	byId[tool.id] = tool
end

-- true for weapons that fire, throw or drop something
function Tools.shoots(tool: Tool): boolean
	return tool.delay > 0
end

-- how close the toy has to be; `pointed` is when the player points right at it
function Tools.reach(tool: Tool, pointed: boolean?): number
	return if pointed and Tools.shoots(tool) then math.max(tool.reach, Config.Attack.Point) else tool.reach
end

-- seconds between uses with no toy to hit: each shot is nearly over before the next one starts
function Tools.freeGap(tool: Tool): number
	return if Tools.shoots(tool) then math.max(tool.interval, tool.delay + 0.6) else tool.interval
end

function Tools.get(id: any): Tool?
	return byId[id]
end

return Tools
