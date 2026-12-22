-- What a new player begins with (Economy.Start), and how a save from before is raised to it.
local Arcade = require("./arcade")
local check = Arcade.check
local Mock = require("./mock")

local Economy = Mock.require(Arcade.shared:FindFirstChild("Economy"))
for key, value in Mock.newPlayer do
	Economy.Start[key] = value
end
local Rules = Arcade.load("Rules")

local data = Rules.newData()
check(data.coins == 50 and data.toolLevels.hammer == 4 and data.upgrades.magnet == 3, "a new player starts ahead")
check(Rules.neverPlayed(data), "and still counts as never played")
check(Rules.spent(data, Economy) == 0, "starting levels were not paid for")
check(Rules.storeStage(data, { 1 }) == 0, "and do not decorate the store")

local common = Economy.ToyTiers[1]
check(Economy.Upgrades.bag.capacity[1] >= 2 * common.voxels, "the first bag holds two Common toys")
check(Economy.Upgrades.bag.capacity[1] < Economy.ColossalBulk * common.voxels, "but not a Colossal one")
check(2 * Economy.Weapon.damage[data.toolLevels.hammer + 1] >= common.health, "a plain Common breaks in two hits")

local old = Rules.load({ version = Rules.VERSION, coins = 7, toolLevels = { hammer = 1 }, upgrades = { magnet = 1 } }, Economy)
check(old.coins == 7, "an old save gets no coins")
check(old.toolLevels.hammer == 4 and old.upgrades.magnet == 3, "but is raised to the starting levels")
local far = Rules.load({ version = Rules.VERSION, toolLevels = { hammer = 9 }, upgrades = { magnet = 8 } }, Economy)
check(far.toolLevels.hammer == 9 and far.upgrades.magnet == 8, "and nothing higher is lowered")

Arcade.done("starting kit")
