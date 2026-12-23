--!strict
-- Workers a player owns: the kinds, their rarities and traits, what each one is good at, levels, the
-- crew that works and the room for the rest. Pure. How one is rolled: shared/WorkerRoll. What they do:
-- shared/WorkerJobs and server/Crew.
--
-- data.workers = { [uid] = Record } holds everyone; data.crew = { uid, ... } lists who is at work.

local Economy = require(script.Parent.Economy)
local Tiers = require(script.Parent.Tiers)

local Workers = {}

export type Record = {
	kind: string,
	name: string,
	level: number,
	stars: number, -- 1 to 5: how good this one is among its kind
	trait: string?,
	look: number, -- picks the outfit (WorkerLooks)
	job: string?, -- WorkerJobs
	weapon: string?, -- a tool id; the player cannot use it meanwhile
	locked: boolean?, -- kept safe from LET GO
}

-- plain multipliers, where 1 is an ordinary worker
export type Stats = {
	speed: number, -- walking
	swing: number, -- hits in a second
	power: number, -- what a hit breaks
	reach: number, -- how far parts are picked up from
	spin: number, -- how fast it plays a machine
	luck: number, -- extra pay and tickets
	pay: number, -- coins
}

export type Kind = {
	id: string,
	name: string,
	rarity: number, -- 1 Common to 7 Divine, as Economy.ToyTiers
	about: string,
	favorite: string, -- the job it is paid more for
	icon: string,
	good: { [string]: number }, -- stats of this kind that are not 1
}

export type Trait = {
	id: string,
	name: string,
	about: string,
	weight: number,
	color: { number },
	adds: { [string]: number }, -- share on top of a stat; `all` is every stat
}

Workers.MaxLevel = 10
Workers.MaxStars = 5
Workers.Slots = 4 -- how many work at once
Workers.Favorite = 1.25 -- times the pay in the job a kind likes best
Workers.StatOrder = { "power", "swing", "speed", "reach", "spin", "luck", "pay" }
Workers.StatInfo = {
	power = { name = "Power", icon = "power", about = "How much one hit breaks" },
	swing = { name = "Swing speed", icon = "hammer", about = "How often it hits" },
	speed = { name = "Walk speed", icon = "speed", about = "How fast it gets around" },
	reach = { name = "Pickup range", icon = "magnet", about = "How far away it picks up parts" },
	spin = { name = "Machine speed", icon = "claw", about = "How fast it plays your machines" },
	luck = { name = "Luck", icon = "luck", about = "Extra pay and tickets, more often" },
	pay = { name = "Pay", icon = "coins", about = "Coins it brings in" },
} :: { [string]: { name: string, icon: string, about: string } }

-- what a worker can be put on; doing it is server/Crew
Workers.Jobs = {
	{ id = "smash", name = "Smash", icon = "hammer", about = "Smashes toys of its own in a small smash zone" },
	{ id = "pad", name = "Help you", icon = "friends", about = "Fights beside you on the big smash pad" },
	{ id = "collect", name = "Collect", icon = "bag", about = "Picks up loose parts and sells them" },
	{ id = "claw", name = "Claw", icon = "claw", about = "Plays the claw machine with your tickets" },
	{ id = "drop", name = "Toy Drop", icon = "capsule", about = "Plays Toy Drop with your capsules" },
	{ id = "cannon", name = "Toy Cannon", icon = "fuse", about = "Fires the Toy Cannon with your fuses" },
} :: { { id: string, name: string, icon: string, about: string } }

