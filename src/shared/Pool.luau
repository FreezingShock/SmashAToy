--!strict
-- Pure: the mixed pool of the toy machines. A machine holds toys of every rarity; its level (rarity and
-- stage, numbers in Economy.Pool) says how likely each one is. The server draws from here and the screens
-- show the same numbers, so what is on show is what is rolled.
local Claw = require(script.Parent.Claw)
local Rarity = require(script.Parent.Rarity)
local Traits = require(script.Parent.Traits)

local Pool = {}

-- percent by rarity, 1 (Common) to 7, and to 15 on a Divine machine (the last five after rebirths); they add up to 100
export type Odds = { number }
export type Opts = {
	golden: boolean?, -- a golden play: nothing below the machine's rarity (see Pool.odds for the ends)
	luck: boolean?, -- double luck: every rarity above the machine's own comes twice as often
	rebirths: number?, -- how often the player has rebirthed: opens the rarities past Divine (Economy.Beyond)
}

-- percent of the top rarity on a machine of this level
local function topShare(economy: any, tier: number, stage: number): number
	local rules, count = economy.Pool, #economy.ToyTiers
	if tier == count then
		return rules.top.stages[stage]
	end
	-- the same step from each level to the next, from the first machine up to the top rarity's own first one
	local steps = (count - 1) * #economy.StageValue
	local at = (tier - 1) * #economy.StageValue + stage - 1
	return rules.top.first * (rules.top.stages[1] / rules.top.first) ^ (at / steps)
end

