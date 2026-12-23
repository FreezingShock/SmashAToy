--!strict
-- The collection book: which sets exist, what counts as found and what each set pays.
-- Pure data and rules, shared by the server (which pays) and the client (which draws).
-- A new kind of thing to collect (pets, say) is one more set in Codex.build.

local Charms = require(script.Parent.Charms)

local Codex = {}

export type Entry = {
	id: string,
	name: string,
	rarity: string?,
}

export type Milestone = {
	id: string, -- saved in data.claimed, so never rename one
	need: number,
	coins: number,
}

export type Set = {
	id: string,
	category: string, -- "toys", "tools", "machines" or "charms"
	name: string, -- reads after a number: "2 more Rare toys"
	rarity: string?,
	tier: number, -- the claw shelf that has to be open, 1 for everything else
	entries: { Entry },
	milestones: { Milestone },
}

-- what the player has, straight from the saved data
export type Progress = {
	won: { [string]: number },
	tools: { [string]: boolean },
	seen: { [string]: boolean },
	claimed: { [string]: boolean },
	charms: { [string]: boolean }?,
}

export type Next = { set: Set, milestone: Milestone, missing: number }

local function set(id: string, category: string, name: string, tier: number, entries: { Entry }, coins: { number }): Set
	return {
		id = id,
		category = category,
		name = name,
		tier = tier,
		entries = entries,
		-- one reward half way, one for the whole set
		milestones = {
			{ id = id .. ":half", need = math.ceil(#entries / 2), coins = coins[1] },
			{ id = id .. ":full", need = #entries, coins = coins[2] },
		},
	}
end

-- `toys` is every toy table, `tools` is Tools.List and `models` is Catalog.List
function Codex.build(economy: any, toys: { any }, tools: { any }, models: { any }): { Set }
	local out: { Set } = {}
	for tier, info in economy.ToyTiers do
		local entries: { Entry } = {}
		for _, toy in toys do
			if toy.rarity == info.rarity then
				table.insert(entries, { id = toy.id, name = toy.name, rarity = toy.rarity })
			end
		end
		table.sort(entries, function(a, b)
			return a.name < b.name
		end)
		if #entries > 0 then
			local made = set("toys:" .. info.rarity, "toys", info.rarity .. " toys", tier, entries,
				economy.CodexRewards.toys[info.rarity])
			made.rarity = info.rarity
			table.insert(out, made)
		end
	end

	local owned: { Entry } = {}
	for _, tool in tools do
		table.insert(owned, { id = tool.id, name = tool.name })
	end
	table.insert(out, set("tools", "tools", "tools", 1, owned, economy.CodexRewards.tools))

	local machines: { Entry } = {}
	for _, model in models do
		-- the starter cabinet and one claw machine per rarity
		if model.kind == "claw" or (model.kind == "clawstage" and string.match(model.id, "_1$")) then
			table.insert(machines, { id = model.id, name = (string.gsub(model.name, " I$", "")), rarity = model.rarity })
		end
	end
	table.insert(out, set("machines", "machines", "machines", 1, machines, economy.CodexRewards.machines))

	-- a row of charms pays once, when it is full
	for tier, row in Charms.Rows do
		local entries: { Entry } = {}
		for i, charm in row.charms do
			entries[i] = { id = charm.id, name = charm.name, rarity = row.rarity }
		end
		local id = "charms:" .. row.rarity
		table.insert(out, { id = id, category = "charms", name = row.name .. " charms", rarity = row.rarity, tier = tier, entries = entries,
			milestones = { { id = id .. ":full", need = #entries, coins = economy.Charms.coins[row.rarity] } } })
	end
	return out
end

function Codex.has(progress: Progress, category: string, id: string): boolean
	if category == "toys" then
		return (progress.won[id] or 0) > 0
	elseif category == "tools" then
		-- everyone has their hands and starts with the hammer; neither is written to the save
		return id == "fists" or id == "hammer" or progress.tools[id] == true
	end
	if category == "charms" then
		return progress.charms ~= nil and progress.charms[id] == true
	end
	return progress.seen[id] == true
end

function Codex.count(progress: Progress, group: Set): number
	local found = 0
	for _, entry in group.entries do
		if Codex.has(progress, group.category, entry.id) then
			found += 1
		end
	end
	return found
end

function Codex.ready(progress: Progress, group: Set, milestone: Milestone): boolean
	return not progress.claimed[milestone.id] and Codex.count(progress, group) >= milestone.need
end

-- how many rewards are waiting to be collected
function Codex.waiting(progress: Progress, sets: { Set }): number
	local waiting = 0
	for _, group in sets do
		for _, milestone in group.milestones do
			if Codex.ready(progress, group, milestone) then
				waiting += 1
			end
		end
	end
	return waiting
end

-- Marks a reward as collected and returns its coins, or nil if it is not ready.
function Codex.claim(progress: Progress, sets: { Set }, id: string): number?
	for _, group in sets do
		for _, milestone in group.milestones do
			if milestone.id == id then
				if not Codex.ready(progress, group, milestone) then
					return nil
				end
				progress.claimed[id] = true
				return milestone.coins
			end
		end
	end
	return nil
end

-- The reward to point the player at: a waiting one first, then whichever needs the fewest
-- finds among the sets they can work on now. Charms turn up by luck, so they are never a goal. nil once everything is collected.
function Codex.next(progress: Progress, sets: { Set }, tier: number): Next?
	local best: Next? = nil
	for _, group in sets do
		local found = Codex.count(progress, group)
		for _, milestone in group.milestones do
			if progress.claimed[milestone.id] then
				continue
			end
			local missing = math.max(0, milestone.need - found)
			if missing > 0 and (group.tier > tier or group.category == "charms") then
				continue
			end
			if not best or missing < best.missing then
				best = { set = group, milestone = milestone, missing = missing }
			end
		end
	end
	return best
end

return Codex
