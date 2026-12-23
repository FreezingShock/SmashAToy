--!strict
-- What to do next, and what to save for. Every word and number of the guide card
-- (client/Quest.luau) is decided here, from the server's "state" message. Pure, so the tests cover it.

local ArcadeColors = require(script.Parent.ArcadeColors)
local Bags = require(script.Parent.Bags)
local Economy = require(script.Parent.Economy)
local Rules = require(script.Parent.Rules)
local Tools = require(script.Parent.Tools)
local Workers = require(script.Parent.Workers)

local Goals = {}

-- the loop, in order; `face` is a color of Theme.Faces
Goals.Steps = {
	{ id = "win", name = "WIN", icon = "claw", face = "cyan", tip = "Play your claw machine. The prize lands on your smash pad." },
	{ id = "smash", name = "SMASH", icon = "hammer", face = "orange", tip = "Hit the toy until only its Core is left." },
	{ id = "grab", name = "GRAB", icon = "bag", face = "violet", tip = "Walk over loose parts to put them in your bag." },
	{ id = "sell", name = "SELL", icon = "coin", face = "lime", tip = "Sell at your counter. Coins buy the next unlock." },
}

export type Goal = {
	step: number, -- which of Goals.Steps
	words: string,
	short: string, -- for phones
	target: string?, -- "claw", "pad", "sell", "cart" or "door": where the trail leads
	progress: number?, -- 0 to 1, when there is something to fill
	count: string?, -- beside the progress bar
	action: string?, -- what the card's button does wherever the player stands: opens "items", or goes "home"
}

local function percent(share: number): string
	return `{math.floor(share * 100 + 1e-6)}%`
end

local FEW, SCRAPS = 5, 0.25 -- pieces, and share of the bag

-- A few parts missed before a sale are not worth going back for: they stay on the floor and are
-- picked up in passing. A Core always is, and so is anything while the next toy cannot be had.
local function scraps(s: any): boolean
	local tier = s.tiers and s.tiers[s.tier]
	local onward = s.stash and #s.stash > 0 or s.coins >= (if tier then tier.playCost else 0)
	return onward and s.loose <= FEW and not s.looseCore and s.bagVoxels + (s.looseVoxels or math.huge) < s.capacity * SCRAPS
end

-- What the loop asks for, wherever the player is.
local function loop(s: any): Goal
	local bag = math.clamp(s.bagVoxels / math.max(1, s.capacity), 0, 1)
	if s.bagVoxels >= s.capacity then
		return { step = 4, words = "Your bag is full. Sell at your counter.", short = "Bag full. Go sell!",
			target = "sell", progress = 1, count = "BAG FULL" }
	end
	if s.toy then
		local ordinary = math.max(1, s.toy.total - (s.toy.core or 0))
		local done = math.clamp((s.toy.total - s.toy.left) / ordinary, 0, 1)
		return { step = 2, words = `Smash {s.toy.name}! Click or tap to swing.`, short = "Smash the toy!",
			target = "pad", progress = done, count = percent(done) }
	end
	if s.loose > 0 and not scraps(s) then
		return { step = 3, words = "Grab the loose parts before you sell.", short = "Grab the parts!",
			target = "pad", count = `{s.loose} LEFT` }
	end
	if s.bagValue >= 1 then
		return { step = 4, words = "Sell your parts at your counter.", short = "Sell your parts",
			target = "sell", progress = bag, count = `BAG {percent(bag)}` }
	end
	if s.stash and #s.stash > 0 then
		return { step = 2, words = "A toy is waiting for your smash pad.", short = "A toy is waiting",
			target = "pad", count = `{#s.stash} WAITING`, action = "items" }
	end
	local tier = s.tiers and s.tiers[s.tier]
	local cost = if tier then tier.playCost else 0
	return { step = 1, words = "Win a toy from your claw machine.", short = "Win a toy!", target = "claw",
		progress = if cost > 0 then math.clamp(s.coins / cost, 0, 1) else 1,
		count = if cost > 0 then `PLAY {cost}` else "FREE PLAY" }
end

