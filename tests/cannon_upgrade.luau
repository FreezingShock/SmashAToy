-- lune run tests/cannon_upgrade   (from the game folder)
-- The Toy Cannon's upgrade board, through the real client: locked until a Mythic claw machine, building the
-- cannon, buying its steps, fuses only once it stands, and what a save keeps.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, shared = Arcade.check, Arcade.shared

local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local Cannon, Economy, Morph = load("Cannon"), load("Economy"), load("Morph")
local RULES = Economy.Cannon

local game = Arcade.start()
game.enter()
local last, player, plot = game.last, game.player, game.plot
local machine, sign = plot:FindFirstChild("CannonMachine"), plot:FindFirstChild("CannonSign")
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
local data = session.data

local function use(model: any, prompt: string)
	table.clear(last)
	local point = model:FindFirstChild("PromptPoint", true)
	game.goTo(point.Position)
	Mock.workspace.CurrentCamera.CFrame = machine:GetAttribute("Origin")
	point:FindFirstChild(prompt).Triggered:Fire(player)
	Mock.step(0.3)
end
local function sync()
	session.dirty = true
	Mock.step(0.3)
end

check(machine:GetAttribute("Look") == "cannon_covered", "a new player's cannon is under a cover")
check(not game.gui:FindFirstChild("Fuses", true).Visible, "and no fuse counter shows")
use(sign, "CannonUpgrade")
check(last.openCannonPath and string.find(game.texts(), "TOY CANNON", 1, true), "its board opens the path")
check(string.find(game.texts(), "LOCKED", 1, true) and string.find(game.texts(), "Mythic", 1, true), "which says what it waits for")
check(not string.find(game.texts(), "UNCOMMON", 1, true), "and only shows its own rarities")
data.coins = 1e9
game.toServer:FireServer("cannonUp")
Mock.step(0.3)
check(data.cannonTier == 0 and data.coins == 1e9, "no building before the claw machine is Mythic")
check(not plot:FindFirstChild("FuseStand"), "a covered cannon cannot be played")

data.tier, data.clawStage = RULES.needs, 1
Mock.require(Arcade.server:FindFirstChild("CannonUpgrade")).sign(session) -- a real claw upgrade does this
sync()
use(sign, "CannonUpgrade")
local prompt = sign:FindFirstChild("CannonUpgrade", true)
check(prompt.ActionText == "BUY 1 TIER" and prompt:GetAttribute("PromptPrice") == "500,000", "the prompt says what it buys, the price beside it")
check(string.find(game.texts(), "BUY 1 TIER", 1, true), "and so does the window")
local path = Cannon.upgradePath(data, Economy)
check(path[1].cost == RULES.build and #path == 6, "a Mythic claw opens Legendary and Mythic")
game.click("Buy")
Mock.step(Morph.times(3).total + 0.5)
check(data.cannonTier == 5 and data.cannonStage == 1 and data.coins == 1e9 - RULES.build, "building it costs its price")
check(machine:GetAttribute("Look") == "cannon_legendary_1", "the cover turns into the first cannon")
check(string.find(sign:GetAttribute("Look"), "LEGENDARY", 1, true), "the board says so")
check(prompt.ActionText == "BUY 1 STAGE", "then a stage")
check(data.fuses == RULES.start, "with fuses to start")
check(game.gui:FindFirstChild("Fuses", true).Visible, "and a counter for them")
check(#Mock.workspace:FindFirstChild("CannonToys"):GetChildren() == 23, "its shelves are full")

game.toServer:FireServer("cannonUp", path[3].index)
Mock.step(Morph.times(3).total + 0.5)
check(data.cannonTier == 5 and data.cannonStage == 3 and data.coins == 1e9 - path[3].total, "two steps at once at the sum of their prices")
check(data.tier == RULES.needs and data.dropTier < RULES.needs, "for this machine alone")
game.toServer:FireServer("cannonUp")
Mock.step(Morph.times(3).total + 0.5)
check(machine:GetAttribute("Look") == "cannon_mythic_1", "the next rarity")
use(plot:FindFirstChild("FuseStand"), "Cannon")
check(last.openCannon, "the machine opens its menu")
game.click("Play")
Mock.step(0.3)
check(last.cannonAim and last.cannonAim.tier == 6, "and holds that rarity's toys")

Arcade.done("Toy Cannon upgrade")
