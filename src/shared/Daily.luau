--!strict
-- Pure: the seven chests for coming back. One can be opened each day, in order; the seventh is the Prismatic Chest,
-- and the day after it the row starts again. A missed day costs nothing: the next chest waits until the player is
-- back, so there is no streak to lose. The server pays (server/Features/Rewards); client/DailyWindow shows it.
--
-- Amounts are written and paid like the timed rewards' (shared/Rewards). Nothing in here is ever sold.
local Rewards = require(script.Parent.Rewards)
local Rules = require(script.Parent.Rules)

local Daily = {}

export type Day = {
	model: string, -- in Models/RewardModels
	name: string,
	contents: Rewards.Contents,
	toy: boolean?, -- also a toy from the player's newest claw machine, always with a trait
}

Daily.Days = {
	{ model = "common", name = "Toybox Chest", contents = { income = 1 } },
	{ model = "uncommon", name = "Mossy Chest", contents = { income = 1.3, tickets = 1 } },
	{ model = "rare", name = "Tidal Chest", contents = { income = 1.6, boosts = { { id = "luck", minutes = 5 } } } },
	{ model = "epic", name = "Crystal Chest", contents = { income = 2, tickets = 2 } },
	{ model = "legendary", name = "Royal Chest", contents = { income = 2.5, boosts = { { id = "power", minutes = 10 } } } },
	{ model = "mythic", name = "Ember Chest", contents = { income = 3, tickets = 3 } },
	{ model = "prism", name = "Prismatic Chest", toy = true,
		contents = { income = 8, tickets = 5, boosts = { { id = "double", minutes = 30 }, { id = "luck", minutes = 30 } } } },
} :: { Day }
Daily.Last = #Daily.Days

-- `today` is Rewards.day: it changes at midnight UTC, for everyone at once
function Daily.ready(data: Rules.Data, today: number): boolean
	return data.dailyDay < today
end

-- how many of the row are open. A full row stays on show until the next day comes.
function Daily.opened(data: Rules.Data, today: number): number
	return if data.dailyStep >= Daily.Last and Daily.ready(data, today) then 0 else data.dailyStep
end

-- Opens today's, once a day. Returns which one it was and what was in it, or nil. The toy of the last one is not
-- in the rows: only the server can roll it, so it is marked as owed until there is a place for it.
function Daily.claim(data: Rules.Data, today: number): (number?, { Rewards.Row }?)
	if not Daily.ready(data, today) then
		return nil, nil
	end
	local at = Daily.opened(data, today) + 1
	local day = Daily.Days[at]
	data.dailyDay, data.dailyStep = today, at
	if day.toy then
		data.dailyToy = true
	end
	return at, Rewards.pay(data, day.contents)
end

return Daily