Workers.List = {
	{ id = "sweeper", name = "Sweeper", rarity = 1, about = "Never met a mess they didn't like", favorite = "collect", icon = "bag", good = { reach = 1.3 } },
	{ id = "intern", name = "Intern", rarity = 1, about = "Runs everywhere, coffee in hand", favorite = "claw", icon = "speed", good = { speed = 1.3 } },
	{ id = "popcorn", name = "Popcorn Seller", rarity = 1, about = "Finds coins under every seat", favorite = "smash", icon = "coin", good = { luck = 1.3 } },

	{ id = "cashier", name = "Cashier", rarity = 2, about = "Counts every coin twice", favorite = "collect", icon = "coins", good = { pay = 1.2 } },
	{ id = "basher", name = "Basher", rarity = 2, about = "Hits first, reads the manual later", favorite = "smash", icon = "hammer", good = { power = 1.35 } },
	{ id = "skater", name = "Skater", rarity = 2, about = "Too fast for the wet floor sign", favorite = "collect", icon = "speed", good = { speed = 1.6, power = 0.9 } },

	{ id = "stocker", name = "Stocker", rarity = 3, about = "Knows every button on every machine", favorite = "claw", icon = "claw", good = { spin = 1.45 } },
	{ id = "mechanic", name = "Mechanic", rarity = 3, about = "Takes things apart, very quickly", favorite = "smash", icon = "gear", good = { swing = 1.4 } },
	{ id = "chef", name = "Burger Chef", rarity = 3, about = "Flips toys like patties", favorite = "pad", icon = "treat", good = { power = 1.25, luck = 1.25 } },

	{ id = "boxer", name = "Boxer", rarity = 4, about = "Two fists, no toy left standing", favorite = "pad", icon = "fists", good = { swing = 1.3, power = 1.3 } },
	{ id = "magnet", name = "Magnet Kid", rarity = 4, about = "Parts just follow them around", favorite = "collect", icon = "magnet", good = { reach = 2 } },
	{ id = "dj", name = "Arcade DJ", rarity = 4, about = "Plays machines like records", favorite = "drop", icon = "music", good = { spin = 1.7 } },

	{ id = "knight", name = "Knight", rarity = 5, about = "Sworn to smash with honor", favorite = "pad", icon = "trophy", good = { power = 1.7, speed = 0.85 } },
	{ id = "ninja", name = "Ninja", rarity = 5, about = "The toy broke before anyone saw it", favorite = "smash", icon = "nunchucks", good = { swing = 1.45, speed = 1.5 } },
	{ id = "pirate", name = "Pirate", rarity = 5, about = "Loads the cannon, keeps the treasure", favorite = "cannon", icon = "coin_bag", good = { spin = 1.4, pay = 1.3 } },

	{ id = "wizard", name = "Wizard", rarity = 6, about = "Luck is just magic with paperwork", favorite = "drop", icon = "luck", good = { luck = 1.9, spin = 1.4 } },
	{ id = "astronaut", name = "Astronaut", rarity = 6, about = "Pulls parts in from orbit", favorite = "collect", icon = "rocket", good = { reach = 2.2, speed = 1.4 } },
	{ id = "robot", name = "Robot", rarity = 6, about = "Built for one thing. It is smashing", favorite = "smash", icon = "core", good = { power = 1.5, swing = 1.4 } },

	{ id = "king", name = "Arcade King", rarity = 7, about = "Owns the place, still works weekends", favorite = "pad", icon = "trophy", good = { pay = 1.6, power = 1.5 } },
	{ id = "captain", name = "Star Captain", rarity = 7, about = "Every shot lands. Every single one", favorite = "cannon", icon = "star", good = { spin = 1.8, luck = 1.7 } },
	{ id = "dragon", name = "Dragon Tamer", rarity = 7, about = "The dragon is on a break. They are not", favorite = "smash", icon = "trait_fiery", good = { power = 1.9, swing = 1.35 } },
} :: { Kind }

