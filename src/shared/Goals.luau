--!strict
-- What to do next, and what to save for. Every word and number of the guide card
-- (client/Quest.luau) is decided here, from the server's "state" message. Pure, so the tests cover it.

local Numbers = require(script.Parent.Numbers)
local ArcadeColors = require(script.Parent.ArcadeColors)
local Bags = require(script.Parent.Bags)
local Builds = require(script.Parent.Builds)
local DiceKinds = require(script.Parent.DiceKinds)
local Economy = require(script.Parent.Economy)
local Rules = require(script.Parent.Rules)
local Stages = require(script.Parent.Stages)
local Tools = require(script.Parent.Tools)
local Workers = require(script.Parent.Workers)

local Goals = {}

-- the loop, in order; `face` is a color of Theme.Faces
Goals.Steps = {
	{ id = "win", name = "WIN", icon = "claw", face = "cyan", tip = "Play your claw machine. The prize lands on your smash pad." },
	{ id = "smash", name = "SMASH", icon = "hammer", face = "orange", tip = "Hit the toy until only its Core is left." },
	{ id = "sell", name = "SELL", icon = "coin", face = "lime", tip = "Sell your parts at your counter for coins." },
	{ id = "upgrade", name = "UPGRADE", icon = "up", face = "violet", tip = "Spend coins to win better toys and hit harder." },
}

-- no claw play yet: the free first toy's round
local function unplayed(s: any): boolean
	return (s.grabs or 0) == 0 and next(s.won or {}) == nil
end
Goals.unplayed = unplayed

-- whether they have bought anything that makes them stronger: until then a hand shows where (client/FirstView)
function Goals.upgraded(s: any): boolean
	if (s.rebirths or 0) > 0 or (s.tier or 1) > 1 or (s.clawStage or 1) > 1 then
		return true
	end
	for id, level in s.toolLevels or {} do
		if level > (Economy.Start.weapons[id] or 0) then
			return true
		end
	end
	for key, upgrade in s.upgrades or {} do
		if (upgrade.level or 0) > ((Economy.Start.upgrades :: any)[key] or 0) then
			return true
		end
	end
	for id in s.built or {} do
		if id ~= "claw" and not table.find(Economy.Start.built, id) then
			return true
		end
	end
	return false
end

-- The order the steps are shown in. The free toy comes first, so until the first claw play the claw
-- is the last step of the round, not one already done.
function Goals.order(s: any): { number }
	return if unplayed(s) then { 2, 3, 1, 4 } else { 1, 2, 3, 4 }
end

export type Goal = {
	step: number, -- which of Goals.Steps
	words: string,
	short: string, -- for phones
	target: string?, -- "claw", "clawUp", "pad", "sell", "cart", "door" or "build": where the trail leads
	build: string?, -- which button, for "build" (shared/Builds)
	grab: boolean?, -- parts are lying where they will not come by themselves
	progress: number?, -- 0 to 1, when there is something to fill
	count: string?, -- beside the progress bar
	action: string?, -- what the card's button does: opens "items", goes "home", or "upgrade" (the sign's window, once there)
}

local function percent(share: number): string
	return `{math.floor(share * 100 + 1e-6)}%`
end

-- as on every other price: commas, then 1.25M; `up` for what must be paid
local function coins(n: number, up: boolean?): string
	return Numbers.amount(n, up)
end

-- what counts as a full load: for a bag that never fills up, the best one bought with coins
local function room(s: any): number
	return math.max(1, if s.endless then s.load else s.capacity)
end

-- The next step at the sign beside the claw machine (a stage, then the next rarity), or nil at the top.
local function clawStep(s: any): (string?, number?)
	if not s.clawStage then
		return nil, nil
	end
	local step = Rules.nextClawStep(s, Economy) -- with any rebirth discount
	if not step then
		return nil, nil
	end
	local name = if step.stage > 1 then `Claw machine stage {step.stage}` else `{Economy.ToyTiers[step.tier].rarity} claw machine`
	return name, step.cost
end

