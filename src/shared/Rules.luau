--!strict
-- Pure game rules: saved data, money, upgrades and QTE judging. The server is the only writer.

local ArcadeStages = require(script.Parent.ArcadeStages)
local Bags = require(script.Parent.Bags)
local Builds = require(script.Parent.Builds)
local Config = require(script.Parent.Config)
local Economy = require(script.Parent.Economy)
local Prestige = require(script.Parent.Prestige)
local Settings = require(script.Parent.Settings)
local Tiers = require(script.Parent.Tiers)
local Pool = require(script.Parent.Pool)
local Workers = require(script.Parent.Workers)

local Rules = {}

-- The save format. How to add a field or a version: docs/guides/saves.md.
Rules.VERSION = 4
-- the most coins (and any other number) a save holds: the top of Miner's Haven's suffixes (shared/Numbers).
-- Past 2^53 a balance keeps about 16 figures, so what is tiny beside it no longer shows.
Rules.MOST = 1e303

-- MIGRATIONS[n] turns a version n save into a version n + 1 save, in place. Never edit or remove a
-- step once it is in the game. Add one only when a field is renamed, reshaped or changes meaning.
local MIGRATIONS: { [number]: (any) -> () } = {}
Rules.MIGRATIONS = MIGRATIONS

-- 1 to 2: the four hired workers, { id = level }, become workers of their own among any number
MIGRATIONS[1] = function(saved)
	saved.workers, saved.crew, saved.workerNext = Workers.fromHired(saved.workers)
	saved.resting = nil
end

