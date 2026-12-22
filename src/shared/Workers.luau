--!strict
-- Hired helpers for a player's room: who they are, what they cost, what each level does, and the
-- pure rules for hiring. Server behaviour is in server/Crew.luau, the look in client/WorkerView.luau.
--
-- Hand play must stay the best paid and the most fun, so: a worker's parts and sales pay less
-- than yours, the Basher never finishes a toy, the Stocker only reloads toys you have already
-- won, the Core is always yours, and nothing works while you are offline.

local Economy = require(script.Parent.Economy)
local Tiers = require(script.Parent.Tiers)

local Workers = {}

export type Info = {
	id: string,
	name: string,
	job: string,
	about: string,
	cast: string, -- id in Models/Catalog
	icon: string,
	hue: string,
	tier: number, -- toy tier needed before hiring
	cost: number, -- hiring price
	weight: number, -- times Economy.WorkerPrice for each level after that
	speed: { number }, -- walking speed in studs a second, by level
	work: { number }, -- seconds one job takes, by level
	rate: { number }?, -- share of full value kept, by level
	power: { number }?, -- Basher: multiple of the owner's hammer swing
	reach: { number }?, -- Sweeper: studs around the piece walked to
}

Workers.MaxLevel = 10
Workers.SmashFloor = 0.25 -- the Basher leaves this share of a toy's voxels for the player

-- Spare moments are spent at a worker smash station, breaking a small toy of the worker's own.
-- Each swing pays coins at once. The toy is a tier below your best and pays only a share of its
-- value, so your own pad stays the money maker.
Workers.Station = {
	-- who gets a station first when more are hired than there are stations
	order = { "basher", "cashier", "stocker", "sweeper" },
	share = { 0.25, 0.27, 0.3, 0.32, 0.35, 0.37, 0.4, 0.45, 0.5, 0.5 }, -- of a toy's value, by the worker's level
	swing = { 3, 2.85, 2.7, 2.55, 2.4, 2.25, 2.1, 1.95, 1.8, 1.65 }, -- seconds a swing, by level
	swings = 12, -- to break one toy
	rest = { 8, 9, 10, 11.5, 13, 14.5, 16, 18, 20, 20 }, -- seconds before the next toy, by level: it keeps top crews in check
	-- a Sweeper with no station sweeps up after the others, for this much of one swing's pay
	scraps = 0.3,
	-- each tier gives a swing this chance to pay double
	lucky = 0.03,
}

Workers.List = {
	{
		id = "sweeper", name = "Dot", job = "Sweeper", about = "Sweeps loose parts into your bag",
		cast = "worker_collector", icon = "bag", hue = "cyan", tier = 1, cost = 250, weight = 0.6,
		speed = { 7, 7.75, 8.5, 9.25, 10, 10.75, 11.5, 12.25, 13, 13.75 }, work = { 0.8, 0.75, 0.7, 0.65, 0.6, 0.55, 0.5, 0.45, 0.4, 0.35 }, reach = { 3, 3.25, 3.5, 3.75, 4, 4.25, 4.5, 4.75, 5, 5.25 },
	},
	{
		id = "cashier", name = "Sol", job = "Cashier", about = "Sells a full bag, keeping a small cut",
		cast = "worker_seller", icon = "coin", hue = "lime", tier = 2, cost = 600, weight = 0.8,
		speed = { 8, 8, 8, 8, 8, 8, 8, 8, 8, 8 }, work = { 8, 7.5, 7, 6.5, 6, 5.5, 5, 4.5, 4, 3.5 }, rate = { 0.8, 0.82, 0.84, 0.86, 0.88, 0.9, 0.92, 0.935, 0.95, 0.96 },
	},
	{
		id = "basher", name = "Bo", job = "Basher", about = "Softens up toys. Leaves the finish to you",
		cast = "worker_smasher", icon = "hammer", hue = "red", tier = 2, cost = 1500, weight = 1,
		speed = { 7, 7.25, 7.5, 7.75, 8, 8.25, 8.5, 8.75, 9, 9.25 }, work = { 3, 2.8, 2.6, 2.45, 2.3, 2.15, 2, 1.85, 1.7, 1.55 }, rate = { 0.6, 0.625, 0.65, 0.675, 0.7, 0.725, 0.75, 0.775, 0.8, 0.825 },
		power = { 0.4, 0.425, 0.45, 0.475, 0.5, 0.55, 0.6, 0.65, 0.7, 0.75 },
	},
	{
		id = "stocker", name = "Kit", job = "Stocker", about = "Puts a toy you have won back on the pad",
		cast = "worker_stocker", icon = "claw", hue = "violet", tier = 3, cost = 5000, weight = 1.2,
		speed = { 8, 8.5, 9, 9.5, 10, 10.5, 11, 11.5, 12, 12.5 }, work = { 20, 18, 16, 14.5, 13, 11.5, 10, 9, 8, 7 }, rate = { 0.7, 0.725, 0.75, 0.775, 0.8, 0.825, 0.85, 0.875, 0.9, 0.925 },
	},
} :: { Info }

local byId: { [string]: Info } = {}
for _, info in Workers.List do
	byId[info.id] = info
end

function Workers.get(id: any): Info?
	return byId[id]
end

-- 0 means not hired
function Workers.level(data: any, id: string): number
	return data.workers[id] or 0
end

-- price of the next level, or nil at the top
function Workers.cost(id: string, level: number): number?
	local info = byId[id]
	if not info or level >= Workers.MaxLevel then
		return nil
	end
	if level == 0 then
		return info.cost
	end
	local at = Economy.WorkerPrice[level]
	return Economy.price(at[1], at[2] * info.weight)
end

-- the chance that a station swing pays double at this level
function Workers.lucky(level: number): number
	return Workers.Station.lucky * Tiers.of(level, Workers.MaxLevel)
end

-- coins a minute a worker makes at a station, for a player whose best rarity is `tier`
function Workers.perMinute(level: number, tier: number): number
	local S = Workers.Station
	local seconds = S.swings * S.swing[level] + S.rest[level]
	return Economy.ToyTiers[math.max(1, tier - 1)].value * S.share[level] * (1 + Workers.lucky(level)) * 60 / seconds
end

function Workers.step(data: any, id: string): any
	return {
		level = Workers.level(data, id),
		max = Workers.MaxLevel,
		cost = function(level)
			return Workers.cost(id, level)
		end,
		set = function(level)
			data.workers[id] = level
		end,
	}
end

-- which station each hired, working worker has: { [id] = 1..count }
function Workers.stations(data: any, count: number): { [string]: number }
	local out, nextFree = {}, 1
	for _, id in Workers.Station.order do
		if nextFree <= count and Workers.level(data, id) > 0 and not data.resting[id] then
			out[id] = nextFree
			nextFree += 1
		end
	end
	return out
end

-- hires or levels up; returns false when locked, maxed or too dear
function Workers.buy(data: any, id: string): boolean
	local info = byId[id]
	if not info then
		return false
	end
	local level = Workers.level(data, id)
	local cost = Workers.cost(id, level)
	if not cost or data.coins < cost or (level == 0 and data.tier < info.tier) then
		return false
	end
	data.coins -= cost
	data.workers[id] = level + 1
	return true
end

return Workers
