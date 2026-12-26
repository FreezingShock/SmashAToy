-- What a new player begins with (Economy.Start), and how a save below it is raised to it.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local check = Arcade.check
local Mock = require("./mock")

local Economy = Mock.require(Arcade.shared:FindFirstChild("Economy"))
for key, value in Mock.newPlayer do
	Economy.Start[key] = value
end
local Rules = Arcade.load("Rules")

local data = Rules.newData()
check(data.coins == 500 and data.toolLevels.hammer == 4 and data.upgrades.magnet == 3, "a new player starts ahead")
check(Rules.neverPlayed(data), "and still counts as never played")
check(Rules.spent(data, Economy) == 0, "starting levels were not paid for")
check(Rules.storeStage(data, { 1 }) == 0, "and do not decorate the store")

local common = Economy.ToyTiers[1]
check(Economy.Upgrades.bag.capacity[1] >= 2 * common.voxels, "the first bag holds two Common toys")
check(Economy.Upgrades.bag.capacity[1] < Economy.ColossalBulk * common.voxels, "but not a Colossal one")
-- wherever the first swing lands, the free first toy survives it
local Breaking, Cuts, Grid, Tools = Arcade.load("Breaking"), Arcade.load("Cuts"), Arcade.load("VoxelGrid"), Arcade.load("Tools")
local toy
for _, module in Arcade.shared:FindFirstChild("Toys"):GetChildren() do
	if Mock.require(module).id == Economy.Start.toy then
		toy = Mock.require(module)
	end
end
check(toy and toy.rarity == "Common", "the starter toy is a Common")
local probe = Grid.new(toy)
local n = Rules.voxelsPerSwing(Rules.toolDamage(Economy, Tools.get("hammer"), data.toolLevels.hammer), Breaking.power(toy, 1), probe.total)
local survived = true
for x = 0.5, probe.gx do
	for y = 0.5, probe.gy do
		for z = 0.5, probe.gz do
			local grid = Grid.new(toy)
			grid:remove(Cuts.pick(grid, nil, { x = x, y = y, z = z, dx = 0, dy = 0, dz = 1 }, n, { 1, 1, 1 }, math.random))
			grid:remove(grid:floating())
			survived = survived and grid.count > grid.coreCount
		end
	end
end
check(survived, "no single hit finishes the first toy")

-- the free toy has its own pacing: about 7 hits, each chunk bigger, then the rest at once
local Starter = Arcade.load("Starter")
local damage = Rules.toolDamage(Economy, Tools.get("hammer"), data.toolLevels.hammer)
check(Starter.pace(data, toy) == "first", "the free toy is the starter")
local function paced(pace: string, which: any): number
	local grid = Grid.new(which)
	local ordinary, hits, last = grid.total - grid.coreCount, 0, 0
	while grid.count > grid.coreCount do
		local left = grid.count - grid.coreCount
		local taken = Starter.voxels(pace, damage, grid.total, left, ordinary)
		check(taken >= last or taken == left, "each hit takes more than the one before")
		last = taken
		local aim = { x = math.random() * grid.gx, y = math.random() * grid.gy, z = 0, dx = 0, dy = 0, dz = 1 }
		grid:remove(Cuts.pick(grid, "ball", aim, taken, { 1, 1, 1 }, math.random))
		grid:remove(grid:floating())
		hits += 1
	end
	return hits
end
for _ = 1, 40 do
	local hits = paced("first", toy)
	check(hits >= 5 and hits <= 8, "the first toy takes 6 to 8 hits, got " .. hits)
end

-- the first Common won from the claw lasts about 5 hits (an ordinary one dies in 2), later ones do not
data.won = { [toy.id] = 1 }
check(Starter.pace(data, toy) == "prize", "the first prize is paced")
check(Starter.pace(data, { id = "x", rarity = "Uncommon" }) == nil, "only a Common")
data.won = { [toy.id] = 2 }
check(Starter.pace(data, toy) == nil, "a second win is ordinary")
data.won = { [toy.id] = 1, x = 1 }
check(Starter.pace(data, toy) == nil, "and so is a second toy")
data.won = {}
for _, module in Arcade.shared:FindFirstChild("Toys"):GetChildren() do
	local which = Mock.require(module)
	if which.rarity == "Common" then
		local sum = 0
		for _ = 1, 20 do
			local hits = paced("prize", which)
			check(hits >= 3 and hits <= 6, `{which.id} as a first prize took {hits} hits`)
			sum += hits
		end
		check(sum / 20 >= 4 and sum / 20 <= 6, `{which.id} as a first prize averages {sum / 20}`)
	end
end

-- a new ProfileStore profile is {}, not nil
local joined = Rules.load({}, Economy)
check(joined.coins == 500 and Rules.neverPlayed(joined), "an empty profile begins as a new player")
check(Rules.load({ version = Rules.VERSION, coins = 0, starter = true }, Economy).coins == 0, "a player who has started is not topped up")

local old = Rules.load({ version = Rules.VERSION, coins = 7, toolLevels = { hammer = 1 }, upgrades = { magnet = 1 } }, Economy)
check(old.coins == 7, "a saved player gets no coins")
check(old.toolLevels.hammer == 4 and old.upgrades.magnet == 3, "and is raised to the starting levels")
local far = Rules.load({ version = Rules.VERSION, toolLevels = { hammer = 9 }, upgrades = { magnet = 8 } }, Economy)
check(far.toolLevels.hammer == 9 and far.upgrades.magnet == 8, "and nothing higher is lowered")

-- and through a real join on the server: coins and the free first toy
local Mock = require("./mock")
local ToyPad = Mock.require(Arcade.server:FindFirstChild("ToyPad"))
local Loose = Mock.require(Arcade.server:FindFirstChild("Loose"))
local set, session = ToyPad.set, nil
ToyPad.set = function(s, ...)
	session = s
	return set(s, ...)
end
local game = Arcade.start()
game.enter()
check(game.last.state.coins == 500 and game.last.state.pad ~= nil, "a new player joins with coins and a toy")

-- the first toy's parts fly into the bag by themselves, Core and all, from across the Arcade
game.rootPart.CFrame = roblox.CFrame.new(game.find("PadTop").Position + roblox.Vector3.new(0, 2, 30))
ToyPad.finish(session)
Mock.step(1)
check(session.data.bagVoxels == 0, "not while the break is still being shown")
Mock.step(5)
check(session.data.bagVoxels > 0 and select(1, Loose.drain(session.player)) == 0, "the first toy's Core is not collected for a new player")

-- and no sale takes a button: walking up to the counter is enough, once a visit
local sellPoint = game.find("SellPoint")
check(not session.data.sold and session.data.bagValue >= 1, "parts to sell and nothing sold yet")
local before = session.data.coins
game.goTo(sellPoint.Position)
Mock.step(0.5)
check(session.data.sold and session.data.coins > before and session.data.bagVoxels == 0, "walking up to the counter makes the first sale")
session.data.bagVoxels, session.data.bagValue = 10, 10
before = session.data.coins
Mock.step(0.5)
check(session.data.coins == before and session.data.bagVoxels == 10, "standing there does not sell again")
game.goTo(sellPoint.Position + roblox.Vector3.new(30, 0, 0))
Mock.step(0.5)
game.goTo(sellPoint.Position)
Mock.step(0.5)
check(session.data.coins > before and session.data.bagVoxels == 0, "walking up again sells")

Arcade.done("starting kit")