-- 2 to 3: every price and payout in coins became ten times as large (2026-12-25), so what a save holds in
-- coins does too. Coins paid for with Robux keep their worth in minutes of play: a minute on each claw
-- machine pays this many times what it did (Economy.Income), which is more than ten
local PAID_GROWTH = { 36, 38, 35, 31, 38, 46, 42 }
MIGRATIONS[2] = function(saved)
	local paid = 0
	if type(saved.coins) == "number" and type(saved.paidCoins) == "number" then
		paid = math.clamp(saved.paidCoins, 0, math.max(0, saved.coins))
	end
	for _, key in { "coins", "earned", "run", "paidCoins", "bagValue", "bestPayout" } do
		if type(saved[key]) == "number" then
			saved[key] *= 10
		end
	end
	if paid > 0 then
		local tier = if type(saved.tier) == "number" then math.clamp(math.floor(saved.tier), 1, #PAID_GROWTH) else 1
		saved.paidCoins = paid * PAID_GROWTH[tier]
		saved.coins += paid * (PAID_GROWTH[tier] - 10)
	end
end

-- trait and size are ids from Traits.luau, nil for a plain toy
export type Pad = { id: string, mult: number, removed: number, trait: string?, size: string? }
-- who a gift is for: Roblox's receipt does not say, so it is written down before paying
export type Gifting = { to: number, name: string, paid: boolean }
-- unsmashed (or half-smashed) toys waiting in the inventory use the same record as the pad
Rules.StashMax = 12

export type Data = {
	version: number,
	coins: number,
	bagValue: number,
	bagVoxels: number,
	upgrades: { bag: number, buyer: number, magnet: number, core: number, frenzy: number },
	toolLevels: { [string]: number }, -- each owned weapon's own level, by tool id
	usual: { number },
	pinned: { [string]: boolean },
	diceKind: number, -- the best kind of dice owned (DiceKinds), and every kind before it
	diceWorn: number, -- the one rolled, 0 for the best
	diceCount: number, -- how many are rolled at once
	tier: number,
	clawStage: number, -- 1 to 3: how grand the claw machine of the newest rarity is
	grabs: number,
	won: { [string]: number },
	finds: { [string]: { [string]: number } }, -- toy id -> "trait:size" -> wins; plain wins are only in `won`
	pad: Pad?,
	stash: { Pad }, -- toys put away for later
	bag: number, -- which owned bag is worn; 0 means the biggest
	tools: { [string]: boolean }, -- unlocked tools besides the hammer
	starter: boolean, -- the free first toy has been given
	sold: boolean,
	instantSells: number, -- free Sell Instantly sales used (InstantSell)
	soldByHand: boolean, -- has sold with a press since those ran out; nothing reads it now
	crewOff: boolean, -- took every worker off, so joining leaves it that way
	tickets: number, -- free claw plays (Economy.Tickets)
	ticketClock: number, -- seconds in the game toward the next one
	capsules: number, -- plays of the Toy Drop machine (Economy.Drop)
	dropSmashed: number, -- toys smashed toward the next capsule
	dropTier: number, -- the Toy Drop machine's rarity, never past the claw's
	dropStage: number, -- and its stage, 1 to 3
	drops: number, -- capsules played
	fuses: number, -- plays of the Toy Cannon (Economy.Cannon)
	cannonTier: number, -- the Toy Cannon's rarity, 0 until it is built
	cannonStage: number, -- and its stage, 0 or 1 to 3
	cannons: number, -- fuses played
	bagCores: { [string]: number }, -- Cores being carried, by rarity
	expansion: number, -- how far the room has been expanded, from 0
	shelved: { [string]: Pad }, -- half-smashed toys this build does not have, by toy id
	seen: { [string]: boolean }, -- codex: machines the player has walked up to, by model id
	claimed: { [string]: boolean }, -- codex: set rewards already collected, by reward id
	workers: { [string]: Workers.Record }, -- everyone who works for the player, by their own id (Workers.luau)
	crew: { string }, -- the ones at work, at most Workers.Slots
	workerNext: number, -- the last id given out
	workerRoom: number, -- how often the room for workers was made bigger
	workerTickets: number, -- rides of the Worker Chute (Economy.Workers)
	workerDry: number, -- Cores broken since the last ticket
	workerRolls: number, -- rides taken
	workerSince: number, -- rides since one ended Rare or better
	lastSeen: number, -- when the player was last here, in os.time seconds; 0 before the first time
	seenVersion: string, -- the newest changelog version this player was told about (Welcome.luau)
	settings: { [string]: number }, -- the settings menu's choices, by id (Settings.luau)
	purchases: { [string]: number }, -- Robux products bought, by item id (Store.luau)
	boosts: { [string]: number }, -- seconds left of each boost, by boost id
	boostFull: { [string]: number }, -- what a full ring is for each: the time there was after the last top-up
	charges: { [string]: number }, -- bought things to use once, by Store.Charges id
	receipts: { string }, -- Roblox purchase ids already paid out, oldest first
	earned: number, -- coins ever earned by playing, never bought ones; the shop's deals grow with it
	gifted: { [string]: boolean }, -- passes other players gave them, by Store id
	gifting: { [string]: Gifting }, -- gifts being paid for right now, by item id
	rebirths: number, -- how often the player has started over (Prestige.luau)
	run: number, -- coins earned by playing since the last rebirth
	stars: number, -- to spend in the rebirth area
	tree: { [string]: boolean }, -- upgrades bought there, by id
	kept: { [string]: boolean }, -- weapons paid for with Robux: a rebirth never takes them
	offered: { [string]: boolean }, -- deals already shown on the whole screen once, by item id (client Deals)
	dry: { [string]: number },
	paidCoins: number, -- how many of `coins` were paid for with Robux; the others are spent first
	vault: { Pad }, -- toys too rare for this run's machine, until it can play for them again
	wins: number, -- toys won at the claw, for Make a Wish
	bestOdds: number, -- the rarest win so far, 1 in this (WinFacts.luau); 0 before the first
	bestPayout: number, -- and the most coins one was worth
	dry: { [string]: number }, -- wins towards a golden play, by machine
	playSeconds: number, -- in the game, all time
	rewardDay: number, -- the day the timed rewards below belong to (Rewards.luau)
	rewardClock: number, -- seconds in the game toward them
	rewardClaimed: { [string]: boolean }, -- the ones opened, by id
	dailyDay: number, -- the day the last of the seven daily chests was opened (Daily.luau)
	dailyStep: number, -- how many of the row are open, 0 to 7
	dailyRow: number, -- how many whole rows are behind the one on show
	dailyToys: { { id: string, trait: string? } }, -- their toys that are still owed: there was no place for them
	invitedBy: number, -- whose invite brought this player here the first time, 0 for nobody's
	inviteGift: boolean, -- this player's own gift for that has been paid
	invitePaid: boolean, -- and the one of whoever invited them
	friendsBrought: number, -- friends this player has been paid for
	stayGift: number, -- when the last free gift of the leaving offer was taken, in os.time seconds (Stay.luau)
	keepers: { [string]: boolean }, -- Keepers bought (Keepers.luau); a rebirth leaves them
	arcade: { [string]: number }, -- the stage of each part of the Arcade above 1 (ArcadeStages.luau)
	keeperOut: string, -- the one that stands on the pad, "" for none
	keeperClock: number, -- when it has rebuilt itself, in os.time seconds
	charms: { [string]: boolean }, -- the ones found, by id (Charms.luau); a rebirth keeps them
	gearBack: number, -- coins paid back for the claw gear that was taken out, until the player is told
	built: { [string]: boolean }, -- what the buttons have built, by id (Builds.luau); a rebirth keeps it
	funnel: { [string]: any }, -- how far down each analytics funnel (server/Funnels)
}

function Rules.newData(): Data
	local start = Economy.Start
	local upgrades = { bag = 0, buyer = 0, magnet = 0, core = 0, frenzy = 0 }
	local built: { [string]: boolean } = {}
	for _, id in start.built do
		built[id] = true
	end
	for key, level in start.upgrades do
		(upgrades :: any)[key] = level
	end
	return {
		version = Rules.VERSION,
		coins = start.coins,
		bagValue = 0,
		bagVoxels = 0,
		upgrades = upgrades,
		toolLevels = table.clone(start.weapons),
		diceKind = 1,
		diceWorn = 0,
		diceCount = Economy.Drift.start,
		tier = 1,
		clawStage = 1,
		grabs = 0,
		won = {},
		finds = {},
		pad = nil,
		stash = {},
		bag = 0,
		tools = {},
		usual = {}, -- how tough the last toys on the pad were (shared/Loadout)
		pinned = {}, -- weapons taken back onto the hotbar by hand, never put away again
		starter = false,
		sold = false, -- has sold parts at least once
		instantSells = 0,
		soldByHand = false,
		crewOff = false,
		tickets = Economy.Tickets.start,
		ticketClock = 0,
		capsules = Economy.Drop.start,
		dropSmashed = 0,
		dropTier = 1,
		dropStage = 1,
		drops = 0,
		fuses = Economy.Cannon.start,
		cannonTier = 0,
		cannonStage = 0,
		cannons = 0,
		bagCores = {},
		expansion = 0,
		shelved = {},
		seen = {},
		claimed = {},
		workers = {},
		crew = {},
		workerNext = 0,
		workerRoom = 0,
		workerTickets = Economy.Workers.start,
		workerDry = 0,
		workerRolls = 0,
		workerSince = 0,
		lastSeen = 0,
		seenVersion = "",
		settings = {},
		purchases = {},
		boosts = {},
		boostFull = {},
		charges = {},
		receipts = {},
		bestOdds = 0,
		bestPayout = 0,
		earned = 0,
		gifted = {},
		gifting = {},
		rebirths = 0,
		run = 0,
		stars = 0,
		tree = {},
		kept = {},
		offered = {},
		paidCoins = 0,
		vault = {},
		wins = 0,
		dry = {}, -- wins towards a golden play, by machine (shared/Pool)
		playSeconds = 0,
		rewardDay = 0,
		rewardClock = 0,
		rewardClaimed = {},
		dailyDay = 0,
		dailyStep = 0,
		dailyRow = 0,
		dailyToys = {},
		invitedBy = 0,
		inviteGift = false,
		invitePaid = false,
		friendsBrought = 0,
		stayGift = 0,
		keepers = {},
		arcade = {},
		keeperOut = "",
		keeperClock = 0,
		built = built,
		charms = {},
		gearBack = 0,
		funnel = {},
	}
end

-- a save nobody has played on yet: this is the player's first visit
function Rules.neverPlayed(data: Data): boolean
	return not data.starter and data.pad == nil and data.grabs == 0 and data.coins == Economy.Start.coins and data.bagVoxels == 0 and next(data.won) == nil
end

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for key, child in value do
		out[key] = copy(child)
	end
	return out
end

local function number(value: any, fallback: number): number
	if type(value) == "number" and value == value and value >= 0 then
		return math.min(value, Rules.MOST)
	end
	return fallback
end

local function whole(value: any, fallback: number): number
	return math.floor(number(value, fallback))
end

-- 3 to 4: the claw gear ("Dice polish") is gone. Every level bought comes back as the coins it cost, and
-- `gearBack` keeps the sum until the player has been told. The prices are its last ones, written out: nobody
-- ever paid more, not even before 2026-12-25 with those coins counted ten times.
local CLAW_GEAR = { 1000, 1500, 3000, 6000, 10000, 20000, 50000, 100000, 250000, 600000, 1200000, 2500000, 5000000, 9000000,
	16000000 }
MIGRATIONS[3] = function(saved)
	local upgrades = saved.upgrades
	local level = if type(upgrades) == "table" then math.min(whole(upgrades.claw, 0), #CLAW_GEAR) else 0
	local back = 0
	for i = 1, level do
		back += CLAW_GEAR[i]
	end
	if type(upgrades) == "table" then
		upgrades.claw = nil
	end
	if saved.diceKind == nil then
		saved.oldClaw = level -- a save from before dice had kinds: it picks the kind (sanitizeDice)
	end
	if back > 0 then
		local coins = whole(saved.coins, 0)
		saved.paidCoins = math.min(whole(saved.paidCoins, 0), coins)
		saved.coins = coins + back
		saved.gearBack = back
	end
end

local function flags(saved: any): { [string]: boolean }
	local out = {}
	if type(saved) == "table" then
		for id, on in saved do
			if type(id) == "string" and on == true then
				out[id] = true
			end
		end
	end
	return out
end

-- positive numbers by id
local function amounts(saved: any): { [string]: number }
	local out = {}
	if type(saved) == "table" then
		for id, value in saved do
			if type(id) == "string" and number(value, 0) > 0 then
				out[id] = number(value, 0)
			end
		end
	end
	return out
end

local function padFrom(saved: any): Pad?
	if type(saved) ~= "table" or type(saved.id) ~= "string" then
		return nil
	end
	local pad = copy(saved)
	pad.mult = number(saved.mult, 1)
	pad.removed = whole(saved.removed, 0)
	pad.trait = if type(saved.trait) == "string" then saved.trait else nil
	pad.size = if type(saved.size) == "string" then saved.size else nil
	return pad
end

-- fields `sanitize` checks itself. Any other field of newData is kept as saved when its type
-- matches the default's, so a plain new field needs nothing here.
local CHECKED = {}
for _, key in string.split("version coins tickets ticketClock bagCores bagValue bagVoxels grabs tier clawStage upgrades "
	.. "won finds tools toolLevels seen claimed pad shelved starter sold workers crew crewOff workerNext workerRoom workerTickets workerDry workerRolls workerSince lastSeen bag stash expansion settings "
	.. "purchases boosts boostFull charges receipts gifted gifting earned rebirths run stars tree kept paidCoins vault wins "
	.. "capsules dropSmashed dropTier dropStage drops fuses cannonTier cannonStage cannons "
	.. "playSeconds rewardDay rewardClock rewardClaimed dailyDay dailyStep dailyRow dailyToys friendsBrought keepers built diceKind diceWorn diceCount arcade instantSells", " ") do
	CHECKED[key] = true
end

-- Saved tables can be old or partial: fix what has the wrong type or range. Fields, upgrades and
-- ids this build does not know are carried along untouched, so an older server never deletes them.
function Rules.sanitize(saved: any, economy: any): Data
	local data = Rules.newData()
	if type(saved) ~= "table" then
		return data
	end
	for key, value in saved do
		local default = (data :: any)[key]
		if not CHECKED[key] and (default == nil or type(value) == type(default)) then
			(data :: any)[key] = copy(value)
		end
	end
	data.coins = whole(saved.coins, 0)
	-- a save without tickets starts with what a new player gets
	data.tickets = math.min(whole(saved.tickets, economy.Tickets.start), economy.Tickets.max)
	data.ticketClock = number(saved.ticketClock, 0)
	data.bagCores = amounts(saved.bagCores)
	data.bagValue = number(saved.bagValue, 0)
	data.bagVoxels = number(saved.bagVoxels, 0) -- bag space per voxel is rarely a whole number
	data.grabs = whole(saved.grabs, 0)
	data.tier = math.clamp(whole(saved.tier, 1), 1, #economy.ToyTiers)
	data.clawStage = math.clamp(whole(saved.clawStage, 1), 1, #economy.StageValue)
	-- a save from before Toy Drop starts it with what a new player gets
	data.capsules = math.min(whole(saved.capsules, economy.Drop.start), economy.Drop.max)
	data.dropSmashed = math.min(whole(saved.dropSmashed, 0), economy.Drop.every - 1)
	data.dropTier = math.clamp(whole(saved.dropTier, 1), 1, data.tier)
	data.dropStage = math.clamp(whole(saved.dropStage, 1), 1, #economy.StageValue)
	data.drops = whole(saved.drops, 0)
	data.fuses = math.min(whole(saved.fuses, economy.Cannon.start), economy.Cannon.max)
	data.cannonTier = math.min(whole(saved.cannonTier, 0), data.tier)
	if data.cannonTier < 5 or data.tier < economy.Cannon.needs then
		data.cannonTier = 0 -- not built: it starts at Legendary (shared/Cannon)
	end
	data.cannonStage = if data.cannonTier == 0 then 0 else math.clamp(whole(saved.cannonStage, 1), 1, #economy.StageValue)
	data.cannons = whole(saved.cannons, 0)
	if type(saved.upgrades) == "table" then
		for key, level in saved.upgrades do
			local upgrade = economy.Upgrades[key]
			;(data.upgrades :: any)[key] = if upgrade
				then math.clamp(whole(level, 0), 0, #upgrade.cost)
				else copy(level)
		end
	end
	Rules.sanitizeDice(data, saved, economy)
	if type(saved.won) == "table" then
		for id, count in saved.won do
			if type(id) == "string" then
				data.won[id] = whole(count, 0)
			end
		end
	end
	if type(saved.finds) == "table" then
		for id, found in saved.finds do
			if type(id) == "string" and type(found) == "table" then
				local counts = {}
				for key, count in found do
					if type(key) == "string" and whole(count, 0) > 0 then
						counts[key] = whole(count, 0)
					end
				end
				data.finds[id] = counts
			end
		end
	end
	data.tools = flags(saved.tools)
	if type(saved.toolLevels) == "table" then
		for id, level in saved.toolLevels do
			if type(id) == "string" then
				data.toolLevels[id] = math.min(whole(level, 0), #economy.Weapon.cost)
			end
		end
	end
	for id, level in economy.Start.weapons do
		data.toolLevels[id] = math.max(data.toolLevels[id] or 0, level)
	end
	for key, level in economy.Start.upgrades do
		(data.upgrades :: any)[key] = math.max((data.upgrades :: any)[key], level)
	end
	data.playSeconds = number(saved.playSeconds, 0)
	data.rewardDay = whole(saved.rewardDay, 0)
	data.rewardClock = number(saved.rewardClock, 0)
	data.rewardClaimed = flags(saved.rewardClaimed)
	data.dailyDay = whole(saved.dailyDay, 0)
	data.dailyStep = math.clamp(whole(saved.dailyStep, 0), 0, 7)
	data.dailyRow = whole(saved.dailyRow, 0)
	for _, toy in if type(saved.dailyToys) == "table" then saved.dailyToys else {} do
		if type(toy) == "table" and type(toy.id) == "string" and #data.dailyToys < 7 then
			table.insert(data.dailyToys, { id = toy.id, trait = if type(toy.trait) == "string" then toy.trait else nil })
		end
	end
	data.friendsBrought = whole(saved.friendsBrought, 0)
	data.keepers = flags(saved.keepers)
	data.built = Builds.sanitize(saved.built)
	data.arcade = ArcadeStages.sanitize(saved.arcade)
	data.seen = flags(saved.seen)
	data.claimed = flags(saved.claimed)
	data.pad = padFrom(saved.pad)
	if type(saved.shelved) == "table" then
		for id, pad in saved.shelved do
			data.shelved[id] = padFrom(pad)
		end
	end
	data.starter = saved.starter == true
	data.crewOff = saved.crewOff == true
	data.sold = saved.sold == true
	data.instantSells = whole(saved.instantSells, 0)
	data.workers = Workers.sanitize(saved.workers)
	data.crew = Workers.sanitizeCrew(saved.crew, data.workers)
	data.workerNext = whole(saved.workerNext, 0)
	for uid in data.workers do
		-- never give out an id again
		data.workerNext = math.max(data.workerNext, tonumber(string.match(uid, "^w(%d+)$")) or 0)
	end
	data.workerRoom = math.clamp(whole(saved.workerRoom, 0), 0, #economy.Workers.roomCost)
	-- a save from before the Worker Chute starts it with what a new player gets
	data.workerTickets = math.min(whole(saved.workerTickets, economy.Workers.start), economy.Workers.max)
	data.workerDry = whole(saved.workerDry, 0)
	data.workerRolls = whole(saved.workerRolls, 0)
	data.workerSince = whole(saved.workerSince, 0)
	data.lastSeen = whole(saved.lastSeen, 0)
	data.bag = whole(saved.bag, 0)
	if data.bag > data.upgrades.bag + 1 and (data.bag < Bags.FirstSpecial or not Bags.get(data.bag)) then
		data.bag = 0
	end
	if type(saved.stash) == "table" then
		for _, entry in saved.stash do
			local record = padFrom(entry)
			if record and #data.stash < Rules.StashMax then
				table.insert(data.stash, record)
			end
		end
	end
	data.expansion = math.clamp(whole(saved.expansion, 0), 0, #economy.RoomExpansions.cost)
	data.settings = Settings.sanitize(saved.settings)
	data.purchases = amounts(saved.purchases)
	data.boosts = amounts(saved.boosts)
	data.boostFull = amounts(saved.boostFull)
	for id, left in amounts(saved.charges) do
		if left >= 1 then
			data.charges[id] = math.floor(left)
		end
	end
	if type(saved.receipts) == "table" then
		for _, id in saved.receipts do
			if type(id) == "string" then
				table.insert(data.receipts, id)
			end
		end
	end
	data.gifted = flags(saved.gifted)
	if type(saved.gifting) == "table" then
		for id, gift in saved.gifting do
			if type(id) == "string" and type(gift) == "table" and type(gift.to) == "number" then
				data.gifting[id] = { to = gift.to, name = if type(gift.name) == "string" then gift.name else "your friend", paid = gift.paid == true }
			end
		end
	end
	-- a save from before this was counted has earned at least what it holds and has spent
	data.earned = whole(saved.earned, data.coins + Rules.spent(data, economy))
	-- everybody's first run began with their save
	data.run = whole(saved.run, data.earned)
	data.rebirths = whole(saved.rebirths, 0)
	data.stars = whole(saved.stars, 0)
	data.tree = flags(saved.tree)
	data.kept = flags(saved.kept)
	data.paidCoins = math.min(whole(saved.paidCoins, 0), data.coins)
	data.wins = whole(saved.wins, 0)
	if type(saved.vault) == "table" then
		for _, entry in saved.vault do
			table.insert(data.vault, padFrom(entry))
		end
	end
	if saved.built == nil and Rules.storeStage(data, Config.StoreStages) >= #Config.StoreStages then
		data.built.arch = true -- it stood in a fully grown Arcade before it was a VIP's
	end
	return data
end

-- A save from before dice had kinds keeps the five it was rolling, and a kind as good as they were.
function Rules.sanitizeDice(data: Data, saved: any, economy: any)
	local rules = economy.Drift
	local kind, count = 1, rules.start
	;(data :: any).oldClaw = nil
	if saved.diceKind == nil and whole(saved.grabs, 0) > 0 then
		kind = rules.legacy.kinds[math.clamp(math.floor(whole(saved.oldClaw, 0) / 5) + 1, 1, #rules.legacy.kinds)]
		count = rules.legacy.dice
	end
	data.diceKind = math.clamp(whole(saved.diceKind, kind), 1, #rules.cost)
	data.diceCount = math.clamp(whole(saved.diceCount, count), rules.start, rules.start + #rules.slots)
	data.diceWorn = whole(saved.diceWorn, 0)
	if data.diceWorn > data.diceKind then
		data.diceWorn = 0
	end
end

-- the dice this player rolls (Drift.Set). Works on the save and on the state the screen gets.
function Rules.diceSet(data: any): { kind: number, worn: number, count: number }
	return { kind = data.diceKind, worn = if data.diceWorn > 0 then data.diceWorn else data.diceKind, count = data.diceCount }
end

-- the next kind of dice, or one more die: what it costs, nil when there is none
function Rules.diceCost(data: any, economy: any, what: string): number?
	if what == "kind" then
		return economy.Drift.cost[data.diceKind + 1]
	end
	return economy.Drift.slots[data.diceCount - economy.Drift.start + 1]
end

function Rules.buyDice(data: Data, economy: any, what: string): boolean
	local cost = Rules.diceCost(data, economy, what)
	if not cost or data.coins < cost then
		return false
	end
	data.coins -= cost
	if what == "kind" then
		data.diceKind += 1
		data.diceWorn = 0 -- a new kind is put on at once
	else
		data.diceCount += 1
	end
	return true
end

-- coins that went into the claw machine and gear so far
function Rules.spent(data: Data, economy: any): number
	local total = 0
	for tier = 1, data.tier do
		local info = economy.ToyTiers[tier]
		total += info.unlockCost
		for stage = 2, if tier < data.tier then #economy.StageValue else data.clawStage do
			total += info.stageCost[stage - 1]
		end
	end
	for key, upgrade in economy.Upgrades do
		for level = (economy.Start.upgrades[key] or 0) + 1, (data.upgrades :: any)[key] or 0 do
			total += upgrade.cost[level] or 0
		end
	end
	for kind = 2, data.diceKind do
		total += economy.Drift.cost[kind] or 0
	end
	for i = 1, data.diceCount - economy.Drift.start do
		total += economy.Drift.slots[i] or 0
	end
	return total
end

-- Spending is not told which coins it used, so before any arrive: whatever is left holds at most
-- this many bought ones.
local function settlePaid(data: Data)
	data.paidCoins = math.min(data.paidCoins, data.coins)
end

-- a total with more on it: never past MOST, and never infinity or "not a number", which no save may hold
local function more(total: number, coins: number): number
	local sum = total + coins
	return if sum == sum then math.min(sum, Rules.MOST) else total
end

-- coins from playing: a sale, a worker, a book reward
function Rules.earn(data: Data, coins: number)
	settlePaid(data)
	data.coins = more(data.coins, coins)
	data.earned = more(data.earned, coins)
	data.run = more(data.run, coins)
end

-- coins that come back for something let go, or that workers made while the player was away: they are not
-- earnings, so no goal counts them
function Rules.refund(data: Data, coins: number)
	settlePaid(data)
	data.coins = more(data.coins, coins)
end

-- Turns whatever was stored into current data. A save written by a newer version returns nil:
-- it must be left exactly as it is.
function Rules.load(saved: any, economy: any): Data?
	-- a brand new ProfileStore profile is an empty table, not nil
	if type(saved) ~= "table" or next(saved) == nil then
		return Rules.newData()
	end
	local version = math.max(1, whole(saved.version, 1))
	if version > Rules.VERSION then
		return nil
	end
	local upgraded = copy(saved)
	for step = version, Rules.VERSION - 1 do
		MIGRATIONS[step](upgraded)
	end
	upgraded.version = Rules.VERSION
	local data = Rules.sanitize(upgraded, economy)
	-- stations built before they filled themselves: nobody at work means nobody was ever put there.
	-- Only on joining: the owner's panel and filming empty a crew on purpose, and so may the player.
	if #data.crew == 0 and not data.crewOff then
		Workers.fillStations(data)
	end
	return data
end

-- A half-smashed toy whose id this build lacks is set aside, and comes back once the id does.
function Rules.restorePad(data: Data, known: (string) -> boolean)
	local pad = data.pad
	if pad and not known(pad.id) then
		data.shelved[pad.id] = pad
		data.pad = nil
	end
	if not data.pad then
		for id, shelved in data.shelved do
			if known(id) then
				data.pad = shelved
				data.shelved[id] = nil
				break
			end
		end
	end
end

local STAT_FIELD = { bag = "capacity", buyer = "sellMultiplier", magnet = "pull", core = "coreValue", frenzy = "seconds" }
Rules.StatField = STAT_FIELD

-- The bags that come with a pass or a membership (Bags.Special), for as long as the player has that. Never saved:
-- the server lends them again every time (server/Gear). `data` alone still says which one was picked.
local lent: { [any]: { [number]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
function Rules.lend(data: Data, bags: { [number]: boolean })
	lent[data] = bags
end

-- whether a bag, by its number, is the player's to wear
function Rules.ownsBag(data: Data, index: number): boolean
	return index % 1 == 0 and index >= 1 and (index <= data.upgrades.bag + 1 or (lent[data] or {})[index] == true)
end

-- the number of the bag being worn (see Bags.luau)
function Rules.equippedBag(data: Data): number
	return if Rules.ownsBag(data, data.bag) then data.bag else data.upgrades.bag + 1
end

-- How much a bag holds for this player. VIP's and the members' are measured by the biggest bag they bought, so
-- they are never a step back and never a reason to stop buying.
function Rules.bagRoom(data: Data, economy: any, index: number): number
	local capacity = economy.Upgrades.bag.capacity
	if index <= #capacity then
		return Rules.lifted(data, "bag", capacity[index])
	end
	local bag = Bags.get(index)
	return if bag.endless then economy.SpecialBags.endless
		else math.floor(Rules.lifted(data, "bag", capacity[data.upgrades.bag + 1]) * economy.SpecialBags[bag.id])
end

-- Wears another owned bag, unless it is too small for what is being carried.
function Rules.equipBag(data: Data, economy: any, index: number): boolean
	if not Rules.ownsBag(data, index) then
		return false
	end
	if Rules.bagRoom(data, economy, index) < data.bagVoxels then
		return false
	end
	data.bag = index
	return true
end

function Rules.stat(data: Data, economy: any, key: string): number
	if key == "bag" then
		return Rules.bagRoom(data, economy, Rules.equippedBag(data))
	end
	local level = (data.upgrades :: any)[key]
	return Rules.lifted(data, key, economy.Upgrades[key][(STAT_FIELD :: any)[key]][level + 1])
end

-- upgrades of the rebirth area that change a number of the gear: { its share on top, or how much more }
local LIFTS = { bag = "bag", core = "core", magnet = "reach" }
function Rules.lifted(data: any, key: string, value: number): number
	if key == "frenzy" then
		return value + Prestige.perk(data, "frenzyTime")
	end
	local perk = LIFTS[key]
	return if perk then value * (1 + Prestige.perk(data, perk)) else value
end

function Rules.nextCost(data: Data, economy: any, key: string): number?
	local upgrade = economy.Upgrades[key]
	if not upgrade then
		return nil
	end
	return Rules.gearCost(data, economy, key, (data.upgrades :: any)[key])
end

-- what gear costs from a level to the next, with the Workbench's look taken off; `data` may be the state
function Rules.gearCost(data: any, economy: any, key: string, level: number): number?
	local full = economy.Upgrades[key].cost[level + 1]
	return if full then math.ceil(full * (1 - ArcadeStages.bonus(data, "gear"))) else nil
end

function Rules.buy(data: Data, economy: any, key: string): boolean
	return economy.Upgrades[key] ~= nil and Rules.climb(data, Rules.gearStep(data, economy, key), "one") > 0
end

-- The claw machine climbs one path: stages 1 to 3 of a rarity, then the next rarity.
export type ClawStep = { tier: number, stage: number, cost: number }

-- `data` is the save, or the state the client has
function Rules.nextClawStep(data: any, economy: any): ClawStep?
	local off = 1 - Prestige.perk(data, "clawCost")
	local cost = economy.ToyTiers[data.tier].stageCost[data.clawStage]
	if cost then
		return { tier = data.tier, stage = data.clawStage + 1, cost = math.ceil(cost * off) }
	end
	local following = economy.ToyTiers[data.tier + 1]
	return if following then { tier = data.tier + 1, stage = 1, cost = math.ceil(following.unlockCost * off) } else nil
end

-- the stage a rarity's machine is at: every rarity below the newest one was finished
function Rules.clawStage(data: Data, economy: any, tier: number): number
	return if tier < data.tier then #economy.StageValue else data.clawStage
end

function Rules.upgradeClaw(data: Data, economy: any): ClawStep?
	local step = Rules.nextClawStep(data, economy)
	if not step or data.coins < step.cost then
		return nil
	end
	data.coins -= step.cost
	data.tier, data.clawStage = step.tier, step.stage
	return step
end

-- The path counted as one row of steps: Common I is 1, Common II is 2, and so on.
function Rules.clawIndex(economy: any, tier: number, stage: number): number
	return (tier - 1) * #economy.StageValue + stage
end

-- every step still to buy, in order; `total` is what it costs to jump straight there
export type ClawStop = { tier: number, stage: number, cost: number, total: number, index: number }

function Rules.clawPath(data: any, economy: any): { ClawStop }
	local at = { tier = data.tier, clawStage = data.clawStage, tree = data.tree }
	local path, total = {}, 0
	while true do
		local step = Rules.nextClawStep(at :: any, economy)
		if not step then
			return path
		end
		total += step.cost
		table.insert(path, { tier = step.tier, stage = step.stage, cost = step.cost, total = total,
			index = Rules.clawIndex(economy, step.tier, step.stage) })
		at.tier, at.clawStage = step.tier, step.stage
	end
end

-- the furthest step the coins reach, if any
function Rules.clawReach(data: any, economy: any): ClawStop?
	local reach = nil
	for _, stop in Rules.clawPath(data, economy) do
		if stop.total > data.coins then
			break
		end
		reach = stop
	end
	return reach
end

-- Buys every step up to `index` at once, at the sum of their prices, or nothing at all.
function Rules.upgradeClawTo(data: Data, economy: any, index: number): ClawStop?
	for _, stop in Rules.clawPath(data, economy) do
		if stop.index == index then
			if data.coins < stop.total then
				return nil
			end
			data.coins -= stop.total
			data.tier, data.clawStage = stop.tier, stop.stage
			return stop
		end
	end
	return nil
end

-- Adds as much of a piece as the bag holds. Returns the voxels and value taken.
function Rules.collect(data: Data, economy: any, voxels: number, value: number): (number, number)
	local space = Rules.stat(data, economy, "bag") - data.bagVoxels
	if space <= 1e-6 or voxels <= 0 then
		return 0, 0
	end
	local taken = math.min(space, voxels)
	local takenValue = value * taken / voxels
	data.bagVoxels += taken
	if Rules.stat(data, economy, "bag") - data.bagVoxels < 1e-6 then
		data.bagVoxels = Rules.stat(data, economy, "bag") -- no floating point crumbs
	end
	data.bagValue += takenValue
	return taken, takenValue
end

-- Parts still on the floor when the player leaves. All their value is kept, but the bag is never
-- left holding more than it takes. A load that is already over is not cut.
function Rules.bank(data: Data, economy: any, voxels: number, value: number)
	local room = math.min(Rules.stat(data, economy, "bag"), data.bagVoxels + voxels)
	data.bagVoxels = math.max(data.bagVoxels, room)
	data.bagValue += value
end

-- Counts a win. `key` is Traits.key of what it rolled, nil for a plain toy. Returns true for a toy's first win.
function Rules.recordWin(data: Data, id: string, key: string?): boolean
	data.won[id] = (data.won[id] or 0) + 1
	if key then
		local found = data.finds[id] or {}
		found[key] = (found[key] or 0) + 1
		data.finds[id] = found
	end
	return data.won[id] == 1
end

-- Sum of the bonuses of every toy ever won. Ids that are no longer in the game are ignored, not removed.
function Rules.toyBonus(data: Data, economy: any, toys: { [string]: any }): number
	local bonus = 0
	for id, count in data.won do
		if count > 0 and toys[id] then
			bonus += economy.ToyBonus[toys[id].rarity] or 0
		end
	end
	return bonus + ArcadeStages.bonus(data, "toys")
end

-- how much more every sale pays for rebirths and for the look of the Arcade
function Rules.salesLift(data: any): number
	return Prestige.sales(data) * (1 + ArcadeStages.bonus(data, "sales"))
end

-- what one coin of part value is worth at the counter
function Rules.sellMultiplier(data: Data, economy: any, bonus: number?): number
	return Rules.stat(data, economy, "buyer") * (1 + (bonus or 0))
end

-- Sells the whole bag. Fractions of a coin stay in the bag for next time.
-- `share` is what the seller keeps for you: 1 at the counter, less through the Cashier.
function Rules.sell(data: Data, economy: any, bonus: number?, share: number?): number
	local multiplier = Rules.sellMultiplier(data, economy, bonus) * (share or 1)
	local earned = math.floor(data.bagValue * multiplier + 1e-6)
	Rules.earn(data, earned)
	data.sold = data.sold or earned > 0
	data.bagValue = math.max(0, data.bagValue - earned / multiplier)
	data.bagVoxels = 0
	table.clear(data.bagCores)
	return earned
end

-- tickets ----------------------------------------------------------------------------------

local function addTicket(data: Data, economy: any, count: number): number
	local before = data.tickets
	data.tickets = math.min(before + count, economy.Tickets.max)
	return data.tickets - before
end

-- seconds between the tickets that come by themselves
function Rules.ticketEvery(economy: any, premium: boolean, data: any?): number
	local every = if premium then economy.Tickets.premium else economy.Tickets.every
	return if data then every / (1 + Prestige.perk(data, "ticketTime")) else every
end

-- `dt` seconds more in the game. Returns the tickets that arrived.
function Rules.tickTickets(data: Data, economy: any, dt: number, premium: boolean): number
	local every = Rules.ticketEvery(economy, premium, data)
	-- a shorter wait (joining Premium) never pays out the time already waited more than once
	data.ticketClock = math.min(data.ticketClock, every) + dt
	if data.ticketClock < every then
		return 0
	end
	local due = math.floor(data.ticketClock / every)
	data.ticketClock %= every
	return addTicket(data, economy, due)
end

-- whether this Core drops a ticket; `roll` is 0 to 1
function Rules.rollTicket(data: Data, economy: any, tier: number, roll: number): boolean
	return roll < economy.Tickets.chance[math.min(tier, #economy.Tickets.chance)] and addTicket(data, economy, 1) == 1
end

-- Whether a worker ticket turns up. `from` is the rarity of a Core the player broke, or "worker" for a toy
-- a worker broke on its own; `roll` is 0 to 1. Never while the player has all they can hold.
function Rules.rollWorkerTicket(data: Data, economy: any, from: number | string, roll: number): boolean
	local W = economy.Workers
	if data.workerTickets >= W.max then
		return false
	end
	local found
	if type(from) == "number" then
		data.workerDry += 1
		found = roll < (W.core[math.min(from, #economy.ToyTiers)] or 0) or data.workerDry >= W.dry
		if found then
			data.workerDry = 0
		end
	else
		found = roll < W.toy
	end
	if found then
		data.workerTickets += 1
	end
	return found
end

-- Makes room for more workers, or changes nothing.
function Rules.buyWorkerRoom(data: Data): boolean
	local cost = Workers.roomCost(data)
	if not cost or data.coins < cost then
		return false
	end
	data.coins -= cost
	data.workerRoom += 1
	return true
end

-- a Core of this rarity went into the bag
function Rules.addCore(data: Data, rarity: string)
	data.bagCores[rarity] = (data.bagCores[rarity] or 0) + 1
end

-- value of one ordinary voxel, and of the whole hidden core
function Rules.toyValues(economy: any, tier: number, mult: number, total: number, coreTotal: number): (number, number)
	local value = economy.toy(tier).value * mult
	local ordinary = math.max(1, total - coreTotal)
	return value * (1 - economy.CoreShare) / ordinary, value * economy.CoreShare * economy.CoreBonus
end

function Rules.ownsTool(data: Data, tool: any): boolean
	return tool.cost == 0 or data.tools[tool.id] == true
end

function Rules.buyTool(data: Data, tool: any): boolean
	if Rules.ownsTool(data, tool) or data.coins < tool.cost then
		return false
	end
	data.coins -= tool.cost
	Rules.addTool(data, tool.id)
	return true
end

-- weapons ---------------------------------------------------------------------------------
-- `data` here is the save or the client's copy of the state: both have tools and toolLevels

function Rules.toolLevel(data: any, id: string): number
	return data.toolLevels[id] or 0
end

-- the highest level among the weapons this player has
function Rules.bestLevel(data: any): number
	local best = Rules.toolLevel(data, "hammer")
	for id in data.tools do
		best = math.max(best, Rules.toolLevel(data, id))
	end
	return best
end

local LEVELS_A_TIER = 4 -- of a weapon

-- A new weapon arrives at the start of your best one's tier, so it is worth using at once.
function Rules.addTool(data: any, id: string)
	local best = Rules.bestLevel(data)
	data.tools[id] = true
	data.toolLevels[id] = math.max(Rules.toolLevel(data, id), best - best % LEVELS_A_TIER)
end

-- coins for the level after `level`; cheaper up to the level your best weapon already has
function Rules.weaponCost(data: any, economy: any, level: number): number?
	local full = economy.Weapon.cost[level + 1]
	if full and level < Rules.bestLevel(data) then
		return math.max(5, math.floor(full * economy.Weapon.catchUp / 5 + 0.5) * 5)
	end
	return full
end

-- damage of one plain hit at a level
function Rules.toolDamage(economy: any, tool: any, level: number): number
	return economy.Weapon.damage[level + 1] * tool.power
end

-- the damage every screen shows for a weapon: at the player's own level, or level 0 before it is theirs
function Rules.shownDamage(economy: any, data: any, tool: any): number
	return Rules.toolDamage(economy, tool, Rules.toolLevel(data, tool.id)) * Rules.harder(data)
end

-- how much harder every weapon hits: the rebirth area's and the Smash Zone's look; `data` may be the state
function Rules.harder(data: any): number
	return (1 + Prestige.perk(data, "damage")) * (1 + ArcadeStages.bonus(data, "damage"))
end

-- what a weapon's tier adds: the chance of a double hit, or the share of its recharge that is left
function Rules.toolPerk(economy: any, tool: any, level: number): (number, number)
	local tier = Tiers.of(level, #economy.Weapon.cost)
	if tool.cooldown > 0 then
		return 0, 1 - economy.Weapon.recharge * tier
	end
	return (tool.bigHit or economy.Weapon.bigHit) * tier, 1
end

-- buying several levels at once ---------------------------------------------------------------

-- What it takes to get from `level` to the next tier: how many levels and the coins for all of them.
-- `costAt(level)` is the price of the level after it, nil at the top.
function Rules.toNextTier(level: number, max: number, costAt: (number) -> number?): (number, number)
	local goal = Tiers.next(level, max)
	local total = 0
	if not goal then
		return 0, 0
	end
	for at = level, goal - 1 do
		total += costAt(at) or 0
	end
	return goal - level, total
end

export type Step = { level: number, max: number, cost: (number) -> number?, set: (number) -> () }

-- how many levels one press buys: one, every one up to the next tier, or as many as there are coins for
export type Reach = "one" | "tier" | "all"

-- How many levels that is, and what they cost together (nil at the top). "all" is always at least one
-- level, so there is a price to show to someone who can't pay it.
function Rules.reach(coins: number, step: Step, reach: Reach): (number, number?)
	local first = step.cost(step.level)
	if not first or step.level >= step.max then
		return 0, nil
	elseif reach == "tier" then
		return Rules.toNextTier(step.level, step.max, step.cost)
	end
	local count, total = 1, first
	while reach == "all" and step.level + count < step.max do
		local more = step.cost(step.level + count)
		if not more or total + more > coins then
			break
		end
		count, total = count + 1, total + more
	end
	return count, total
end

-- Buys those levels, all or nothing. Returns how many and what they cost, or 0 and what they would
-- cost (nil at the top).
function Rules.climb(data: Data, step: Step, reach: Reach): (number, number?)
	local count, price = Rules.reach(data.coins, step, reach)
	if not price or data.coins < price then
		return 0, price
	end
	data.coins -= price
	step.set(step.level + count)
	return count, price
end

function Rules.weaponStep(data: Data, economy: any, id: string): Step
	return {
		level = Rules.toolLevel(data, id),
		max = #economy.Weapon.cost,
		cost = function(level)
			return Rules.weaponCost(data, economy, level)
		end,
		set = function(level)
			data.toolLevels[id] = level
		end,
	}
end

-- A part of the Arcade, whose levels are its stages less one.
function Rules.arcadeStep(data: Data, id: string): Step
	return {
		level = ArcadeStages.of(data, id) - 1,
		max = ArcadeStages.Top - 1,
		cost = function(level)
			return ArcadeStages.price(id, level + 1)
		end,
		set = function(level)
			data.arcade[id] = level + 1
		end,
	}
end

function Rules.gearStep(data: Data, economy: any, key: string): Step
	local cost = economy.Upgrades[key].cost
	return {
		level = (data.upgrades :: any)[key],
		max = #cost,
		cost = function(level)
			return Rules.gearCost(data, economy, key, level)
		end,
		set = function(level)
			(data.upgrades :: any)[key] = level
			if key == "bag" and data.bag < Bags.FirstSpecial then
				data.bag = 0 -- put the new one on; a special bag stays, and grows with it
			end
		end,
	}
end

-- shop purchases: one thing out of Store.contents. A party is the server's job, it reaches everyone.
function Rules.give(data: Data, content: any)
	if content.coins then
		settlePaid(data)
		data.coins = math.min(data.coins + content.coins, Rules.MOST)
		data.paidCoins += content.coins
	elseif content.tool then
		Rules.addTool(data, content.tool)
		data.kept[content.tool] = true
	elseif content.boost then
		Rules.addBoost(data, content.boost, content.minutes * 60)
	elseif content.charge then
		data.charges[content.charge] = (data.charges[content.charge] or 0) + (content.count or 1)
	end
end

-- one of a bought charge is used up; false when there is none
function Rules.useCharge(data: Data, id: string): boolean
	local left = data.charges[id] or 0
	if left < 1 then
		return false
	end
	data.charges[id] = if left > 1 then left - 1 else nil
	return true
end

function Rules.addBoost(data: Data, id: string, seconds: number)
	data.boosts[id] = (data.boosts[id] or 0) + seconds
	data.boostFull[id] = data.boosts[id]
end

-- Roblox repeats a receipt within days at most, so the last few hundred are plenty
local RECEIPTS_KEPT = 300
function Rules.recordReceipt(data: Data, id: string)
	table.insert(data.receipts, id)
	while #data.receipts > RECEIPTS_KEPT do
		table.remove(data.receipts, 1)
	end
end

-- voxels one hit of `damage` removes; `toughness` is the toy's breaking power (shared/Breaking)
function Rules.voxelsPerSwing(damage: number, toughness: number, total: number): number
	return math.max(1, math.floor(damage * total / toughness + 0.5))
end

function Rules.grade(economy: any, results: { string }): (string, number)
	local score = 0
	for _, result in results do
		score += economy.Qte.points[result] or 0
	end
	local share = score / math.max(1, #results * economy.Qte.points.Perfect)
	local grades = economy.Qte.grades
	for _, grade in grades do
		if share >= grade.minShare - 0.005 then
			return grade.name, grade.multiplier
		end
	end
	return grades[#grades].name, grades[#grades].multiplier
end

-- what one go on the player's claw costs: the pool's price at its level (shared/Pool)
function Rules.playPrice(data: any, economy: any): number
	return Pool.price(economy, data.tier, data.clawStage)
end

-- The fee for a go on the claw, and whether a ticket pays it: a ticket is used whenever there is one.
-- `tier` is the player's machine, or 1: the free Common I play of someone who cannot pay theirs, so
-- nobody is ever stuck without a toy. Nil for any other.
function Rules.playFee(data: Data, economy: any, tier: number): (number?, boolean)
	if tier == data.tier then
		if data.tickets > 0 then
			return 0, true
		end
		local price = Rules.playPrice(data, economy)
		if tier == 1 and data.coins < price then
			return 0, false
		end
		return price, false
	end
	if tier == 1 and data.tickets < 1 and data.coins < Rules.playPrice(data, economy) then
		return 0, false
	end
	return nil, false
end

function Rules.refundTicket(data: Data, economy: any)
	data.tickets = math.min(data.tickets + 1, economy.Tickets.max)
end

-- the size a room is built at: the saved level, or 0 while expansions are switched off
function Rules.roomLevel(data: Data, economy: any): number
	return if economy.RoomExpansions.open then data.expansion else 0
end

-- price of the next room expansion, or nil when there is none to buy
function Rules.expansionCost(data: Data, economy: any): number?
	if not economy.RoomExpansions.open then
		return nil
	end
	return economy.RoomExpansions.cost[data.expansion + 1]
end

function Rules.expand(data: Data, economy: any): boolean
	local cost = Rules.expansionCost(data, economy)
	if not cost or data.coins < cost then
		return false
	end
	data.coins -= cost
	data.expansion += 1
	return true
end

-- rebirth ----------------------------------------------------------------------------------------

-- the machine a toy needs, by its rarity's number: a toy past Divine needs no more than the last machine
local function machineFor(economy: any, tier: number?): number?
	return tier and math.min(tier, #economy.ToyTiers)
end

-- Puts away the toys this run's machine cannot play for, and brings back the ones it can. `tierOf`
-- gives a toy's rarity as a number, nil for one this build does not have. Returns how many came back.
function Rules.openVault(data: Data, tierOf: (string) -> number?): number
	local back = 0
	for i = #data.vault, 1, -1 do
		local tier = machineFor(Economy, tierOf(data.vault[i].id))
		if tier and tier <= data.tier and #data.stash < Rules.StashMax then
			table.insert(data.stash, table.remove(data.vault, i) :: Pad)
			back += 1
		end
	end
	return back
end

-- The player starts over: Prestige.ready has to say yes, or nothing changes and this returns nil.
-- Everything happens in this one step, so no save ever holds half of it. Sell the bag first.
--   goes   coins, the bag, all three toy machines, weapons and their levels, gear, worker levels
--   stays  everything else: what the buttons built and how it looks, the book, stored toys, hired workers, tickets, boosts, charges, settings, and
--          whatever was paid for with Robux (`kept`, `paidCoins`)
-- Returns the Stars it paid.
function Rules.rebirth(data: Data, economy: any, tierOf: (string) -> number?): number?
	if not Prestige.ready(data) then
		return nil
	end
	settlePaid(data)
	local stars = Prestige.reward(data.rebirths, data.run)
	local fresh = Rules.newData()
	local paid = data.paidCoins
	local memory = Prestige.perk(data, "keepWeapons")
	local levels = fresh.toolLevels
	for id, level in data.toolLevels do
		local left = math.floor(level * memory)
		if left > (levels[id] or 0) then
			levels[id] = left
		end
	end

	data.stars += stars
	data.rebirths += 1
	data.run = 0
	data.coins = economy.Start.coins + paid
	data.bagValue, data.bagVoxels = 0, 0
	data.bag = if data.bag < Bags.FirstSpecial then 0 else data.bag -- what comes with a pass stays on
	table.clear(data.bagCores)
	for key in data.upgrades :: any do
		-- gear this build does not know is left as it is
		if economy.Upgrades[key] then
			(data.upgrades :: any)[key] = (fresh.upgrades :: any)[key] or 0
		end
	end
	data.diceKind, data.diceWorn, data.diceCount = fresh.diceKind, fresh.diceWorn, fresh.diceCount
	data.tier = math.min(1 + Prestige.perk(data, "startTier"), #economy.ToyTiers)
	data.clawStage = 1
	-- the other machines are never better than the claw: Toy Drop starts over, the Toy Cannon has to be built again
	data.dropTier, data.dropStage = 1, 1
	data.cannonTier, data.cannonStage = 0, 0
	data.tools = {}
	data.usual = {} -- the old run's toys say nothing about the new one's
	data.toolLevels = levels
	for id in data.kept do
		Rules.addTool(data, id)
	end
	for _, worker in data.workers do
		worker.level = 1
		-- the weapons are gone with the run
		if worker.weapon and not data.kept[worker.weapon] then
			worker.weapon = nil
		end
	end

	-- the pad and the line keep only what the new machine could have won
	local line, vault = {}, data.vault
	if data.pad then
		table.insert(data.stash, 1, data.pad)
		data.pad = nil
	end
	for _, record in data.stash do
		local tier = machineFor(economy, tierOf(record.id))
		table.insert(if tier and tier <= data.tier and #line < Rules.StashMax then line else vault, record)
	end
	data.stash = line
	return stars
end

-- Pays for a button's thing. The Toy Cannon's goes through its own machine (Cannon.upgradeTo).
function Rules.build(data: Data, id: string, vip: boolean): boolean
	if id == "cannon" or not Builds.ready(data, id, vip) then
		return false
	end
	data.coins -= Builds.price(data, id)
	data.built[id] = true
	return true
end

function Rules.storeStage(data: Data, stages: { number }): number
	local levels = data.tier - 1 + Rules.bestLevel(data)
	for _, level in data.upgrades :: any do
		if type(level) == "number" then
			levels += level
		end
	end
	-- the dice count as gear: a kind is a level, one more die is two
	levels += data.diceKind - 1 + 2 * (data.diceCount - Economy.Drift.start)
	-- what everyone starts with is not progress
	for _, level in Economy.Start.weapons do
		levels -= level
	end
	for _, level in Economy.Start.upgrades do
		levels -= level
	end
	local stage = 0
	for i, needed in stages do
		if levels >= needed then
			stage = i
		end
	end
	return stage
end

return Rules
