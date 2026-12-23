-- lune run tests/cannon_upgrade   (from the game folder)
-- The Toy Cannon's upgrades, through the real client: locked until a Mythic claw machine, building the
-- cannon, buying its steps, fuses only once it stands, and what a save keeps.
local Arcade = require("./arcade")
local roblox = require("@lune/roblox")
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
local machine = plot:FindFirstChild("CannonMachine")
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
local data = session.data

local prompts = Mock.game:GetService("ProximityPromptService")
local prompt = machine:FindFirstChild("CannonUpgrade", true)
local function words(): string
	local out = {}
	local card = game.gui:FindFirstChild("UpgradeCard", true)
	for _, d in card and card:GetDescendants() or {} do
		if d.ClassName == "TextLabel" then
			table.insert(out, d.Text)
		end
	end
	return table.concat(out, " | ")
end
local function walkUp()
	game.goTo(prompt.Parent.Position)
	Mock.workspace.CurrentCamera.CFrame = machine:GetAttribute("Origin")
	prompts.PromptShown:Fire(prompt, roblox.Enum.ProximityPromptInputType.Keyboard)
	Mock.step(0.6)
end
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
walkUp()
check(string.find(words(), "UPGRADE TOY CANNON", 1, true) and string.find(words(), "NOT BUILT", 1, true), "walking up opens its card")
check(string.find(words(), "Mythic", 1, true), "which says what it waits for")
prompts.PromptHidden:Fire(prompt)
data.coins = 1e9
game.toServer:FireServer("cannonUp")
Mock.step(0.3)
check(data.cannonTier == 0 and data.coins == 1e9, "no building before the claw machine is Mythic")
use(machine, "Cannon")
check(not last.openCannon, "a covered cannon cannot be played")
for _, d in game.gui:GetDescendants() do
	if d:IsA("TextLabel") and d.Text == "X" then
		d.Parent.Parent.Activated:Fire() -- the steps window it opened instead
	end
end
Mock.step(0.5)

data.tier, data.clawStage = RULES.needs, 1
sync()
walkUp()
check(string.find(words(), "UPGRADE", 1, true) and string.find(words(), "LEGENDARY I", 1, true), "a Mythic claw lets it be built")
local path = Cannon.upgradePath(data, Economy)
check(path[1].cost == RULES.build and #path == 6, "a Mythic claw opens Legendary and Mythic")
game.gui:FindFirstChild("UpgradeCard", true):FindFirstChild("Buy", true).Activated:Fire()
Mock.step(Morph.times(3).total + 1)
for _, d in game.gui:GetDescendants() do
	if d.Name == "Continue" then
		d.Activated:Fire()
	end
end
prompts.PromptHidden:Fire(prompt)
Mock.step(0.5)
check(data.cannonTier == 5 and data.cannonStage == 1 and data.coins == 1e9 - RULES.build, "building it costs its price")
check(machine:GetAttribute("Look") == "cannon_legendary_1", "the cover turns into the first cannon")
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
use(machine, "Cannon")
check(last.openCannon, "the machine opens its menu")
game.click("Play")
Mock.step(0.3)
check(last.cannonAim and last.cannonAim.tier == 6, "and holds that rarity's toys")

Arcade.done("Toy Cannon upgrade")
