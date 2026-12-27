--!strict
-- Pure: which of a player's weapons have grown too weak to stay on the hotbar. A weapon is rested when
-- it does under a sixth of what the best one does AND would barely dent the toys they usually put on
-- the pad. It stays owned and in ITEMS; one the player takes back out there is kept on the hotbar.
-- `data` is the save: tools, toolLevels, workers, `usual` (the last toys' breaking power) and `pinned`.
local Shared = script.Parent
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local Tools = require(Shared.Tools)
local WorkerJobs = require(Shared.WorkerJobs)

local Loadout = {}

Loadout.Remembered = 5 -- toys that make up "usual"
Loadout.Window = 5 -- seconds of use a weapon is measured over, so ones that recharge are judged fairly
-- rested under `share` of the best and under `toy` of a usual toy; back above either of the other pair,
-- which is wider so that a weapon on the line does not come and go
Loadout.Rest = { share = 1 / 6, toy = 0.5 }
Loadout.Return = { share = 1 / 5, toy = 0.7 }

-- a toy came onto the pad: remember how tough it was
function Loadout.saw(data: any, power: number)
	local usual = data.usual
	if power > 0 and usual[#usual] ~= power then -- the same toy set down again counts once
		table.insert(usual, power)
		while #usual > Loadout.Remembered do
			table.remove(usual, 1)
		end
	end
end

-- the middle one, so one Colossal or Divine toy does not count for all; nil before any toy
function Loadout.usual(data: any): number?
	local sorted = {}
	for _, power in data.usual do
		if type(power) == "number" and power > 0 then
			table.insert(sorted, power)
		end
	end
	table.sort(sorted)
	return sorted[math.ceil(#sorted / 2)]
end

-- damage a weapon does in Window seconds of use, with its level and its tier's perk
function Loadout.strength(data: any, tool: any): number
	local level = Rules.toolLevel(data, tool.id)
	local double, left = Rules.toolPerk(Economy, tool, level)
	local uses = 1 + math.floor(Loadout.Window / math.max(tool.interval, tool.cooldown * left) + 1e-6)
	return Rules.toolDamage(Economy, tool, level) * (tool.bites or 1) * (1 + double) * uses
end

-- `before` is the last answer. Returns the rested ids, and the weapon to hold in place of one of them:
-- the strongest that never recharges, or the strongest of all. The fists are the empty hands: always there.
function Loadout.rest(data: any, before: { [string]: boolean }?): ({ [string]: boolean }, string?)
	local strength: { [string]: number } = {}
	local best, strongest, steady = 0, nil :: string?, nil :: string?
	local steadyAt = 0
	for _, tool in Tools.List do
		if not tool.bare and Rules.ownsTool(data, tool) and not WorkerJobs.lent(data, tool.id) then
			local value = Loadout.strength(data, tool)
			strength[tool.id] = value
			if value > best then
				best, strongest = value, tool.id
			end
			if tool.cooldown == 0 and value > steadyAt then
				steadyAt, steady = value, tool.id
			end
		end
	end
	local rested: { [string]: boolean } = {}
	local usual = Loadout.usual(data)
	if not usual then
		return rested, strongest
	end
	local harder = Rules.harder(data)
	for id, value in strength do
		local line = if before and before[id] then Loadout.Return else Loadout.Rest
		if data.pinned[id] ~= true and value < best * line.share and value * harder < usual * line.toy then
			rested[id] = true
		end
	end
	return rested, if steady and not rested[steady] then steady else strongest
end

return Loadout