-- `away`: outside their own room; `cart`: Rusty's cart in the hall is closer than their counter.
-- nil while the claw game is running.
function Goals.now(s: any, away: boolean?, cart: boolean?): Goal?
	if s.playing then
		return nil
	end
	local goal = loop(s)
	-- until their first win a player may not know which Arcade is theirs, so finding it comes first
	if away and next(s.won) == nil then
		local color = ArcadeColors.List[s.plot].name
		return { step = goal.step, words = if s.toy then `Go to your {color} Arcade! A toy is waiting.` else `Go to your {color} Arcade!`,
			short = `Go to your {color} Arcade!`, target = "door", count = `THE {string.upper(color)} DOOR`, action = "home" }
	end
	if away and cart and s.cart and goal.target == "sell" then
		goal.target = "cart"
		goal.words = if goal.progress == 1 then "Your bag is full. Sell it to Rusty." else "Sell your parts to Rusty."
		goal.short = "Sell to Rusty!"
	end
	return goal
end

export type Unlock = {
	name: string,
	icon: string,
	cost: number,
	progress: number,
	ready: boolean,
	-- the UPGRADES tab and item that sell it; nil means the sign beside the claw machine
	focus: { tab: string, item: string }?,
}

local GEAR = {
	claw = { "Claw grip", "claw" },
	bag = { "Next bag", "bag" },
	buyer = { "Buyer deal", "deal" },
	magnet = { "Parts magnet", "magnet" },
	core = { "Core cracker", "core" },
	frenzy = { "Frenzy battery", "power" },
	room = { "Bigger Arcade", "expand" },
}

-- the cheapest thing left to buy with coins, or nil when there is nothing
function Goals.unlock(s: any): Unlock?
	local best: any = nil
	local function offer(name: string, icon: string, cost: number?, focus: { tab: string, item: string }?)
		if cost and (not best or cost < best.cost) then
			best = { name = name, icon = icon, cost = cost, focus = focus }
		end
	end
	for _, tool in Tools.List do
		if not s.tools[tool.id] and tool.cost > 0 then
			offer(tool.name, tool.id, tool.cost, { tab = "tools", item = tool.id })
		end
	end
	-- the weapon you rely on: the best one, not all fourteen
	local strongest = Tools.get("hammer") :: any
	for _, tool in Tools.List do
		if s.tools[tool.id] and Rules.toolLevel(s, tool.id) >= Rules.toolLevel(s, strongest.id) then
			strongest = tool
		end
	end
	local level = Rules.toolLevel(s, strongest.id)
	offer(`{strongest.name} level {level + 1}`, strongest.id, Rules.weaponCost(s, Economy, level), { tab = "tools", item = strongest.id })
	for _, key in { "claw", "bag", "buyer", "magnet", "core", "frenzy", "room" } do
		local upgrade = s.upgrades[key]
		if upgrade and upgrade.cost then
			local name, icon = GEAR[key][1], GEAR[key][2]
			local nextBag = if key == "bag" then Bags.List[upgrade.level + 2] else nil
			if nextBag then
				name, icon = nextBag.name, `bag_{upgrade.level + 2}`
			end
			offer(name, icon, upgrade.cost, { tab = "gear", item = key })
		end
	end
	for _, worker in Workers.List do
		local level = s.workers[worker.id] or 0
		if level > 0 or s.tier >= worker.tier then
			offer(if level > 0 then `{worker.name} level {level + 1}` else `Hire {worker.name}`, worker.icon,
				Workers.cost(worker.id, level), { tab = "workers", item = worker.id })
		end
	end
	local here = Economy.ToyTiers[s.tier]
	if here and s.clawStage then
		local stage = here.stageCost[s.clawStage]
		local following = Economy.ToyTiers[s.tier + 1]
		if stage then
			offer("Claw machine upgrade", "machine", stage)
		elseif following then
			offer(`{following.rarity} claw machine`, "machine", following.unlockCost)
		end
	end
	if not best then
		return nil
	end
	best.progress = math.clamp(s.coins / math.max(1, best.cost), 0, 1)
	best.ready = s.coins >= best.cost
	return best
end

return Goals