Workers.Traits = {
	{ id = "zoomy", name = "Zoomy", about = "Walks 60% faster", weight = 22, color = { 96, 226, 255 }, adds = { speed = 0.6 } },
	{ id = "buff", name = "Buff", about = "Hits 50% harder", weight = 18, color = { 255, 122, 74 }, adds = { power = 0.5 } },
	{ id = "magnetic", name = "Magnetic", about = "Picks parts up from 80% further", weight = 18, color = { 255, 84, 116 }, adds = { reach = 0.8 } },
	{ id = "dizzy", name = "Dizzy", about = "Plays machines 60% faster", weight = 14, color = { 206, 132, 255 }, adds = { spin = 0.6 } },
	{ id = "lucky", name = "Lucky", about = "Twice the luck", weight = 10, color = { 118, 255, 116 }, adds = { luck = 1 } },
	{ id = "fiery", name = "Fiery", about = "Hits 40% harder and 25% faster", weight = 7, color = { 255, 140, 40 }, adds = { power = 0.4, swing = 0.25 } },
	{ id = "frosty", name = "Frosty", about = "Cool head: 40% more pay", weight = 7, color = { 170, 232, 255 }, adds = { pay = 0.4 } },
	{ id = "electric", name = "Electric", about = "Hits 60% faster", weight = 5, color = { 255, 236, 92 }, adds = { swing = 0.6 } },
	{ id = "ghostly", name = "Ghostly", about = "Walks and reaches 70% further", weight = 4, color = { 206, 214, 255 }, adds = { speed = 0.7, reach = 0.7 } },
	{ id = "golden", name = "Golden", about = "Double pay", weight = 2.5, color = { 255, 206, 56 }, adds = { pay = 1 } },
	{ id = "rainbow", name = "Rainbow", about = "Everything 40% better", weight = 1.2, color = { 255, 120, 220 }, adds = { all = 0.4 } },
	{ id = "cosmic", name = "Cosmic", about = "Everything 80% better", weight = 0.5, color = { 150, 96, 255 }, adds = { all = 0.8 } },
} :: { Trait }

-- given to a new worker at random; the player tells them apart by it
Workers.Names = string.split("Ada Ash Bean Biscuit Bolt Bram Button Cleo Clover Coco Cricket Dash Dax Dill Echo Ember Fern Fig Finn Fizz "
	.. "Gizmo Hazel Hopper Iggy Indigo Ivy Jax Jinx Juno Kiki Koa Lark Lux Mabel Mango Maple Milo Mochi Moss Nico Nori Nova Olive Onyx "
	.. "Otis Pax Pepper Pickle Pixel Poppy Quill Remy Rocket Roux Rue Sage Scout Skip Sprout Sunny Taffy Tango Teddy Tofu Toby Uma "
	.. "Vex Waffles Willow Wren Yuki Zane Ziggy Zola", " ")

local kinds: { [string]: Kind } = {}
Workers.ByRarity = {} :: { { Kind } }
for _, kind in Workers.List do
	kinds[kind.id] = kind
	local same = Workers.ByRarity[kind.rarity] or {}
	table.insert(same, kind)
	Workers.ByRarity[kind.rarity] = same
end
local traits: { [string]: Trait } = {}
for _, trait in Workers.Traits do
	traits[trait.id] = trait
end

function Workers.kind(id: any): Kind?
	return kinds[id]
end

function Workers.trait(id: any): Trait?
	return traits[id]
end

function Workers.rarityName(kind: Kind): string
	return Economy.ToyTiers[kind.rarity].rarity
end

-- what a worker can do ------------------------------------------------------------------------

-- the big stats grow with all of rarity, level and stars; the rest by a root of it, or a Divine worker
-- would be a blur
local BULK = { 1, 1.2, 1.45, 1.8, 2.3, 3, 4 }
local GENTLE = 0.35
local BIG = { power = true, pay = true }

local function statsOf(kind: Kind, level: number, stars: number, trait: Trait?): Stats
	local bulk = BULK[kind.rarity] * (1 + 0.08 * (level - 1))
	local out: { [string]: number } = {}
	for _, stat in Workers.StatOrder do
		local grown = if BIG[stat] then bulk else bulk ^ GENTLE
		local extra = if trait then (trait.adds[stat] or 0) + (trait.adds.all or 0) else 0
		out[stat] = grown * (kind.good[stat] or 1) * (1 + 0.06 * (stars - 1)) * (1 + extra)
	end
	return out :: any
end

function Workers.stats(record: Record): Stats
	local kind = kinds[record.kind] or Workers.List[1]
	return statsOf(kind, record.level, record.stars or 1, if record.trait then traits[record.trait] else nil)
end

-- the best any worker can have of a stat, for the length of a bar
local best: { [string]: number }? = nil
function Workers.best(stat: string): number
	local found = best
	if not found then
		found = {}
		for _, kind in Workers.List do
			for name, value in statsOf(kind, Workers.MaxLevel, Workers.MaxStars, traits.cosmic) :: any do
				found[name] = math.max(found[name] or 0, value)
			end
		end
		best = found
	end
	return (found :: { [string]: number })[stat]
