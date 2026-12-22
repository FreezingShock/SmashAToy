--!strict
-- Hired helpers for a player's room: who they are, what they cost, what each level does, and the
-- pure rules for hiring. Server behaviour is in server/Crew.luau, the look in client/WorkerView.luau.
--
-- Hand play must stay the best paid and the most fun, so: a worker's parts and sales pay less
-- than yours, the Basher never finishes a toy, the Stocker only reloads toys you have already
-- won, the Core is always yours, and nothing works while you are offline.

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
	cost: number, -- hiring price; see Workers.cost for levels
	speed: { number }, -- walking speed in studs a second, by level
	work: { number }, -- seconds one job takes, by level
	rate: { number }?, -- share of full value kept, by level
	power: { number }?, -- Basher: multiple of the owner's hammer swing
	reach: { number }?, -- Sweeper: studs around the piece walked to
}

Workers.MaxLevel = 5
Workers.CostGrowth = 2.2 -- each level costs this much more than the one before
Workers.SmashFloor = 0.25 -- the Basher leaves this share of a toy's voxels for the player

-- Spare moments are spent at a worker smash station, breaking a small toy of the worker's own.
-- Each swing pays coins at once. The toy is a tier below your best and pays only a share of its
-- value, so your own pad stays the money maker.
Workers.Station = {
	-- who gets a station first when more are hired than there are stations
	order = { "basher", "cashier", "stocker", "sweeper" },
	share = { 0.25, 0.3, 0.35, 0.4, 0.5 }, -- of a toy's value, by the worker's level
	swing = { 3, 2.7, 2.4, 2.1, 1.8 }, -- seconds a swing, by level
	swings = 12, -- to break one toy
	rest = { 8, 10, 13, 16, 20 }, -- seconds before the next toy, by level: it keeps top crews in check
	-- a Sweeper with no station sweeps up after the others, for this much of one swing's pay
	scraps = 0.3,
}

Workers.List = {
	{
		id = "sweeper", name = "Dot", job = "Sweeper", about = "Sweeps loose parts into your bag",
		cast = "worker_collector", icon = "bag", hue = "cyan", tier = 1, cost = 250,
		speed = { 7, 8.5, 10, 11.5, 13 }, work = { 0.8, 0.7, 0.6, 0.5, 0.4 }, reach = { 3, 3.5, 4, 4.5, 5 },
	},
	{
		id = "cashier", name = "Sol", job = "Cashier", about = "Sells a full bag, keeping a small cut",
		cast = "worker_seller", icon = "coin", hue = "lime", tier = 2, cost = 600,
		speed = { 8, 8, 8, 8, 8 }, work = { 8, 7, 6, 5, 4 }, rate = { 0.8, 0.84, 0.88, 0.92, 0.95 },
	},
	{
		id = "basher", name = "Bo", job = "Basher", about = "Softens up toys. Leaves the finish to you",
		cast = "worker_smasher", icon = "hammer", hue = "red", tier = 2, cost = 1500,
		speed = { 7, 7.5, 8, 8.5, 9 }, work = { 3, 2.6, 2.3, 2, 1.7 }, rate = { 0.6, 0.65, 0.7, 0.75, 0.8 },
		power = { 0.4, 0.45, 0.5, 0.6, 0.7 },
	},
	{
		id = "stocker", name = "Kit", job = "Stocker", about = "Puts a toy you have won back on the pad",
		cast = "worker_stocker", icon = "claw", hue = "violet", tier = 3, cost = 5000,
		speed = { 8, 9, 10, 11, 12 }, work = { 20, 16, 13, 10, 8 }, rate = { 0.7, 0.75, 0.8, 0.85, 0.9 },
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
	-- rounded to the nearest 10 so the shop shows tidy numbers
	return math.floor(info.cost * Workers.CostGrowth ^ level / 10 + 0.5) * 10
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
