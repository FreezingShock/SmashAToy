--!strict
-- What a won toy means to its player beyond its price: their rarest and richest win so far, how far its set is,
-- what its coins go toward and how long it takes to smash. The server works it out and the reveal's cards say it.
local Shared = script.Parent
local HitsLeft = require(Shared.HitsLeft)
local Rules = require(Shared.Rules)
local Tools = require(Shared.Tools)
local Traits = require(Shared.Traits)

local WinFacts = {}

-- A record is only announced when it is clearly beaten, or early wins would each be "the best yet"
WinFacts.Beats = 1.25
WinFacts.Rare = 50 -- and nothing more common than 1 in this is called rare

export type Bests = { rarest: number?, payout: number? } -- the record that was beaten, nil when it still stands
export type Goal = { name: string, share: number }
export type Hits = { count: number, tool: string }

-- What a save from before the records were kept must have had at least, from the toys in its book.
-- `odds` are the rarities' percents at the player's machine, `pools` the toy ids by rarity, `rate` the sale price.
function WinFacts.past(data: any, economy: any, pools: { { string } }, odds: { number }, rate: number, now: string): (number, number)
	local rarest, payout = 0, 0
	for tier, pool in pools do
		for _, id in pool do
			local before = (data.won[id] or 0) - (if id == now then 1 else 0)
			if before > 0 then
				local trait, size = Traits.best(data.finds[id])
				if id == now then
					trait, size = nil, nil -- this win is in its finds already
				end
				if odds[tier] then -- a toy the machine cannot put out now sets no rarity record
					rarest = math.max(rarest, 100 / math.max(odds[tier], 1e-9) * #pool * Traits.oneIn(trait, size))
				end
				payout = math.max(payout, economy.toy(tier).value * economy.Worth * Traits.value(trait, size) * rate)
			end
		end
	end
	return rarest, payout
end

-- Writes a win of 1 in `oneIn`, worth `value`, into the player's records and says which it beat.
function WinFacts.record(data: any, oneIn: number, value: number, pastOdds: number, pastValue: number): Bests
	local rarest, payout = math.max(data.bestOdds, pastOdds), math.max(data.bestPayout, pastValue)
	data.bestOdds, data.bestPayout = math.max(rarest, oneIn), math.max(payout, value)
	return {
		-- the very first toy beats nothing
		rarest = if rarest > 0 and oneIn >= WinFacts.Rare and oneIn >= rarest * WinFacts.Beats then rarest else nil,
		payout = if payout > 0 and value >= payout * WinFacts.Beats then payout else nil,
	}
end

-- how many of a rarity's toys the player has found
function WinFacts.set(data: any, pool: { string }): { found: number, total: number }
	local found = 0
	for _, id in pool do
		found += if (data.won[id] or 0) > 0 then 1 else 0
	end
	return { found = found, total = #pool }
end

-- the share of the claw machine's next step that `value` coins pay for; nil at the top
function WinFacts.goal(data: any, economy: any, value: number): Goal?
	local step = Rules.nextClawStep(data, economy)
	if not step then
		return nil
	end
	return { name = if step.stage > 1 then `Claw Stage {step.stage}` else `{economy.ToyTiers[step.tier].rarity} Claw`,
		share = value / math.max(1, step.cost) }
end

local WHOLE = 1e5 -- voxels: only shares count here, so any big number does

-- about how many hits a toy of this toughness takes with the player's best weapon that needs no recharge
function WinFacts.hits(data: any, economy: any, toughness: number): Hits
	local best: Hits? = nil
	for _, tool in Tools.List :: { any } do
		if tool.cooldown == 0 and not tool.bare and Rules.ownsTool(data, tool) then
			local level = Rules.toolLevel(data, tool.id)
			local taken = Rules.voxelsPerSwing(Rules.shownDamage(economy, data, tool), toughness, WHOLE) * (1 + (Rules.toolPerk(economy, tool, level)))
			local count = HitsLeft.estimate(WHOLE, taken, tool.cut)
			if not best or count < best.count then
				best = { count = count, tool = tool.id }
			end
		end
	end
	return best :: Hits -- the hammer is everyone's
end

return WinFacts
