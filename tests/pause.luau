-- lune run tests/pause
-- Roblox's "Gameplay Paused" box stays off; the game's own card shows only for a lasting pause in play.
local Arcade = require("./arcade")
local Mock = require("./mock")

local check = Arcade.check
local game = Arcade.start()

local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
local player = Mock.game:GetService("Players").LocalPlayer
local note = game.gui:FindFirstChild("PauseNote")
check(note, "there is a pause card")

player.GameplayPaused = true
Mock.step(2)
check(Hud.atTitle() and not note.Enabled, "the title screen says nothing about a pause")

player.GameplayPaused = false
game.enter()
Mock.step(1.2)
player.GameplayPaused = true
Mock.step(0.5)
check(not note.Enabled, "a short pause shows nothing")
Mock.step(1)
check(note.Enabled, "a lasting pause shows the card")
player.GameplayPaused = false
Mock.step(0.1)
check(not note.Enabled, "it leaves when play goes on")
print("pause ok")
