-- lune run tests/drop_upgrade   (from the game folder)
-- Upgrading at the stand beside a machine, through the real client, on Toy Drop: the card that opens beside it,
-- a tap to buy, taps in a row ending in one rebuild, MAX, every step, the result card for a new
-- rarity, and never getting ahead of the claw machine.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, shared = Arcade.check, Arcade.shared

local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local Drop, Economy, Morph, Rules = load("Drop"), load("Economy"), load("Morph"), load("Rules")

local game = Arcade.start()
game.enter()
local player, plot = game.player, game.plot
local machine = plot:FindFirstChild("DropMachine")
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
local data = session.data
local prompts = Mock.game:GetService("ProximityPromptService")
local prompt = plot:FindFirstChild("DropStand"):FindFirstChild("DropUpgrade", true)
check(prompt and prompt:GetAttribute("UpgradeCard") == "drop", "its stand has the prompt its card answers to")

local function sync()
	session.dirty = true
	Mock.step(0.3)
end
local function card(): any
	return game.gui:FindFirstChild("UpgradeCard", true)
end
local function button(name: string): any
	local open = card()
	return open and open:FindFirstChild(name, true)
end
local function words(): string
	local out = {}
	for _, d in card() and card():GetDescendants() or {} do
		if d.ClassName == "TextLabel" or d.ClassName == "TextButton" then
			table.insert(out, d.Text)
		end
	end
	return table.concat(out, " | ")
end
local function walkUp()
	game.goTo(prompt.Parent.Position)
	Mock.workspace.CurrentCamera.CFrame = machine:GetAttribute("Origin")
	prompts.PromptShown:Fire(prompt, roblox.Enum.ProximityPromptInputType.Keyboard)
	Mock.step(0.1)
end

data.coins = 1e6
sync()
check(not card(), "no card until the stand is in reach")
walkUp()
check(card() and string.find(words(), "TOY DROP", 1, true), "walking up opens it")
check(string.find(words(), "COMMON | I |", 1, true) and string.find(words(), "COMMON | II |", 1, true), "now and next")
check(string.find(words(), "1/21", 1, true), "how many steps are done")
local path = Drop.upgradePath(data, Economy)
check(#path == 2 and string.find(words(), "MAX +2", 1, true), "a Common claw allows two steps")
prompts.PromptTriggered:Fire(prompt, player)
Mock.step(0.1)
check(data.dropStage == 1, "a tap the moment it opens buys nothing")
Mock.step(0.5)
prompts.PromptTriggered:Fire(prompt, player)
Mock.step(0.2)
check(data.dropStage == 2 and data.coins == 1e6 - path[1].cost and data.clawStage == 1, "one tap, one step, for this machine alone")
check(machine:GetAttribute("Look") == "drop_common_1", "the rebuild waits")
button("Buy").Activated:Fire()
Mock.step(0.2)
check(data.dropStage == 3, "and the button buys the next one straight away")
Mock.step(1)
check(Mock.workspace:FindFirstChild("MachineMorph"), "one rebuild follows")
Mock.step(Morph.times(2).total)
check(machine:GetAttribute("Look") == "drop_common_3" and not Mock.workspace:FindFirstChild("MachineMorph"), "to the last one bought")
check(not button("Buy") and string.find(words(), "Upgrade your claw machine to Uncommon", 1, true), "then it waits for the claw")
local coins = data.coins
game.toServer:FireServer("dropUp")
Mock.step(0.3)
check(data.coins == coins and data.dropTier == 1, "no further without a better claw")

game.toServer:FireServer("clawUp", Rules.clawPath(data, Economy)[3].index)
Mock.step(Morph.times(3).total + 1)
local continued, badge = false, false
local shown = string.reverse((string.gsub(string.reverse(tostring(math.floor(data.coins + 0.5))), "(%d%d%d)", "%1,")))
shown = string.gsub(shown, "^,", "")
Mock.step(1) -- the badge counts up to the coins
for _, d in game.gui:GetDescendants() do
	if d.Name == "Continue" then
		continued = true
		for _, label in d.Parent:GetDescendants() do
			badge = badge or (label:IsA("TextLabel") and label.Text == shown)
		end
		d.Activated:Fire()
	end
end
check(continued, "the result card is up after the whole camera move, with no tap")
check(badge, "and its badge shows the coins the player has")
Mock.step(0.5)
walkUp()
Mock.step(0.5)
check(data.tier == 2 and #Drop.upgradePath(data, Economy) == 3, "a better claw opens the next rarity")
button("Max").Activated:Fire()
Mock.step(0.3)
check(data.dropTier == 2 and data.dropStage == 3, "MAX buys all the coins reach")
check(tostring(Mock.workspace.CurrentCamera.CameraType):find("Scriptable"), "a new rarity is shown on camera")
Mock.step(Morph.times(3).total + 1)
check(machine:GetAttribute("Look") == "drop_uncommon_3", "in one rebuild")
check(string.find(game.texts(), "UNCOMMON TOYS!", 1, true), "and the result card says what changed")
for _, d in game.gui:GetDescendants() do
	if d.Name == "Continue" then
		d.Activated:Fire()
	end
end
Mock.step(0.5)
walkUp()
Mock.require(Arcade.client:FindFirstChild("Hud")).open("droppath")
Mock.step(0.5)
check(string.find(game.texts(), "TOY DROP", 1, true) and string.find(game.texts(), "LOCKED", 1, true) and not card(), "the whole path takes the card's place")
prompts.PromptHidden:Fire(prompt)

-- it moves as every prompt does: arrives, sways, and leaves on its own time
Mock.require(Arcade.client:FindFirstChild("Hud")).closePanel()
Mock.step(1)
check(not card(), "gone after it left")
walkUp()
local moving = card() and card():FindFirstChild("Card")
check(moving and moving.Visible and moving:FindFirstChildOfClass("UIScale").Scale < 1, "it arrives instead of being there")
Mock.step(1)
local tilt = moving.Rotation
Mock.step(0.4)
check(moving.Rotation ~= tilt and math.abs(moving.Rotation) < 3, "it sways while it waits")
local Styles = Arcade.load("PromptStyles")
local play, up = Styles.Presets.capsule, Styles.Presets.machine
check(play.enter == up.enter and play.idle == up.idle, "like the prompt that plays the machine")
prompts.PromptHidden:Fire(prompt)
Mock.step(0.1)
check(card(), "walking away plays it backwards")
Mock.step(0.5)
check(not card(), "and then it is gone")

Arcade.done("Toy Drop upgrade")
