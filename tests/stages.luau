-- lune run tests/stages            (from the game folder)
-- A new player's screen fills in as things start to matter, and their first round runs SMASH to WIN.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, load = Arcade.check, Arcade.load
local Goals, Stages = load("Goals"), load("Stages")

local s = { grabs = 0, won = {}, sold = false, bagVoxels = 0, loose = 0 }
local shown = Stages.of(s)
check(not (shown.money or shown.menu or shown.tickets or shown.sprint), "a new player starts with a bare screen")
check(table.concat(Goals.order(s), "") == "2341", "and the claw comes last in their first round")
s.loose = 4
check(Stages.of(s).money and not Stages.of(s).menu, "the first break brings the coins and bag")
check(Stages.of(s, true).sprint, "walking out brings sprint")
s.loose, s.sold = 0, true
shown = Stages.of(s)
check(shown.money and shown.menu and shown.sprint and not shown.tickets, "the first sale brings the menu")
s.grabs = 1
check(Stages.of(s).tickets and table.concat(Goals.order(s), "") == "1234", "the first claw play brings the tickets")
check(Stages.of({ won = { biscuit_bot = 1 } }).menu, "a returning player sees everything")

-- on the real screen
local game = Arcade.start()
game.buttonNamed("^ PLAY$").Activated:Fire()
Mock.step(0.5)
local function seen(name: string): boolean
	local node: any = game.player.PlayerGui:FindFirstChild(name, true)
	while node and node.ClassName ~= "ScreenGui" do
		if node.Visible == false then
			return false
		end
		node = node.Parent
	end
	return node ~= nil
end
check(not seen("Side") and not seen("Coins") and not seen("Tickets"), "nothing extra at the start")
check(seen("QuestButton"), "but the guide card is there")
-- the chat tells the tray when it shuts, which must not bring back a tray not yet earned
Mock.require(Arcade.client:FindFirstChild("Chat")).onOpen(false)
check(not seen("Side"), "shutting the chat shows the menu too early")
Mock.step(1)
local banner = false
for _, d in game.player.PlayerGui:GetDescendants() do
	banner = banner or d.ClassName == "TextLabel" and d.Text == "SMASH IT!"
end
check(banner, "no SMASH IT! over the first toy")
-- it sits low, above the guide card, so the toy in the middle of the screen stays in view
local plate = game.player.PlayerGui:FindFirstChild("Banner", true)
check(plate and plate.Position.Y.Offset > load("HudLayout").get(1280, 720, false).screen.h / 2, "SMASH IT! covers the toy")
game.smashAll()
Mock.step(1)
game.goTo(game.player.Character.HumanoidRootPart.Position)
local tags = 0
for _, d in Mock.workspace:GetDescendants() do
	tags += if d.Name == "PriceTag" and d.ClassName == "BillboardGui" and d.Enabled then 1 else 0
end
for _, d in game.player.PlayerGui:GetDescendants() do
	tags += if d.Name == "PriceTag" and d.ClassName == "BillboardGui" and d.Enabled then 1 else 0
end
check(tags <= load("Config").Debris.FirstLabels, `the first break wears only a few prices, got {tags}`)
check(tags >= 1, "the parts show no price at all")
game.collectAll()
check(seen("Side") and seen("Coins"), "the menu and coins are there after the first round's sale")

Arcade.done("stages")
