-- lune run tests/busy_banner            (from the game folder)
-- News that comes while the player is at a machine (a worker or a friend can bring it): no marquee over the round.
-- The claw, Toy Drop, the Toy Cannon and the Worker Chute all take the screen with Hud.setBusy.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check = Arcade.check

local game = Arcade.start()
game.buttonNamed("^ PLAY$").Activated:Fire()
Mock.step(12) -- the title and the first SMASH IT! are gone
local gui = game.player.PlayerGui
local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))

local function up(name: string): boolean
	return gui:FindFirstChild(name, true) ~= nil
end
local function news()
	Hud.banner({ kind = "tool", tool = "bat", sub = "Rubber Duck: grab the Core" })
end

check(not up("Banner"), "a quiet screen to start with")
news()
check(up("Banner"), "outside a round the news has its marquee")
Hud.setBusy(true)
check(not up("Banner"), "a round takes the marquee down")
news()
Hud.banner({ kind = "frenzy", sub = "Smash faster!" })
Mock.step(1)
check(not up("Banner") and not up("Notice"), "nothing comes up during the round")
Hud.banner({ kind = "upgraded", text = "TOYS PAY +5%", sub = "Claw upgraded" })
check(up("Banner"), "a machine's own upgrade show keeps its marquee")
Mock.step(8)
Hud.setBusy(false)
Mock.step(0.2)
local said, frenzy = false, false
for _, d in gui:GetDescendants() do
	if d.ClassName == "TextLabel" and d.Name == "Message" then
		said = said or string.find(d.Text, "grab the Core") ~= nil
		frenzy = frenzy or string.find(d.Text, "Smash faster") ~= nil
	end
end
check(said and not up("Banner"), "the news comes as a ticket after the round")
check(not frenzy, "a frenzy that is over is not announced")

Arcade.done("busy_banner")