-- What the loop asks for, wherever the player is.
local function loop(s: any): Goal
	local bag = math.clamp(s.bagVoxels / room(s), 0, 1)
	if s.bagVoxels >= s.capacity then
		return { step = 3, words = "Your bag is full. Sell at your counter.", short = "Bag full. Go sell!",
			target = "sell", progress = 1, count = "BAG FULL" }
	end
	if s.toy and not s.toy.keeper then
		local ordinary = math.max(1, s.toy.total - (s.toy.core or 0))
		local done = math.clamp((s.toy.total - s.toy.left) / ordinary, 0, 1)
		return { step = 2, words = `Smash {s.toy.name}! Click or tap to swing.`, short = "Smash the toy!",
			target = "pad", progress = done, count = percent(done) }
	end
	-- after the first sale a new player goes on to the claw: what is left on the floor or in the bag
	-- waits for the next time round. A Core is still worth going back for.
	local onward = unplayed(s) and s.sold == true and not s.looseCore
	-- a smashed toy's parts fly to whoever smashed it (server/Pickup), so there is only something to fetch
	-- when the bag is empty or a Core was left behind
	if s.loose > 0 and not s.coming and not onward and (s.looseCore or s.bagValue < 1) then
		return { step = 2, words = if s.looseCore then "Grab the Core you left behind!" else "Grab your parts!",
			short = if s.looseCore then "Grab the Core!" else "Grab the parts!", target = "pad", grab = true,
			count = if Stages.firstRound(s) then nil else `{s.loose} LEFT` }
	end
	if (s.bagValue >= 1 or s.coming) and not onward then
		local held = math.floor(s.bagVoxels + 1e-6) -- a part's space is rarely a whole number
		return { step = 3, words = if not s.sold then "Walk to your counter to sell."
				elseif s.instant and s.instant.on then "Step into the green light to sell." -- Sell Instantly: no press
				elseif not Goals.upgraded(s) then "Go to your counter and press SELL."
				else "Sell your parts at your counter.",
			-- a phone shows only this: until the first upgrade it says to walk up too
			short = if not s.sold or (s.instant and s.instant.on) then "Walk up to sell!"
				elseif not Goals.upgraded(s) then "Walk up and press SELL" else "Sell your parts",
			-- a bag that never fills has no share to show: it says how many parts are in it, as the one on their back does
			target = "sell", progress = if s.endless then nil else bag,
			count = if s.endless then `{coins(held)} {if held == 1 then "PART" else "PARTS"}` else `BAG {percent(bag)}` }
	end
	if s.stash and #s.stash > 0 then
		return { step = 2, words = "A toy is waiting for your smash pad.", short = "A toy is waiting",
			target = "pad", count = `{#s.stash} WAITING`, action = "items" }
	end
	if not Builds.has(s, "claw") then
		return { step = 1, words = "Step on the button to build your claw machine.", short = "Build your claw machine!",
			target = "build", build = "claw", progress = 1, count = "READY TO BUILD" }
	end
	local tierNow = s.tiers and s.tiers[s.tier]
	if s.built and not unplayed(s) then
		-- a button comes before the machine's next step only when that one costs over three times as much, and never takes the
		-- coins of the next play (design/economy_sim.py buys the same way)
		local _, step = clawStep(s)
		for _, thing in Builds.offers(s) do
			if not thing.vip and Builds.ready(s, thing.id, false) and Builds.price(s, thing.id) <= (step or math.huge) * 0.3
				and s.coins - Builds.price(s, thing.id) >= (if tierNow then tierNow.playCost else 0) then
				return { step = 4, words = `Step on the button to build: {thing.name}.`, short = `Build: {thing.name}!`,
					target = "build", build = thing.id, progress = 1, count = "READY TO BUILD" }
			end
		end
	end
	local _, price = clawStep(s)
	-- play before upgrading: a new player meets the claw first
	if price and s.coins >= price and not unplayed(s) then
		return { step = 4, words = "Upgrade your claw at the sign to win better toys.", short = "Upgrade your claw!",
			target = "clawUp", progress = 1, count = `UPGRADE {coins(price, true)}`, action = "upgrade" }
	end
	local tier = s.tiers and s.tiers[s.tier]
	local cost = if tier then tier.playCost else 0
	if s.toy and s.coins < cost then
		-- a Keeper is there to fill the gap between wins, so it is only asked for when a play costs too much
		return { step = 2, words = `Short on coins? Smash {s.toy.name} for more.`, short = `Smash {s.toy.name}!`, target = "pad" }
	end
	if s.tier > 1 and s.coins < cost then
		-- short for the newest rarity: a Common play is cheaper, and free when even that is too dear
		local common = s.tiers[1].playCost
		return { step = 1, words = if common > 0 then `Short on coins? Play Common for {coins(common, true)}.` else "Short on coins? Play Common for free.",
			short = if common > 0 then "Play Common!" else "Play Common free!", target = "claw",
			count = if common > 0 then `PLAY {coins(common, true)}` else "FREE PLAY" }
	end
	if tier and tier.ticket then
		-- say it is free, and how many of those they hold; no bar, there is nothing to save for
		local held = s.tickets or 0
		return { step = 1, words = "Win a toy from your claw machine.", short = "Win a toy!", target = "claw",
			count = `FREE PLAY, {coins(held)} {if held == 1 then "TICKET" else "TICKETS"}` }
	end
	-- not enough for the next upgrade yet: the bar says how much is left, and a win earns it
	if price and cost > 0 and s.coins >= cost and s.coins < price and not unplayed(s) then
		return { step = 1, words = "Win a toy to earn your next upgrade.", short = "Win a toy!", target = "claw",
			progress = math.clamp(s.coins / price, 0, 1), count = `{coins(math.ceil(price - s.coins), true)} TO UPGRADE` }
	end
	return { step = 1, words = "Win a toy from your claw machine.", short = "Win a toy!", target = "claw",
		progress = if cost > 0 then math.clamp(s.coins / cost, 0, 1) else 1,
		count = if cost > 0 then `PLAY {coins(cost, true)}` else "FREE PLAY" }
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
		return { step = goal.step, words = if s.toy and not s.toy.keeper then `Go to your {color} Arcade! A toy is waiting.` else `Go to your {color} Arcade!`,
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
	bag = { "Next bag", "bag" },
	buyer = { "Buyer deal", "deal" },
	magnet = { "Parts magnet", "magnet" },
	core = { "Core cracker", "core" },
	frenzy = { "Frenzy battery", "power" },
	room = { "Bigger Arcade", "expand" },
}

