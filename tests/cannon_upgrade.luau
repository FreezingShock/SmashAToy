-- lune run tests/cannon_upgrade   (from the game folder)
-- The Toy Cannon's upgrades, through the real client: hidden until its button builds it, which takes a Mythic
-- claw machine, buying its steps, fuses only once it stands, and what a save keeps.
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
local prompt = plot:FindFirstChild("CannonStand"):FindFirstChild("CannonUpgrade", true)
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

local Unbuilt = Mock.require(Arcade.client:FindFirstChild("Unbuilt"))
local Builds = load("Builds")
local origin = session.plot.origin
local function standOn()
	local at = Builds.get("cannon").at
	game.goTo((origin * roblox.CFrame.new(at[1], 1, at[2])).Position)
	Mock.step(0.5)
end
local function away()
	game.goTo((origin * roblox.CFrame.new(0, 1, 20)).Position)
	Mock.step(0.3)
end
-- parts of the cannon and its stand this screen shows
local function shown(): number
	local n = 0
	for _, name in { "CannonMachine", "CannonStand" } do
		for _, d in plot[name]:GetDescendants() do
			n += if d:IsA("BasePart") and d.Transparency < 1 and (d.LocalTransparencyModifier or 0) < 1 then 1 else 0
		end
	end
	return n
end
check(machine:GetAttribute("Look") == "cannon_legendary_1", "the first real cannon is what waits there")
check(shown() == 0 and not Unbuilt.stands(plot, "cannon"), `a new player sees nothing of it, {shown()} parts show`)
check(not game.gui:FindFirstChild("Fuses", true).Visible, "and no fuse counter shows")
check(prompt.MaxActivationDistance == 0, "and there is no card to walk up to")
data.coins = 1e9
game.toServer:FireServer("cannonUp")
Mock.step(0.3)
standOn()
check(data.cannonTier == 0 and data.coins == 1e9, "no building before the claw machine is Mythic")
game.toServer:FireServer("cannonPlay")
Mock.step(0.3)
check(not session.game, "or playing")
away()

data.tier, data.clawStage = RULES.needs, 1
sync()
game.toServer:FireServer("cannonUp")
Mock.step(0.3)
check(data.cannonTier == 0, "only its button builds it")
local path = Cannon.upgradePath(data, Economy)
check(path[1].cost == RULES.build and #path == 6, "a Mythic claw opens Legendary and Mythic")
local before = machine:GetDescendants()
standOn()
check(data.cannonTier == 5 and data.cannonStage == 1 and data.coins == 1e9 - RULES.build, "building it costs its price")
local same = machine:GetDescendants()
check(#before == #same and before[5] == same[5] and machine:GetAttribute("Look") == "cannon_legendary_1", "nothing is swapped: the voxels turn into the cannon that waited")
check(data.fuses == RULES.start, "with fuses to start")
check(game.gui:FindFirstChild("Fuses", true).Visible, "and a counter for them")
away()
Mock.step(8) -- it builds itself out of its button first (client/Builds)
check(Unbuilt.stands(plot, "cannon") and shown() > 100, "the real cannon stands")
walkUp()
check(string.find(words(), "TOY CANNON", 1, true) and string.find(words(), "UPGRADE", 1, true), "now walking up opens its card")
prompts.PromptHidden:Fire(prompt)
Mock.step(0.5)
check(#Mock.workspace:FindFirstChild("CannonToys"):GetChildren() == 23, "its shelves are full")

game.toServer:FireServer("cannonUp", path[3].index)
Mock.step(Morph.times(3).total + 0.5)
check(data.cannonTier == 5 and data.cannonStage == 3 and data.coins == 1e9 - path[3].total, "two steps at once at the sum of their prices")
check(data.tier == RULES.needs and data.dropTier < RULES.needs, "for this machine alone")
game.toServer:FireServer("cannonUp")
Mock.step(Morph.times(3).total + 0.5)
check(machine:GetAttribute("Look") == "cannon_mythic_1", "the next rarity")
use(machine, "CannonOdds")
check(last.openCannon, "the machine opens its menu")
game.click("Play")
Mock.step(0.3)
check(last.cannonAim and last.cannonAim.tier == 6, "and holds that rarity's toys")


-- a rebirth takes it away, and the button brings it back
data.tier, data.clawStage, data.cannonTier, data.cannonStage = 1, 1, 0, 0
session.game, session.range = nil, nil
Mock.require(Arcade.server:FindFirstChild("CannonGame")).stock(session)
Mock.require(Arcade.server:FindFirstChild("Room")).refresh(session)
away()
Mock.step(1)
check(machine:GetAttribute("Look") == "cannon_legendary_1" and shown() == 0, `after a rebirth nothing of it shows, {shown()} parts do`)
data.tier, data.clawStage, data.coins = RULES.needs, 1, 1e9
sync()
standOn()
away()
Mock.step(8)
check(data.cannonTier == 5 and shown() > 100 and machine:GetAttribute("Look") == "cannon_legendary_1", "and it is built again as the real one")

Arcade.done("Toy Cannon upgrade")
