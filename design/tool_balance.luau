-- lune run design/tool_balance         (from the game folder)
-- What each weapon really does: the game's own cuts and falling parts, on real toys of every rarity.
-- All weapons at one level, no traits, no boosts, no double hits.
local fs = require("@lune/fs")
local Mock = require("../tests/mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local _, _, shared = Mock.loadProject(root)
local function load(name)
	return Mock.require(shared:FindFirstChild(name))
end
local Breaking, Config, Cuts, Economy, Rules, Tools, VoxelGrid = load("Breaking"), load("Config"), load("Cuts"),
	load("Economy"), load("Rules"), load("Tools"), load("VoxelGrid")

local toys = {}
for _, module in shared:FindFirstChild("Toys"):GetChildren() do
	table.insert(toys, Mock.require(module))
end
table.sort(toys, function(a, b)
	return a.id < b.id
end)

-- the weapon level a player has about when they are on each rarity (design/economy_sim.py)
local LEVEL = { 4, 4, 5, 8, 12, 12, 13 }

local function smash(toy, tier, tool, size)
	local grid = VoxelGrid.new(toy)
	local n = Rules.voxelsPerSwing(Rules.toolDamage(Economy, tool, LEVEL[tier]), Breaking.power(toy, tier, nil, size), grid.total)
		* (tool.bites or 1)
	local hits, first = 0, nil
	local whole = grid.count - grid.coreCount
	while grid.count > grid.coreCount do
		-- a player aims at what is left, from where they stand
		local keys = grid:allKeys()
		local v = grid.cells[keys[math.random(#keys)]]
		local angle = math.random() * math.pi * 2
		local aim = { x = v.x, y = v.y, z = v.z, fromX = grid.gx / 2 + 30 * math.cos(angle), fromZ = grid.gz / 2 + 30 * math.sin(angle) }
		local each = n / (tool.bites or 1)
		for _ = 1, tool.bites or 1 do
			grid:remove(Cuts.pick(grid, tool.cut, aim, each, tool.shape, math.random))
			grid:remove(grid:floating())
		end
		hits += 1
		first = first or (whole - (grid.count - grid.coreCount)) / whole
		if tool.cooldown > 0 then
			break
		end
	end
	return hits, first
end

local every = tonumber((...)) or 4
local index = {}
for _, size in { "small", "plain", "colossal" } do
	print(`\n{size}: seconds to break alone (no recharge), or the share of the toy one use takes (recharging)`)
	print(string.format("%-18s %6s %7s %7s %7s %7s %7s %7s", "", "Common", "Uncomm", "Rare", "Epic", "Legend", "Mythic", "Divine"))
	for _, tool in Tools.List do
		local row = {}
		local logs, cells = 0, 0
		for tier = 1, 7 do
			math.randomseed(tier * 100 + 7)
			local sum, count = 0, 0
			for i = 1, #toys, every do
				local toy = toys[i]
				if Config.Rarity[toy.rarity].tier == tier then
					local hits, share = smash(toy, tier, tool, if size == "plain" then nil else size)
					sum += if tool.cooldown > 0 then share * 100 else hits * tool.interval
					count += 1
				end
			end
			if count > 0 then
				logs, cells = logs + math.log(sum / count), cells + 1
			end
			row[tier] = if count == 0 then "-" else string.format(if tool.cooldown > 0 then "%.0f%%" else "%.1f", sum / count)
		end
		print(string.format("%-18s %6s %7s %7s %7s %7s %7s %7s", tool.name, table.unpack(row)))
		index[tool.id] = (index[tool.id] or 0) + logs / cells / 3
	end
end

-- one number a weapon, over every cell above: smaller is faster for the first eight, bigger hits
-- harder for the recharging ones; "rate" is what a recharging weapon adds a second of recharge
print("")
for _, tool in Tools.List do
	local value = math.exp(index[tool.id])
	if tool.cooldown > 0 then
		print(string.format("%-18s $%-6d bite %3.0f%%  rate %.2f", tool.name, tool.cost, value,
			tool.power * (tool.bites or 1) / tool.cooldown))
	else
		print(string.format("%-18s $%-6d seconds %.2f", tool.name, tool.cost, value))
	end
end
