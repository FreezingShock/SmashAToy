-- lune run tests/stages            (from the game folder)
-- A new player's screen fills in as things start to matter, and their first round runs SMASH to WIN.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, load = Arcade.check, Arcade.load
local Goals, Stages = load("Goals"), load("Stages")

local s = { grabs = 0, won = {}, sold = false, bagVoxels = 0, loose = 0 }
local shown = Stages.of(s)
check(not (shown.money or shown.menu or shown.tickets or shown.sprint), "a new player starts with a bare screen")
check(table.concat(Goals.order(s), "") == "2314", "and the claw comes after the sale in their first round")
s.loose = 4
check(Stages.of(s).money and not Stages.of(s).menu, "the first break brings the coins and bag")
s.loose, s.sold = 0, true
shown = Stages.of(s)
check(shown.money and shown.tickets and not shown.menu, "the first sale brings the tickets, not the menu yet")
check(not shown.sprint and not shown.players, "the sprint bar and player list wait")
check(Stages.of({ grabs = 3 }).sprint and Stages.of({ grabs = 3 }).players and not Stages.of({ grabs = 2 }).players, "they come with the third claw play")
s.grabs = 1
check(Stages.of(s).menu, "the first claw win brings the menu")
check(not Stages.of({ sold = true, built = { pad = true } }).chips and Stages.of({ sold = true, built = { claw = true } }).chips, "no ticket counter before the claw machine stands")
check(table.concat(Goals.order(s), "") == "1234", "after the first claw play the claw leads the round")
check(Stages.of({ won = { biscuit_bot = 1 } }).menu, "a returning player sees everything")
check(Stages.button(s, "upgrades") and Stages.button(s, nil) and not Stages.button(s, "book") and not Stages.button(s, "shop"), "the first win brings UPGRADES and the way home")
check(Stages.button({ grabs = 2 }, "book") and not Stages.button({ grabs = 2 }, "rewards"), "BOOK next")
check(Stages.button({ grabs = 4 }, "shop") and Stages.button({ rebirths = 1 }, "workers") and Stages.button({ won = { a = 1, b = 1, c = 1, d = 1 } }, "shop"), "a returning player has them all")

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
Mock.step(2) -- the title fades out first, then the toy drops in
local banner = false
for _, d in game.player.PlayerGui:GetDescendants() do
	banner = banner or d.ClassName == "TextLabel" and d.Text == "SMASH IT!"
end
check(banner, "no SMASH IT! over the first toy")
-- it sits low, above the guide card, so the toy in the middle of the screen stays in view
local plate = game.player.PlayerGui:FindFirstChild("Banner", true)
check(plate and plate.Position.Y.Offset > load("HudLayout").get(1280, 720, false).screen.h / 2, "SMASH IT! covers the toy")
-- on a phone the raised view puts the character where the guide card is, so the card waits
local screen = Mock.workspace.CurrentCamera
local wide = screen.ViewportSize
screen.ViewportSize = require("@lune/roblox").Vector2.new(844, 390)
Mock.step(0.5)
check(not seen("QuestButton"), "the guide card covers the character at the first toy")
game.smashAll()
Mock.step(1)
check(seen("QuestButton"), "and it is back once the toy is broken")
screen.ViewportSize = wide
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
check(seen("Coins"), "the coins are there after the first round's sale")
check(not seen("Side"), "the menu waits for the first claw win")

-- the phone view: raised by just enough to draw the top of the toy under the health bar
local roblox = require("@lune/roblox")
local FirstView = Mock.require(Arcade.client:FindFirstChild("FirstView"))
local V = roblox.Vector3.new
local camera = roblox.CFrame.lookAt(V(0, 11, 22), V(0, 2.5, -1))
local top = V(0, 13.8, -4.9)
for _, screen in { 320, 402, 440 } do
	local bottom = screen * 0.23
	local lift = FirstView.lift(camera, 70, screen, bottom, top)
	local p = (camera + V(0, lift, 0)):PointToObjectSpace(top)
	local y = screen / 2 - p.Y / -p.Z / math.tan(math.rad(35)) * screen / 2
	check(lift > 0 and math.abs(y - bottom) < 0.5, `on a {screen} screen the toy's top is at {y}, not {bottom}`)
end
check(FirstView.lift(camera, 70, 402, 92, V(0, 1, -4.9)) == 0, "a short toy needs no raising")

Arcade.done("stages")
