--!strict
-- What workers bring in, as arithmetic: how hard and how often one hits (server/WorkerFight fights with
-- these numbers), and from that what a crew earns in its smash zones while the player is away. Pure.
local ArcadeStages = require(script.Parent.ArcadeStages)
local Config = require(script.Parent.Config)
local Economy = require(script.Parent.Economy)
local Rules = require(script.Parent.Rules)
local Tools = require(script.Parent.Tools)
local Workers = require(script.Parent.Workers)
local ZoneLift = require(script.Parent.ZoneLift)

local K = Config.Workers

local WorkerPay = {}

export type Share = { id: string, coins: number }

-- seconds between two uses of a weapon in a worker's hand, and how much harder each one hits than a
-- player's because of it: very fast weapons are used less often, to send less
function WorkerPay.pace(tool: any, swing: number): (number, number)
	local gap = tool.interval * K.Slower / swing
	local real = math.max(gap, K.Least)
	return math.max(real, tool.cooldown / swing), real / gap
end

-- a worker is as well trained as the player's best weapon, whichever one it was given
function WorkerPay.damage(data: any, tool: any, strength: number, swing: number): number
	local _, harder = WorkerPay.pace(tool, swing)
	return Economy.Weapon.damage[Rules.bestLevel(data) + 1] * tool.power * strength * K.Power * harder
end

-- seconds a zone's toy of this power lasts one worker
local function lasts(data: any, tool: any, stats: any, power: number): number
	local gap = WorkerPay.pace(tool, stats.swing)
	local bites = tool.bites or 1
	local hit = WorkerPay.damage(data, tool, stats.power, stats.swing) / power
	-- the zone's own limit on how long a toy lasts, as in WorkerFight.voxels
	hit = math.max(hit, gap / K.Longest / bites) * (1 + Rules.toolPerk(Economy, tool, Rules.bestLevel(data)))
	return math.ceil(K.Falls / (hit * bites)) * gap
end

-- what the look of their stations adds to everything a crew earns
function WorkerPay.lift(data: any): number
	return 1 + ArcadeStages.bonus(data, "crew")
end

-- Coins a minute that this worker makes in a smash zone. `power` is what an ordinary toy of the player's
-- rarity takes to break, `rate` the player's sale bonus (1 for none).
function WorkerPay.minute(data: any, record: any, power: number, rate: number): number
	local tool = Tools.get(record.weapon) or Tools.get("fists")
	local stats: any = Workers.stats(record)
	local toy = ZoneLift.Seconds + lasts(data, tool, stats, power)
	local stroll = K.Stroll + K.Walks / stats.speed -- there, a while, and back
	local gold = math.min(1, K.Gold * stats.luck)
	local worth = Economy.Income[data.tier] * K.Pay * stats.pay * (1 + gold * (K.GoldPay - 1)) * rate * WorkerPay.lift(data)
	return worth * 60 / (toy + stroll / K.Toys)
end

-- What each worker made in `seconds` away, and all of it together. Whatever their job is, they work their
-- zones: there is no pad to help at and nobody hands them tickets.
function WorkerPay.away(data: any, seconds: number, power: number, rate: number): ({ Share }, number)
	local shares: { Share }, total = {}, 0
	if seconds < K.Away.Least then
		return shares, 0
	end
	local paid = math.min(seconds, K.Away.Most)
	for _, one in Workers.crew(data) do
		local coins = math.floor(WorkerPay.minute(data, one.worker, power, rate) * paid / 60)
		table.insert(shares, { id = one.id, coins = coins })
		total += coins
	end
	return shares, total
end

return WorkerPay
