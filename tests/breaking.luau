-- lune run tests/breaking         (from the game folder)
-- Breaking power: rarity, materials, trait and size all count, and every toy can be broken with every tool.
local fs = require("@lune/fs")
local Mock = require("./mock")
local runs = require("./part")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

math.randomseed(7)
local _, _, shared = Mock.loadProject(root)
local function load(name)
	return Mock.require(shared:FindFirstChild(name))
end
local Breaking, Config, Cuts, Economy, Rules, Tools, Traits, VoxelGrid = load("Breaking"), load("Config"), load("Cuts"),
	load("Economy"), load("Rules"), load("Tools"), load("Traits"), load("VoxelGrid")

local toys = {}
for _, module in shared:FindFirstChild("Toys"):GetChildren() do
	table.insert(toys, Mock.require(module))
end
table.sort(toys, function(a, b)
	return a.id < b.id
end)
check(#toys >= 50, "all the toys load")

-- traits and sizes ------------------------------------------------------------
do
	local previous = 1
	for _, trait in Traits.List do
		local health = Economy.Traits[trait.id].health
		check(health and health > 1 and health >= previous, trait.id .. ": a rarer trait is never easier to break")
		previous = health
	end
end

-- rarity, trait and size ------------------------------------------------------
local hardestBelow, spread = 0, {}
for tier = 1, #Economy.ToyTiers do
	local lowest, highest = math.huge, 0
	for _, toy in toys do
		if Config.Rarity[toy.rarity].tier ~= tier then
			continue
		end
		local plain = Breaking.power(toy, tier)
		lowest, highest = math.min(lowest, plain), math.max(highest, plain)
		check(Breaking.power(toy, tier, "gone", "lost") == plain, toy.id .. ": unknown ids count as plain")
		for _, trait in Traits.List do
			check(Breaking.power(toy, tier, trait.id) > plain, `{toy.id}: {trait.id} is tougher than plain`)
		end
		check(Breaking.power(toy, tier, nil, "tiny") < plain and Breaking.power(toy, tier, nil, "colossal") > plain,
			toy.id .. ": size changes it")
	end
	check(lowest > hardestBelow, `every tier {tier} toy is tougher than every toy below it`)
	hardestBelow = highest
	spread[tier] = `{Economy.ToyTiers[tier].rarity} {lowest}-{highest}`
end

-- every toy can be broken -----------------------------------------------------
-- The server's hit, without the scenery: cut, drop what floats, until only the Core is left.
local function smash(toy, tier: number, tool, data, power: number): number?
	local grid = VoxelGrid.new(toy)
	local n = Rules.voxelsPerSwing(Rules.toolDamage(Economy, tool, Rules.toolLevel(data, tool.id)), power, grid.total)
	local hits = 0
	while grid.count - grid.coreCount > 0 do
		-- a player walks round the toy and aims where voxels are left
		local aim = { x = math.random(0, grid.gx), y = math.random(0, grid.gy), z = math.random(0, grid.gz),
			fromX = math.random(-20, 40), fromZ = math.random(-20, 40) }
		local before = grid.count
		grid:remove(Cuts.pick(grid, tool.cut, aim, n, tool.shape, math.random))
		grid:remove(grid:floating())
		hits += 1
		if grid.count == before and hits > 20000 then
			return nil
		end
	end
	return hits
end

-- the toughest version of each toy, with the biggest hammer, with every tool
local best = Rules.newData()
best.toolLevels = {}
for _, tool in Tools.List do
	best.toolLevels[tool.id] = #Economy.Weapon.cost
end
for i, toy in toys do
	if not runs(i) then
		continue
	end
	local tier = Config.Rarity[toy.rarity].tier
	local power = Breaking.power(toy, tier, "galaxy", "colossal")
	for _, tool in Tools.List do
		check(smash(toy, tier, tool, best, power), `{toy.id} can be broken with the {tool.id}`)
	end
end

-- each unlock is a step up: a dearer weapon never does less a second of swinging, or a second of recharge.
-- Cuts differ on top of this, so two can tie here (bat and drill); design/tool_balance smashes real toys
do
	local last = { [false] = 0, [true] = 0 }
	local dearest = table.clone(Tools.List)
	table.sort(dearest, function(a, b)
		return a.cost < b.cost
	end)
	for _, tool in dearest do
		if tool.cost > 0 then
			local waits = tool.cooldown > 0
			local rate = tool.power * (tool.bites or 1) / (if waits then tool.cooldown else tool.interval)
			check(rate >= last[waits] - 1e-9, tool.id .. " does less than a cheaper weapon")
			last[waits] = rate
		end
	end
end

-- a new player's hammer still gets through the first toys, whatever they rolled
local new = Rules.newData()
local hammer = Tools.get("hammer")
local worstPlain, worstRolled = 0, 0
for _, toy in toys do
	if toy.rarity == "Common" then
		local plain = smash(toy, 1, hammer, new, Breaking.power(toy, 1))
		local rolled = smash(toy, 1, hammer, new, Breaking.power(toy, 1, "galaxy", "colossal"))
		check(plain and rolled, toy.id .. " breaks with the first hammer")
		worstPlain, worstRolled = math.max(worstPlain, plain), math.max(worstRolled, rolled)
	end
end
check(worstPlain <= 12, "a first toy takes a handful of hits")

-- the estimate on the health bar (HitsLeft) against real smashing, from full and from halfway ------
local HitsLeft = load("HitsLeft")
for _, tool in Tools.List do
	local real, guessed = 0, 0
	for i = 1, #toys, 5 do
		local toy = toys[i]
		local grid = VoxelGrid.new(toy)
		local n = math.ceil((grid.count - grid.coreCount) / 14)
		local guesses, last = {}, math.huge
		while grid.count > grid.coreCount do
			local guess = HitsLeft.estimate(grid.count - grid.coreCount, n, tool.cut)
			check(guess >= 1 and guess <= last, `{toy.id}: the {tool.id} estimate went up after a hit`)
			last = guess
			table.insert(guesses, guess)
			-- players aim at what is left, from where they stand
			local keys = grid:allKeys()
			local v = grid.cells[keys[math.random(#keys)]]
			local angle = math.random() * math.pi * 2
			local aim = { x = v.x, y = v.y, z = v.z, fromX = grid.gx / 2 + 30 * math.cos(angle), fromZ = grid.gz / 2 + 30 * math.sin(angle) }
			grid:remove(Cuts.pick(grid, tool.cut, aim, n, tool.shape, math.random))
			grid:remove(grid:floating())
		end
		local half = math.ceil(#guesses / 2)
		real += #guesses + #guesses - half + 1
		guessed += guesses[1] + guesses[half]
	end
	check(math.abs(guessed / real - 1) < 0.2, `{tool.id}: the hits estimate is off by {math.round((guessed / real - 1) * 100)}%: measure its cut again`)
	print(string.format("%s hits estimate %+d%%", tool.id, math.round((guessed / real - 1) * 100)))
end
do
	-- the weapon, its level, a power boost and the breaking power all move it
	local data = Rules.newData()
	local state = { toolLevels = {}, tools = {}, store = { passes = {}, boosts = {} }, toy = { left = 1000, total = 1000, core = 0, power = 40 } }
	local base = HitsLeft.count(state, hammer) :: number
	state.toolLevels.hammer = #Economy.Weapon.cost
	check(HitsLeft.count(state, hammer) < base, "a better hammer takes fewer hits")
	state.toolLevels = {}
	check(HitsLeft.count(state, Tools.get("bat")) < base and HitsLeft.count(state, Tools.get("nunchucks")) > base, "the weapon in hand counts")
	state.store.boosts.power = 60
	check(HitsLeft.count(state, hammer) < base, "a power boost counts")
	state.toy.power = nil
	check(HitsLeft.count(state, hammer) == nil and HitsLeft.count({ toolLevels = {} }, hammer) == nil and data ~= nil, "no toy, no estimate")
end

print(table.concat(spread, ", "))
print(`first hammer on a Common: at most {worstPlain} hits plain, {worstRolled} as Colossal Galaxy`)
print(`breaking: {passed} checks passed`)