-- The next thing to save for: the next claw machine step, since that is what brings new toys. Once there
-- is none, the cheapest thing left to buy with coins, or nil when there is nothing. This is the one place
-- that says what is bought next: change the order of buying here.
function Goals.unlock(s: any): Unlock?
	if not Builds.has(s, "claw") then
		return nil -- the card itself asks for that one
	end
	local claw, price = clawStep(s)
	if claw and price then
		return { name = claw, icon = "machine", cost = price, progress = math.clamp(s.coins / math.max(1, price), 0, 1),
			ready = s.coins >= price }
	end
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
	for _, key in { "bag", "buyer", "magnet", "core", "frenzy", "room" } do
		local upgrade = s.upgrades[key]
		if upgrade and upgrade.cost and Builds.has(s, Builds.Gear[key] or "pad") then
			local name, icon = GEAR[key][1], GEAR[key][2]
			local nextBag = if key == "bag" then Bags.List[upgrade.level + 2] else nil
			if nextBag then
				name, icon = nextBag.name, `bag_{upgrade.level + 2}`
			end
			offer(name, icon, upgrade.cost, { tab = "gear", item = key })
		end
	end
	offer("One more die", "luck", Rules.diceCost(s, Economy, "slot"), { tab = "dice", item = "count" })
	local kind = Rules.diceCost(s, Economy, "kind")
	if kind then
		local after = DiceKinds.get(s.diceKind + 1)
		offer(`{after.name} dice`, "trait_" .. after.trait, kind, { tab = "dice", item = after.id })
	end
	for _, entry in Workers.crew(s) do
		local worker = entry.worker
		offer(`{worker.name} level {worker.level + 1}`, (Workers.kind(worker.kind) :: Workers.Kind).icon,
			Workers.cost(worker.kind, worker.level), { tab = "workers", item = entry.id })
	end
	if not best then
		return nil
	end
	best.progress = math.clamp(s.coins / math.max(1, best.cost), 0, 1)
	best.ready = s.coins >= best.cost
	return best
end

return Goals
