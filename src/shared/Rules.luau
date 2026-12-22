--!strict
-- Pure game rules: saved data, money, upgrades and QTE judging. The server is the only writer.

local Rules = {}

export type Pad = { id: string, mult: number, removed: number, stocked: boolean? }
export type Data = {
	coins: number,
	bagValue: number,
	bagVoxels: number,
	upgrades: { hammer: number, claw: number, bag: number, buyer: number },
	tier: number,
	grabs: number,
	won: { [string]: number },
	pad: Pad?,
	tools: { [string]: boolean }, -- unlocked tools besides the hammer
	starter: boolean, -- the free first toy has been given
	workers: { [string]: number }, -- hired worker levels, by id
	resting: { [string]: boolean }, -- hired workers told to take a break
}

function Rules.newData(): Data
	return {
		coins = 0,
		bagValue = 0,
		bagVoxels = 0,
		upgrades = { hammer = 0, claw = 0, bag = 0, buyer = 0 },
		tier = 1,
		grabs = 0,
		won = {},
		pad = nil,
		tools = {},
		starter = false,
		workers = {},
		resting = {},
	}
end

-- Saved tables can be old or partial: keep only what has the right type and range.
function Rules.sanitize(saved: any, economy: any): Data
	local data = Rules.newData()
	if type(saved) ~= "table" then
		return data
	end
	local function number(value: any, fallback: number): number
		if type(value) == "number" and value == value and value >= 0 and value < 1e15 then
			return value
		end
		return fallback
	end
	data.coins = math.floor(number(saved.coins, 0))
	data.bagValue = number(saved.bagValue, 0)
	data.bagVoxels = math.floor(number(saved.bagVoxels, 0))
	data.grabs = math.floor(number(saved.grabs, 0))
	data.tier = math.clamp(math.floor(number(saved.tier, 1)), 1, #economy.ToyTiers)
	if type(saved.upgrades) == "table" then
		for key, level in data.upgrades :: any do
			local max = #economy.Upgrades[key].cost
			;(data.upgrades :: any)[key] = math.clamp(math.floor(number(saved.upgrades[key], level)), 0, max)
		end
	end
	if type(saved.won) == "table" then
		for id, count in saved.won do
			if type(id) == "string" then
				data.won[id] = math.floor(number(count, 0))
			end
		end
	end
	if type(saved.tools) == "table" then
		for id, owned in saved.tools do
			if type(id) == "string" and owned == true then
				data.tools[id] = true
			end
		end
	end
	data.starter = saved.starter == true
	-- unknown ids are kept, so a worker is not lost if it leaves the game for a while
	if type(saved.workers) == "table" then
		for id, level in saved.workers do
			if type(id) == "string" then
				data.workers[id] = math.clamp(math.floor(number(level, 0)), 0, 5)
			end
		end
	end
	if type(saved.resting) == "table" then
		for id, resting in saved.resting do
			if type(id) == "string" and resting == true then
				data.resting[id] = true
			end
		end
	end
	local pad = saved.pad
	if type(pad) == "table" and type(pad.id) == "string" then
		data.pad = { id = pad.id, mult = number(pad.mult, 1), removed = math.floor(number(pad.removed, 0)),
			stocked = pad.stocked == true or nil }
	end
	return data
end

local STAT_FIELD = { hammer = "damage", claw = "perfectWindow", bag = "capacity", buyer = "sellMultiplier" }

function Rules.stat(data: Data, economy: any, key: string): number
	local level = (data.upgrades :: any)[key]
	return economy.Upgrades[key][(STAT_FIELD :: any)[key]][level + 1]
end

function Rules.goodWindow(data: Data, economy: any): number
	return economy.Upgrades.claw.goodWindow[data.upgrades.claw + 1]
end

function Rules.nextCost(data: Data, economy: any, key: string): number?
	local upgrade = economy.Upgrades[key]
	if not upgrade then
		return nil
	end
	return upgrade.cost[(data.upgrades :: any)[key] + 1]
end

function Rules.buy(data: Data, economy: any, key: string): boolean
	local cost = Rules.nextCost(data, economy, key)
	if not cost or data.coins < cost then
		return false
	end
	data.coins -= cost
	;(data.upgrades :: any)[key] += 1
	return true
end

-- Tiers unlock in order.
function Rules.unlockTier(data: Data, economy: any, tier: number): boolean
	local info = economy.ToyTiers[tier]
	if tier ~= data.tier + 1 or not info or data.coins < info.unlockCost then
		return false
	end
	data.coins -= info.unlockCost
	data.tier = tier
	return true
end

-- Adds as much of a piece as the bag holds. Returns the voxels and value taken.
function Rules.collect(data: Data, economy: any, voxels: number, value: number): (number, number)
	local space = Rules.stat(data, economy, "bag") - data.bagVoxels
	if space <= 1e-6 or voxels <= 0 then
		return 0, 0
	end
	local taken = math.min(space, voxels)
	local takenValue = value * taken / voxels
	data.bagVoxels += taken
	if Rules.stat(data, economy, "bag") - data.bagVoxels < 1e-6 then
		data.bagVoxels = Rules.stat(data, economy, "bag") -- no floating point crumbs
	end
	data.bagValue += takenValue
	return taken, takenValue
end

-- Sum of the bonuses of every toy ever won. Ids that are no longer in the game are ignored, not removed.
function Rules.toyBonus(data: Data, economy: any, toys: { [string]: any }): number
	local bonus = 0
	for id, count in data.won do
		if count > 0 and toys[id] then
			bonus += economy.ToyBonus[toys[id].rarity] or 0
		end
	end
	return bonus
end

-- what one coin of part value is worth at the counter
function Rules.sellMultiplier(data: Data, economy: any, bonus: number?): number
	return Rules.stat(data, economy, "buyer") * (1 + (bonus or 0))
end

-- Sells the whole bag. Fractions of a coin stay in the bag for next time.
-- `share` is what the seller keeps for you: 1 at the counter, less through the Cashier.
function Rules.sell(data: Data, economy: any, bonus: number?, share: number?): number
	local multiplier = Rules.sellMultiplier(data, economy, bonus) * (share or 1)
	local earned = math.floor(data.bagValue * multiplier + 1e-6)
	data.coins += earned
	data.bagValue = math.max(0, data.bagValue - earned / multiplier)
	data.bagVoxels = 0
	return earned
end

-- value of one ordinary voxel, and of the whole hidden core
function Rules.toyValues(economy: any, tier: number, mult: number, total: number, coreTotal: number): (number, number)
	local value = economy.ToyTiers[tier].value * mult
	local ordinary = math.max(1, total - coreTotal)
	return value * (1 - economy.CoreShare) / ordinary, value * economy.CoreShare
end

function Rules.ownsTool(data: Data, tool: any): boolean
	return tool.cost == 0 or data.tools[tool.id] == true
end

function Rules.buyTool(data: Data, tool: any): boolean
	if Rules.ownsTool(data, tool) or data.coins < tool.cost then
		return false
	end
	data.coins -= tool.cost
	data.tools[tool.id] = true
	return true
end

-- voxels one hit removes; `power` is the tool's multiple of a hammer swing
function Rules.voxelsPerSwing(data: Data, economy: any, tier: number, total: number, power: number?): number
	local health = economy.ToyTiers[tier].health
	return math.max(1, math.floor(Rules.stat(data, economy, "hammer") * (power or 1) * total / health + 0.5))
end

function Rules.judge(errorSeconds: number?, perfect: number, good: number): string
	if not errorSeconds then
		return "Miss"
	end
	local off = math.abs(errorSeconds)
	if off <= perfect then
		return "Perfect"
	elseif off <= good then
		return "Good"
	end
	return "Miss"
end

function Rules.grade(economy: any, results: { string }, beats: number, firstGrab: boolean): (string, number)
	local score = 0
	for _, result in results do
		score += economy.Qte.points[result] or 0
	end
	local share = score / math.max(1, beats * economy.Qte.points.Perfect)
	for _, grade in economy.Qte.grades do
		if share >= grade.minShare - 0.005 then
			if grade.name == "Slip" and firstGrab and economy.Qte.firstGrabAlwaysWins then
				return "Win", 1
			end
			return grade.name, grade.multiplier
		end
	end
	return "Slip", 0.15
end

-- up to `slots` different entries of `list`, in the list's own order
function Rules.pickPrizes(list: { any }, slots: number, random: (number) -> number): { any }
	local left = {}
	for i = 1, #list do
		left[i] = i
	end
	while #left > slots do
		table.remove(left, random(#left))
	end
	local out = {}
	for _, i in left do
		table.insert(out, list[i])
	end
	return out
end

-- where prize `index` of `count` sits in the claw machine
function Rules.slotX(index: number, count: number, spacing: number): number
	return (index - (count + 1) / 2) * spacing
end

-- the prize the claw picks up when dropped at x
function Rules.nearestSlot(x: number, count: number, spacing: number): number
	local best, bestDistance = 1, math.huge
	for i = 1, count do
		local distance = math.abs(Rules.slotX(i, count, spacing) - x)
		if distance < bestDistance then
			best, bestDistance = i, distance
		end
	end
	return best
end

function Rules.storeStage(data: Data, stages: { number }): number
	local levels = data.tier - 1
	for _, level in data.upgrades :: any do
		levels += level
	end
	local stage = 0
	for i, needed in stages do
		if levels >= needed then
			stage = i
		end
	end
	return stage
end

function Rules.clawX(seconds: number, range: number, period: number): number
	return range * math.sin(seconds / period * 2 * math.pi)
end

return Rules