end

-- one number to sort and compare by
function Workers.score(record: Record): number
	local product = 1
	for _, value in Workers.stats(record) :: any do
		product *= value
	end
	return math.floor(100 * product ^ (1 / #Workers.StatOrder) + 0.5)
end

-- who a player has ----------------------------------------------------------------------------

function Workers.get(data: any, uid: any): Record?
	return if type(uid) == "string" then data.workers[uid] else nil
end

function Workers.count(data: any): number
	local count = 0
	for _ in data.workers do
		count += 1
	end
	return count
end

-- how many a player has room for, those at work included
function Workers.room(data: any): number
	local sizes = Economy.Workers.room
	return sizes[math.clamp(data.workerRoom + 1, 1, #sizes)]
end

function Workers.full(data: any): boolean
	return Workers.count(data) >= Workers.room(data)
end

-- the ones at work, in their order
function Workers.crew(data: any): { { id: string, worker: Record } }
	local out = {}
	for _, uid in data.crew do
		-- a worker of a kind this build does not know stays saved, but cannot work
		if data.workers[uid] and kinds[data.workers[uid].kind] then
			table.insert(out, { id = uid, worker = data.workers[uid] })
		end
	end
	return out
end

function Workers.working(data: any, uid: string): boolean
	return table.find(data.crew, uid) ~= nil
end

-- everyone the player can see, the crew first, then the best
function Workers.sorted(data: any): { { id: string, worker: Record } }
	local out, rank, score = {}, {}, {}
	for uid, worker in data.workers do
		if kinds[worker.kind] then
			table.insert(out, { id = uid, worker = worker })
			rank[uid], score[uid] = table.find(data.crew, uid) or math.huge, Workers.score(worker)
		end
	end
	table.sort(out, function(a, b)
		if rank[a.id] ~= rank[b.id] then
			return rank[a.id] < rank[b.id]
		elseif score[a.id] ~= score[b.id] then
			return score[a.id] > score[b.id]
		end
		return a.id < b.id
	end)
	return out
end

-- Adds someone new and puts them to work when there is a free place. Returns the new id.
function Workers.add(data: any, record: Record): string
	data.workerNext += 1
	local uid = "w" .. data.workerNext
	data.workers[uid] = record
	if #data.crew < Workers.Slots then
		Workers.equip(data, uid)
	end
	return uid
end

function Workers.equip(data: any, uid: any): boolean
	local record = Workers.get(data, uid)
	if not record or not kinds[record.kind] or Workers.working(data, uid) or #data.crew >= Workers.Slots then
		return false
	end
	record.job = record.job or kinds[record.kind].favorite
	table.insert(data.crew, uid)
	return true
end

-- off work: the job and the weapon are free again
function Workers.unequip(data: any, uid: any): boolean
	local record = Workers.get(data, uid)
	local at = table.find(data.crew, uid)
	if not record or not at then
		return false
	end
	table.remove(data.crew, at)
	record.job, record.weapon = nil, nil
	return true
end

-- The best ones to work, with nobody losing a job or weapon who stays. Returns whether anyone changed.
function Workers.equipBest(data: any): boolean
	local all = Workers.sorted(data)
	local score = {}
	for _, entry in all do
		score[entry.id] = Workers.score(entry.worker)
	end
	table.sort(all, function(a, b)
		return if score[a.id] ~= score[b.id] then score[a.id] > score[b.id] else a.id < b.id
	end)
	local wanted, changed = {}, false
	for i = 1, math.min(Workers.Slots, #all) do
		wanted[all[i].id] = true
	end
	for _, uid in table.clone(data.crew) do
		if not wanted[uid] then
			changed = Workers.unequip(data, uid) or changed
		end
	end
	for i = 1, math.min(Workers.Slots, #all) do
		changed = Workers.equip(data, all[i].id) or changed
	end
	return changed
end

-- coins ---------------------------------------------------------------------------------------

-- price of the level after `level`, or nil at the top
function Workers.cost(kindId: string, level: number): number?
	local kind = kinds[kindId]
	local at = Economy.WorkerPrice[level]
	if not kind or not at or level >= Workers.MaxLevel then
		return nil
	end
	return Economy.price(at[1], at[2] * Economy.Workers.weight[kind.rarity])
end

function Workers.step(data: any, uid: string): any
	local record = data.workers[uid]
	return {
		level = record.level,
		max = Workers.MaxLevel,
		cost = function(level)
			return Workers.cost(record.kind, level)
		end,
		set = function(level)
			record.level = level
		end,
	}
end

function Workers.tier(record: Record): number
	return Tiers.of(record.level, Workers.MaxLevel)
end

-- what a player gets for letting one go: a thank you, and half of what its levels cost
function Workers.farewell(record: Record): number
	local kind = kinds[record.kind]
	if not kind then
		return 0
	end
	local total = Economy.Workers.farewell[kind.rarity]
	for level = 1, record.level - 1 do
		total += (Workers.cost(record.kind, level) or 0) / 2
	end
	return math.floor(total)
end

-- Lets one go. Returns the coins, or nil when it is locked, at work or not there.
function Workers.release(data: any, uid: any): number?
	local record = Workers.get(data, uid)
	if not record or record.locked or not kinds[record.kind] or Workers.working(data, uid) then
		return nil
	end
	data.workers[uid] = nil
	return Workers.farewell(record)
end

function Workers.roomCost(data: any): number?
	return Economy.Workers.roomCost[data.workerRoom + 1]
end

-- changes whenever anything a screen shows of the workers does
function Workers.sign(data: any): string
	local parts = { data.workerRoom, data.workerTickets, table.concat(data.crew, " ") }
	for _, entry in Workers.sorted(data) do
		local w = entry.worker
		table.insert(parts, `{entry.id}:{w.level}:{w.job or ""}:{w.weapon or ""}:{w.locked == true}`)
	end
	return table.concat(parts, "|")
end

-- saves ---------------------------------------------------------------------------------------

local function whole(value: any, low: number, high: number): number
	return if type(value) == "number" and value == value then math.clamp(math.floor(value), low, high) else low
end

-- the workers of a save, with anything broken put right. Kinds, traits, jobs and tools this build does
-- not know are kept.
function Workers.sanitize(saved: any): { [string]: Record }
	local out = {}
	if type(saved) == "table" then
		for uid, worker in saved do
			if type(uid) == "string" and type(worker) == "table" and type(worker.kind) == "string" then
				local record = table.clone(worker)
				local function text(key: string)
					record[key] = if type(worker[key]) == "string" then worker[key] else nil
				end
				text("trait")
				text("job")
				text("weapon")
				record.name = if type(worker.name) == "string" then worker.name else "Sunny"
				record.level = whole(worker.level, 1, Workers.MaxLevel)
				record.stars = whole(worker.stars, 1, Workers.MaxStars)
				record.look = whole(worker.look, 1, 1e6)
				record.locked = if worker.locked == true then true else nil
				out[uid] = record
			end
		end
	end
	return out
end

function Workers.sanitizeCrew(saved: any, workers: { [string]: Record }): { string }
	local out = {}
	if type(saved) == "table" then
		for _, uid in ipairs(saved) do
			if type(uid) == "string" and workers[uid] and not table.find(out, uid) and #out < Workers.Slots then
				table.insert(out, uid)
			end
		end
	end
	for uid, worker in workers do
		if not table.find(out, uid) then
			worker.job, worker.weapon = nil, nil
		end
	end
	return out
end

-- Version 1 saves had four hired workers, { sweeper = level, ... }. They stay, by name and level.
local VETERANS = { { "sweeper", "Dot" }, { "cashier", "Sol" }, { "basher", "Bo" }, { "stocker", "Kit" } }
function Workers.fromHired(hired: any): ({ [string]: any }, { string }, number)
	local workers, crew, count = {}, {}, 0
	for i, veteran in VETERANS do
		local level = if type(hired) == "table" then hired[veteran[1]] else nil
		if type(level) == "number" and level >= 1 then
			count += 1
			local uid = "w" .. count
			workers[uid] = { kind = veteran[1], name = veteran[2], level = level, stars = 3, look = i,
				job = (kinds[veteran[1]] :: Kind).favorite }
			table.insert(crew, uid)
		end
	end
	return workers, crew, count
end

return Workers
