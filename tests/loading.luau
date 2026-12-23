-- lune run tests/loading
-- The loading screen (src/first): it covers the game until the save is here, and never longer.
local Arcade = require("./arcade")
local Mock = require("./mock")

local check = Arcade.check
local game = Arcade.start()

local function run(): any
	Mock.run(Mock.game:GetService("ReplicatedFirst"):FindFirstChild("Loading"))
	return game.player:FindFirstChildOfClass("PlayerGui"):FindFirstChild("Loading")
end

-- the save is here already: the duck is built, then the screen lifts
local gui = run()
check(gui, "the loading screen goes up")
Mock.step(0.8)
check(gui.Parent ~= nil, "it stays long enough to be seen")
Mock.step(2)
check(gui.Parent == nil, "and lifts once the save is here")

-- no save: it waits, then lets them in anyway
game.player:SetAttribute("TitleReady", nil)
gui = run()
Mock.step(8, 1 / 10)
check(gui.Parent ~= nil, "it waits for the save")
Mock.step(14, 1 / 10)
check(gui.Parent == nil, "but never keeps anyone out")

Arcade.done("loading screen")
