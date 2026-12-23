-- lune run tests/drop_upgrade   (from the game folder)
-- Toy Drop's own upgrade board, through the real client: the path window, buying steps, the machine
-- turning into its next stage, and never getting ahead of the claw machine.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, shared = Arcade.check, Arcade.shared

local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local Drop, Economy, Morph, Rules = load("Drop"), load("Economy"), load("Morph"), load("Rules")

local game = Arcade.start()
game.enter()
local last, player, plot = game.last, game.player, game.plot
local machine, sign = plot:FindFirstChild("DropMachine"), plot:FindFirstChild("DropSign")
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]

local function standAt(model: any, prompt: string)
	local point = model:FindFirstChild("PromptPoint", true)
	game.goTo(point.Position)
	point:FindFirstChild(prompt).Triggered:Fire(player)
end

local function face(): any
	return sign:FindFirstChild("PriceGlow", true).Color
end
session.data.coins = 0
session.dirty = true
Mock.step(0.3)
local red = face()
session.data.coins = 1e6
session.dirty = true
standAt(sign, "DropUpgrade")
Mock.step(0.3)
check(red.R > red.G and face().G > face().R, "the price is red until it can be paid")
check(last.openDropPath and string.find(game.texts(), "TOY DROP", 1, true), "the board opens the path")
check(string.find(game.texts(), "LOCKED", 1, true), "rarities past the claw machine's are locked")
local path = Drop.upgradePath(session.data, Economy)
check(#path == 2, "a Common claw allows two steps")
game.click("Buy")
Mock.step(0.3)
check(session.data.dropStage == 2 and session.data.coins == 1e6 - path[1].cost and session.data.clawStage == 1, "one step for this machine alone")
check(machine:GetAttribute("Look") == "drop_common_1" and Mock.workspace:FindFirstChild("MachineMorph"), "the old machine crumbles first")
Mock.step(Morph.times(1).total + 0.5)
check(machine:GetAttribute("Look") == "drop_common_2" and not Mock.workspace:FindFirstChild("MachineMorph"), "the new one stands")
check(string.find(sign:GetAttribute("Look"), "COMMON II", 1, true), "and the board says so")
game.toServer:FireServer("dropUp")
Mock.step(Morph.times(2).total + 0.5)
check(session.data.dropStage == 3, "the third stage")
local coins = session.data.coins
game.toServer:FireServer("dropUp")
Mock.step(0.3)
check(session.data.coins == coins and session.data.dropTier == 1, "no further without a better claw")
game.toServer:FireServer("clawUp", Rules.clawPath(session.data, Economy)[3].index)
Mock.step(Morph.times(3).total + 0.5)
check(session.data.tier == 2 and #Drop.upgradePath(session.data, Economy) == 3, "a better claw opens the next rarity")
check(string.find(sign:GetAttribute("Look"), "UNCOMMON", 1, true), "on the board too")
game.toServer:FireServer("dropUp")
Mock.step(Morph.times(3).total + 0.5)
check(machine:GetAttribute("Look") == "drop_uncommon_1", "the machine changes rarity")
standAt(plot:FindFirstChild("CapsuleStand"), "Drop")
Mock.step(0.3)
game.click("Play")
Mock.step(0.3)
check(last.dropAim.tier == 2, "and drops that rarity's toys")

Arcade.done("Toy Drop upgrade")