function Pool.odds(economy: any, tier: number, stage: number, opts: Opts?): Odds
	local rules, count = economy.Pool, #economy.ToyTiers
	stage = math.clamp(stage, 1, #economy.StageValue) -- an unbuilt machine counts as its first
	local shape = rules.shape[stage]
	local out = table.create(count, 0)
	if tier == count then
		out[count - 2] = rules.topLow[stage]
	else
		for i, offset in { -2, -1, 1, 2 } do
			local rarity = tier + offset
			if rarity >= 1 and rarity < count then
				out[rarity] = shape[i]
			end
		end
		for rarity = tier + 3, count - 1 do
			out[rarity] = rules.beyond / 10 ^ (rarity - tier - 3)
		end
	end
	out[count] = topShare(economy, tier, stage)
	-- the rest is the machine's own rarity; on the top machine, the one below it
	local rest = if tier == count then count - 1 else tier
	local used = 0
	for rarity, percent in out do
		used += if rarity == rest then 0 else percent
	end
	out[rest] = 100 - used

	if opts and (opts.golden or opts.luck) then
		-- on the top machine a golden play starts one below, or it would be nothing but top toys
		local floor = math.min(tier, count - 1)
		if opts.golden then
			for rarity = 1, floor - 1 do
				out[rarity] = 0
			end
			if tier == count then
				out[count] *= 2
			elseif tier == 1 then
				-- nothing is below Common, so golden doubles everything above it instead
				for rarity = 2, count do
					out[rarity] *= 2
				end
			end
		end
		if opts.luck then
			for rarity = tier + 1, count do
				out[rarity] *= 2
			end
		end
		-- what was added or taken comes out of the lower rarities' share, so it still adds up to 100
		local high, low = 0, 0
		for rarity, percent in out do
			if rarity > tier or (tier == count and rarity == count) then
				high += percent
			else
				low += percent
			end
		end
		local scale = (100 - high) / low
		for rarity = 1, if tier == count then count - 1 else tier do
			out[rarity] *= scale
		end
	end
	-- The rarities past Divine, only on a top machine. Each has its own fixed chance, whatever the stage, and
	-- the share comes out of the rarity the machine gives most.
	local beyond = economy.Beyond
	if beyond and opts and tier == count then
		local taken = 0
		for i, info in beyond do
			if (opts.rebirths or 0) < info.rebirths then
				break -- they open in order, so the open ones have no gap
			end
			local percent = 100 / info.oneIn
			if opts.luck or opts.golden then
				percent *= 2
			end
			out[count + i] = percent
			taken += percent
		end
		out[count - 1] -= taken
	end
	return out
end

-- the rarity a roll from 0 up to 1 lands on
function Pool.rarity(odds: Odds, roll: number): number
	local left = roll * 100
	local last = 1
	for rarity, percent in odds do
		if percent > 0 then
			last = rarity
			left -= percent
			if left < 0 then
				return rarity
			end
		end
	end
	return last
end

local function extra(list: { any }, id: string?, luck: number): number
	local none = 1
	for _, entry in list do
		if entry.id == id then
			return luck / entry.oneIn
		end
		none -= luck / entry.oneIn
	end
	return none
end

-- how often a toy has exactly this trait, or none, 0 to 1
function Pool.traitShare(trait: string?, luck: Traits.Luck?): number
	return extra(Traits.List, trait, if luck then luck.trait else 1)
end

function Pool.sizeShare(size: string?, luck: Traits.Luck?): number
	return extra(Traits.Sizes, size, if luck then luck.size else 1)
end

-- The chance, 0 to 1, that one new toy is this one: of this rarity's `of` toys, with this trait (or none) and
-- this size (or none). `share` is the rarity's percent.
function Pool.chance(share: number, of: number, trait: string?, size: string?, luck: Traits.Luck?): number
	return share / 100 / math.max(of, 1) * Pool.traitShare(trait, luck) * Pool.sizeShare(size, luck)
end

-- "1 in 14", "1 in 1,250", "1 in 2.1M": three figures, two past a million
function Pool.oneIn(chance: number): string
	if chance <= 0 then
		return "0%"
	end
	local n = math.max(1, 1 / math.max(chance, 1e-15))
	local suffix = ""
	for _, big in { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" } } do
		if n >= big[1] then
			n, suffix = n / big[1], big[2]
			break
		end
	end
	local digits = math.floor(math.log10(n)) + 1
	local step = 10 ^ (digits - (if suffix == "" then 3 else 2))
	if suffix == "" and n < 10 then
		-- a decimal for the common ones, or 75% would read "1 in 1"
		return `1 in {string.gsub(string.format("%.1f", n), "%.0$", "")}`
	end
	if step > 0 and (suffix ~= "" or step >= 1) then
		n = math.floor(n / step + 0.5) * step
	else
		n = math.floor(n + 0.5)
	end
	if suffix ~= "" then
		return `1 in {string.gsub(string.format("%.1f", n), "%.0$", "")}{suffix}`
	end
	local text = tostring(math.floor(n + 0.5))
	while true do
		local out, found = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		text = out
		if found == 0 then
			return `1 in {text}`
		end
	end
end

-- the N that `oneIn` says, as a number: 1250, 2100000
function Pool.rounded(chance: number): number
	local n = math.max(1, 1 / math.max(chance, 1e-15))
	if n < 10 then
		return math.floor(n * 10 + 0.5) / 10
	end
	-- a big number counts its two figures after its letter (2.1M), any other keeps three
	local step = 10 ^ math.max(0, math.floor(math.log10(n)) + 1 - (if n >= 1e6 then 2 else 3))
	return math.floor(math.floor(n / step + 0.5) * step + 0.5)
end

-- a chance as the machines' screens say it: a percent while it is at least 1 in 100, a count below that
function Pool.said(chance: number): string
	local percent = chance * 100
	if percent < 1 then
		return Pool.oneIn(chance)
	end
	local text = if percent < 10 then string.format("%.1f", percent) else string.format("%.0f", percent)
	return (string.gsub(text, "%.0$", "")) .. "%"
end

-- the share of its usual breaking power a toy has beside a machine of rarity `machine`: a toy far above
-- it stays smashable
function Pool.ease(economy: any, rarity: number, machine: number): number
	if rarity <= machine then
		return 1
	end
	local most = economy.ToyTiers[machine].health * economy.Pool.ease ^ (rarity - machine)
	local info = economy.ToyTiers[rarity] or economy.Beyond[rarity - #economy.ToyTiers]
	return math.min(1, most / info.health)
end

function Pool.pay(economy: any, tier: number, stage: number): number
	return economy.Pool.pay[tier][math.clamp(stage, 1, #economy.StageValue)]
end

-- the coins for one play: the usual price of each rarity, by how often it comes
function Pool.price(economy: any, tier: number, stage: number): number
	local odds, sum = Pool.odds(economy, tier, stage), 0
	for rarity, percent in odds do
		sum += percent / 100 * economy.ToyTiers[math.min(rarity, #economy.ToyTiers)].playCost
	end
	local step = math.max(5, 10 ^ (math.floor(math.log10(sum)) - 1))
	return math.floor(sum / step + 0.5) * step
end

-- The rarity of the toy the player does not have yet that one spot in the machine holds: the lowest with one
-- missing, up to the machine's own. Never the top rarity, which only ever comes by its odds.
function Pool.missing(pools: { { string } }, won: { [string]: number }, tier: number): (number?, { string })
	for rarity = 1, math.min(tier, #Rarity.Order - 1) do
		local out = {}
		for _, id in pools[rarity] do
			if (won[id] or 0) == 0 then
				table.insert(out, id)
			end
		end
		if #out > 0 then
			return rarity, out
		end
	end
	return nil, {}
end

-- the count towards a golden play after winning a toy of `rarity` on a machine of rarity `tier`
function Pool.dry(economy: any, dry: number, rarity: number, tier: number): number
	return if rarity > tier or rarity >= #economy.ToyTiers then 0 else dry + 1
end

function Pool.golden(economy: any, dry: number): boolean
	return dry >= economy.Pool.pity
end

-- a toy of the pool: its rarity, by the odds, then any of that rarity's toys
function Pool.id(pools: { { string } }, odds: Odds, random: (number) -> number): (string, number)
	local rarity = Pool.rarity(odds, (random(1000000) - 1) / 1000000)
	return pools[rarity][random(#pools[rarity])], rarity
end

-- what a machine of rarity `tier` puts on an empty spot of the claw
function Pool.draw(economy: any, config: any, pools: { { string } }, odds: Odds, tier: number, random: (number) -> number, luck: Traits.Luck?): Claw.Draw
	return function(cell: number)
		local id, rarity = Pool.id(pools, odds, random)
		local prize = Claw.place(config, cell, id, random, luck)
		prize.rarity = rarity
		prize.chance = Pool.chance(odds[rarity], #pools[rarity], prize.trait, prize.size, luck)
		prize.left = if rarity > tier then economy.Pool.stay else nil
		return prize
	end
end

-- Keeps one spot of the claw on a toy the player has not won, while there is one (Pool.missing)
function Pool.offer(config: any, pit: { Claw.Prize }, pools: { { string } }, won: { [string]: number }, tier: number, random: (number) -> number, luck: Traits.Luck?)
	for _, prize in pit do
		if prize.new and (won[prize.id] or 0) == 0 then
			return
		end
		prize.new = nil
	end
	local rarity, ids = Pool.missing(pools, won, tier)
	if not rarity then
		return
	end
	local plain = {}
	for i, prize in pit do
		if not prize.trait and not prize.size and (prize.rarity or 1) <= tier then
			table.insert(plain, i)
		end
	end
	if #plain == 0 then
		return
	end
	local cell = plain[random(#plain)]
	local prize = Claw.place(config, cell, ids[random(#ids)], random, luck)
	prize.rarity, prize.new = rarity, true
	prize.chance = Pool.chance(100, #ids, prize.trait, prize.size, luck)
	pit[cell] = prize
end

-- a toy for a place of Toy Drop or the Toy Cannon, before its trait and size: `share` and `of` make its chance
export type Pick = { id: string, rarity: number, share: number, of: number, new: boolean? }

-- `count` of them, each by the odds, one swapped for a toy not won yet while there is one
function Pool.picks(economy: any, pools: { { string } }, odds: Odds, won: { [string]: number }, tier: number, count: number,
	random: (number) -> number, golden: boolean?): { Pick }
	local out: { Pick } = {}
	for i = 1, count do
		local id, rarity = Pool.id(pools, odds, random)
		out[i] = { id = id, rarity = rarity, share = odds[rarity], of = #pools[rarity] }
	end
	local rarity, ids = Pool.missing(pools, won, tier)
	if rarity and not golden then
		out[random(math.min(count, economy.Cannon.rows[1].count))] = { id = ids[random(#ids)], rarity = rarity, share = 100, of = #ids, new = true }
	end
	return out
end

return Pool
