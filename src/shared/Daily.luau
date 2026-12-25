--!strict
-- Pure: the seven chests for coming back. One can be opened each day, in order; the third, sixth
-- and seventh hold a toy of a sure rarity. The day after the Prismatic Chest the row starts again. A missed day costs nothing: the next chest waits until the player is
-- back, so there is no streak to lose. The server pays (server/Features/Rewards); client/DailyWindow shows it.
--
-- Amounts are written and paid like the timed rewards' (shared/Rewards). Nothing in here is ever sold.
local Rarity = require(script.Parent.Rarity)
local Rewards = require(script.Parent.Rewards)
local Rules = require(script.Parent.Rules)
local Traits = require(script.Parent.Traits)

local Daily = {}

export type Day = {
	model: string, -- in Models/RewardModels
	name: string,
	contents: Rewards.Contents,
	toy: string?, -- also a toy, always of this rarity
	trait: boolean?, -- which always has a trait
}
export type Toy = { id: string, trait: string? }

Daily.Days = {
	{ model = "common", name = "Toybox Chest", contents = { income = 1.5, tickets = 1 } },
	{ model = "uncommon", name = "Mossy Chest", contents = { income = 2, tickets = 2 } },
	{ model = "epic", name = "Crystal Chest", toy = "Epic", contents = { income = 2.5, boosts = { { id = "luck", minutes = 10 } } } },
	{ model = "rare", name = "Tidal Chest", contents = { income = 3, tickets = 3 } },
	{ model = "mythic", name = "Ember Chest", contents = { income = 4, boosts = { { id = "power", minutes = 15 } } } },
	{ model = "legendary", name = "Royal Chest", toy = "Legendary", contents = { income = 5, tickets = 4 } },
	{ model = "prism", name = "Prismatic Chest", toy = "Divine", trait = true,
		contents = { income = 12, tickets = 8, boosts = { { id = "double", minutes = 30 }, { id = "luck", minutes = 30 } } } },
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

-- a number up to 2^32 turned into another that looks nothing like it
local function mix(n: number): number
	for _ = 1, 3 do
		n = bit32.bxor(n % 2 ^ 32, bit32.rshift(n % 2 ^ 32, 15)) * 48271 % 2 ^ 32
	end
	return bit32.bxor(n, bit32.rshift(n, 13))
end

-- The toys of the row on show, by day (false: none that day). They follow from the player and the row alone, so the
-- page can show the very toy that will come. `pools` is every toy's id by rarity (server/ClawGame.pools).
function Daily.toys(data: Rules.Data, today: number, userId: number, pools: { { string } }): { Toy | boolean }
	local row = data.dailyRow + (if data.dailyStep >= Daily.Last and Daily.ready(data, today) then 1 else 0)
	local out: { Toy | boolean } = {}
	for at, day in Daily.Days do
		local pool = if day.toy then pools[table.find(Rarity.Order, day.toy) :: number] else nil
		if not pool or #pool == 0 then
			out[at] = false
			continue
		end
		local seed = mix(mix(mix(math.abs(userId) % 2 ^ 32) + row) + at)
		out[at] = {
			id = pool[seed % #pool + 1],
			trait = if day.trait then Traits.sure(function()
				seed = mix(seed + 1)
				return seed / 2 ^ 32
			end) else nil,
		}
	end
	return out
end

-- Opens today's, once a day. Returns which one it was and what was in it, or nil. Its toy is not in the rows: the
-- server gives that (server/Features/Rewards).
function Daily.claim(data: Rules.Data, today: number): (number?, { Rewards.Row }?)
	if not Daily.ready(data, today) then
		return nil, nil
	end
	local at = Daily.opened(data, today) + 1
	local day = Daily.Days[at]
	if at == 1 and data.dailyStep >= Daily.Last then
		data.dailyRow += 1
	end
	data.dailyDay, data.dailyStep = today, at
	return at, Rewards.pay(data, day.contents)
end

return Daily
