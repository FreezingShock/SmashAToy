--!strict
-- The Supply Counter: claw tickets, capsules, fuses and worker tickets for coins, so the workers have
-- something to play with. Pure, so the server and the screen decide the same way. Numbers: Economy.Supplies.
--
-- `data` is the save or the client's copy of the state: both have the counts, the machines' levels,
-- supplyWindow and supplyBought.

local Builds = require(script.Parent.Builds)
local Economy = require(script.Parent.Economy)
local Pool = require(script.Parent.Pool)

local S = Economy.Supplies

local Supplies = {}

export type Item = {
	id: string,
	name: string,
	icon: string,
	count: string, -- the saved count it adds to
	needs: string, -- the build it is for
	missing: string, -- what to say without it
	odds: string, -- the window that shows what a play of it can give
}

Supplies.List = {
	{ id = "ticket", name = "Claw Ticket", icon = "ticket", count = "tickets", needs = "claw", missing = "Build the Claw Machine", odds = "machine" },
	{ id = "capsule", name = "Capsule", icon = "capsule", count = "capsules", needs = "drop", missing = "Build Toy Drop", odds = "drop" },
	{ id = "fuse", name = "Fuse", icon = "fuse", count = "fuses", needs = "cannon", missing = "Build the Toy Cannon", odds = "cannon" },
	{ id = "worker", name = "Worker Ticket", icon = "worker_ticket", count = "workerTickets", needs = "chute", missing = "Build the Worker Chute", odds = "chute" },
} :: { Item }

local byId: { [string]: Item } = {}
for _, item in Supplies.List do
	byId[item.id] = item
end

function Supplies.get(id: any): Item?
	return if type(id) == "string" then byId[id] else nil
end

function Supplies.open(data: any, id: string): boolean
	if id == "fuse" then
		return data.cannonTier > 0 -- also in a save from before the build buttons
	end
	return byId[id] ~= nil and Builds.has(data, byId[id].needs)
end

function Supplies.price(data: any, id: string): number
	if id == "worker" then
		return Economy.price(math.max(data.tier, S.workerFloor), S.workerMinutes)
	end
	local tier, stage = data.tier, data.clawStage
	if id == "capsule" then
		tier, stage = data.dropTier, data.dropStage
	elseif id == "fuse" then
		-- not built yet: shown at the claw machine's level
		if data.cannonTier > 0 then
			tier, stage = data.cannonTier, data.cannonStage
		end
	end
	return S.plays * Pool.price(Economy, tier, stage)
end

-- the shelf is filled again at fixed times, the same for everyone
function Supplies.window(now: number): number
	return math.floor(now / S.every)
end

function Supplies.refillIn(now: number): number
	return S.every - math.floor(now) % S.every
end

function Supplies.left(data: any, id: string, now: number): number
	local bought = if data.supplyWindow == Supplies.window(now) then data.supplyBought[id] or 0 else 0
	return math.max(0, (S :: any)[id].stock - bought)
end

function Supplies.held(data: any, id: string): number
	return data[byId[id].count]
end

function Supplies.hold(id: string): number
	return (S :: any)[id].hold
end

-- Why it cannot be bought now, or nil: "closed", "soldOut", "full" or "coins". `spend` is the coins this
-- player may use here: all of them, or only the earned ones for one Roblox restricts.
function Supplies.blocked(data: any, id: string, now: number, spend: number): string?
	if not Supplies.open(data, id) then
		return "closed"
	elseif Supplies.left(data, id, now) < 1 then
		return "soldOut"
	elseif Supplies.held(data, id) >= Supplies.hold(id) then
		return "full"
	elseif spend < Supplies.price(data, id) then
		return "coins"
	end
	return nil
end

-- the coins a player may use: a restricted one never the bought ones
function Supplies.spendable(data: any, restricted: boolean): number
	return if restricted then data.coins - math.min(data.paidCoins, data.coins) else data.coins
end

-- Buys one. Returns nil and the price, or why not.
function Supplies.buy(data: any, id: any, now: number, restricted: boolean): (string?, number?)
	local item = Supplies.get(id)
	if not item then
		return "closed", nil
	end
	local why = Supplies.blocked(data, item.id, now, Supplies.spendable(data, restricted))
	if why then
		return why, Supplies.price(data, item.id)
	end
	local price = Supplies.price(data, item.id)
	local window = Supplies.window(now)
	if data.supplyWindow ~= window then
		data.supplyWindow, data.supplyBought = window, {}
	end
	data.supplyBought[item.id] = (data.supplyBought[item.id] or 0) + 1
	-- earned coins are spent first (Rules.earn), so what was bought never grows
	data.coins -= price
	data.paidCoins = math.min(data.paidCoins, data.coins)
	data[item.count] += 1
	return nil, price
end

-- changes whenever anything the window shows of the shelf does
function Supplies.sign(data: any): string
	local parts = { data.supplyWindow or 0, data.tickets or 0, data.capsules or 0, data.fuses or 0, data.workerTickets or 0 }
	for _, item in Supplies.List do
		table.insert(parts, (data.supplyBought or {})[item.id] or 0)
	end
	return table.concat(parts, "|")
end

return Supplies
