-- The gamepad's B shuts every window opened in the hall.
--   lune run tests/gamepad_close
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local check = Arcade.check
local game = Arcade.start()
game.enter()
local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
local input = Mock.game:GetService("UserInputService")

local function press(key: any, processed: boolean?)
	input.InputBegan:Fire({ KeyCode = key }, processed == true)
	Mock.step(0.6)
end

for _, name in { "upgrades", "shop", "items", "book", "settings", "machine", "clawpath", "droppath" } do
	for _, processed in { false, true } do
		Hud.open(name)
		Mock.step(0.6)
		check(Hud.isPanelOpen(), name .. " opens")
		press(roblox.Enum.KeyCode.ButtonB, processed)
		check(not Hud.isPanelOpen(), `gamepad B shuts {name}{if processed then ", even when a button claims the press" else ""}`)
	end
end
press(roblox.Enum.KeyCode.ButtonB)
check(not Hud.isPanelOpen(), "B with nothing open opens nothing")

print("gamepad close: passed")
require("@lune/process").exit(0)
