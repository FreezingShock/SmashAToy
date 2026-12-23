--!strict
-- Pure: the REWARDS window's rules. Eleven timed rewards for a day of play, what Roblox Plus members get, and
-- what friends are worth. The server (server/Features/Rewards) is the only one that pays; the screen
-- (client/RewardsWindow) reads the same numbers from here.
--
-- Coins grow with the player's newest claw machine, written as minutes of a player's income (Economy.price).
-- They are paid like a refund, not like earnings: standing around must not finish a rebirth goal. Capsules,
-- fuses and worker tickets are never in here, because those only come from playing (shared/Economy).
local Economy = require(script.Parent.Economy)
local Rules = require(script.Parent.Rules)

local Rewards = {}

export type Contents = { income: number, tickets: number?, boosts: { { id: string, minutes: number } }? }
export type Stage = {
	id: string, -- also its model in Models/RewardModels
	name: string,
	minutes: number, -- of play today before it opens
	rarity: string?, -- chests only
	contents: Contents,
}
export type Row = { kind: string, amount: number, boost: string? } -- "coins", "tickets", or minutes of a "boost"

Rewards.Stages = {
	{ id = "change", name = "Loose Change", minutes = 5, contents = { income = 0.3 } },
	{ id = "stacks", name = "Coin Stacks", minutes = 10, contents = { income = 0.4, tickets = 1 } },
	{ id = "crate", name = "Coin Crate", minutes = 15, contents = { income = 0.6 } },
	{ id = "truck", name = "Coin Truck", minutes = 20, contents = { income = 0.8, tickets = 1 } },
	{ id = "common", name = "Toybox Chest", minutes = 25, rarity = "Common",
		contents = { income = 1, boosts = { { id = "quick", minutes = 3 } } } },
	{ id = "uncommon", name = "Mossy Chest", minutes = 30, rarity = "Uncommon",
		contents = { income = 1.2, tickets = 1, boosts = { { id = "power", minutes = 3 } } } },
	{ id = "rare", name = "Tidal Chest", minutes = 40, rarity = "Rare",
		contents = { income = 1.5, tickets = 1, boosts = { { id = "double", minutes = 3 } } } },
	{ id = "epic", name = "Crystal Chest", minutes = 50, rarity = "Epic",
		contents = { income = 1.8, tickets = 1, boosts = { { id = "double", minutes = 5 } } } },
	{ id = "legendary", name = "Royal Chest", minutes = 60, rarity = "Legendary",
		contents = { income = 2.2, tickets = 2, boosts = { { id = "power", minutes = 10 } } } },
	{ id = "mythic", name = "Ember Chest", minutes = 70, rarity = "Mythic",
		contents = { income = 2.6, tickets = 2, boosts = { { id = "double", minutes = 10 } } } },
	{ id = "divine", name = "Skyborn Chest", minutes = 80, rarity = "Divine",
		contents = { income = 3.6, tickets = 3, boosts = { { id = "double", minutes = 15 }, { id = "power", minutes = 15 }, { id = "quick", minutes = 15 } } } },
} :: { Stage }
Rewards.Last = Rewards.Stages[#Rewards.Stages].minutes * 60 -- seconds until the last one

local DAY = 86400

Rewards.Friends = {
	sales = 0.1, -- more from every sale for each friend on the server
	most = 3, -- friends that count
	-- for a friend who had never played and came through an invite: both get this once the friend has played `after`
	invite = { income = 3, tickets = 3, boosts = { { id = "double", minutes = 10 } } } :: Contents,
	after = 300,
	invites = 5, -- friends a player is ever paid for
}

function Rewards.get(id: any): (Stage?, number)
	for i, stage in Rewards.Stages do
		if stage.id == id then
			return stage, i
		end
	end
	return nil, 0
end

-- the day a moment belongs to, the same for everyone: it changes at midnight UTC
function Rewards.day(now: number): number
	return math.floor(now / DAY)
end

-- seconds until the next one
function Rewards.untilDay(now: number): number
	return DAY - now % DAY
end

function Rewards.isReady(stage: Stage, clock: number, claimed: { [string]: boolean }): boolean
	return clock >= stage.minutes * 60 and not claimed[stage.id]
end

-- how many can be opened now, and the first of them
function Rewards.waiting(clock: number, claimed: { [string]: boolean }): (number, Stage?)
	local count, first = 0, nil :: Stage?
	for _, stage in Rewards.Stages do
		if Rewards.isReady(stage, clock, claimed) then
			count += 1
			first = first or stage
		end
	end
	return count, first
end

-- the next one the clock has not reached
function Rewards.coming(clock: number): Stage?
	for _, stage in Rewards.Stages do
		if clock < stage.minutes * 60 then
			return stage
		end
	end
	return nil
end

-- A new day starts the row again, but never throws away one that can be opened, and never cuts off a player in
-- the middle of it: `joined` is true for a save that was last played on another day. Returns whether it started again.
function Rewards.turn(data: Rules.Data, today: number, joined: boolean): boolean
	if data.rewardDay == today or Rewards.waiting(data.rewardClock, data.rewardClaimed) > 0 then
		return false
	end
	if data.rewardClock > 0 and not joined and data.rewardClock < Rewards.Last then
		return false
	end
	data.rewardDay, data.rewardClock, data.rewardClaimed = today, 0, {}
	return true
end

-- what is inside for a player on this rarity of claw machine
function Rewards.rows(contents: Contents, tier: number): { Row }
	local rows: { Row } = { { kind = "coins", amount = Economy.price(tier, contents.income) } }
	if contents.tickets then
		table.insert(rows, { kind = "tickets", amount = contents.tickets })
	end
	for _, boost in contents.boosts or {} do
		table.insert(rows, { kind = "boost", amount = boost.minutes, boost = boost.id })
	end
	return rows
end

-- puts them in the save
function Rewards.pay(data: Rules.Data, contents: Contents): { Row }
	local rows = Rewards.rows(contents, data.tier)
	for _, row in rows do
		if row.kind == "coins" then
			Rules.refund(data, row.amount)
		elseif row.kind == "tickets" then
			data.tickets = math.min(data.tickets + row.amount, Economy.Tickets.max)
		elseif row.boost then
			Rules.addBoost(data, row.boost, row.amount * 60)
		end
	end
	return rows
end

-- opens one, once. Nil when it is not ready.
function Rewards.claim(data: Rules.Data, id: any): { Row }?
	local stage = Rewards.get(id)
	if not stage or not Rewards.isReady(stage, data.rewardClock, data.rewardClaimed) then
		return nil
	end
	data.rewardClaimed[stage.id] = true
	return Rewards.pay(data, stage.contents)
end

-- more from every sale, with this many friends on the server
function Rewards.friendBonus(friends: number): number
	return Rewards.Friends.sales * math.min(friends, Rewards.Friends.most)
end

return Rewards
