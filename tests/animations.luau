-- Shared button and window motion: hover, press, reduced motion, closing.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local client, check = Arcade.client, Arcade.check

local game = Arcade.start()
game.enter()
local gui = game.gui

-- animations: hover, press, reduced motion and closing ------------------------
do
	local Anim = Mock.run(client:FindFirstChild("Anim"))
	local screen = Mock.Instance.new("ScreenGui", gui)
	local button, body = Anim.tile({ Name = "AnimProbe", Parent = screen }, { hover = 1.1, press = 0.9, lift = 4 })
	local scale = body:FindFirstChild("AnimScale")
	button.GuiState = roblox.Enum.GuiState.Hover
	Mock.step(0.1)
	check(math.abs(scale.Scale - 1.1) < 1e-4 and body.Position.Y.Offset == -4, "hover grows and lifts")
	button.GuiState = roblox.Enum.GuiState.Press
	Mock.step(0.1)
	check(math.abs(scale.Scale - 0.9) < 1e-4, "press squashes")
	button.GuiState = roblox.Enum.GuiState.Idle
	Mock.step(0.1)
	check(scale.Scale == 1 and body.Position.Y.Offset == 0, "release rests where it started")
	button.SelectionGained:Fire()
	Mock.step(0.1)
	check(math.abs(scale.Scale - 1.1) < 1e-4, "gamepad selection looks like hover")
	button.SelectionLost:Fire()
	Mock.step(0.1)

	Anim.setReducedMotion(true)
	button.GuiState = roblox.Enum.GuiState.Hover
	Mock.step(0.1)
	check(scale.Scale == 1, "reduced motion keeps buttons still")
	Anim.open(body)
	check(scale.Scale == 1, "reduced motion opens without a pop")
	Anim.setReducedMotion(false)

	local frame = Mock.Instance.new("Frame", screen)
	frame.BackgroundTransparency = 0.25
	Anim.hide(frame)
	Mock.step(0.05)
	Anim.show(frame)
	Mock.step(0.5)
	check(frame.Visible and math.abs(frame.BackgroundTransparency - 0.25) < 1e-4, "showing again cancels a hide")
	Anim.hide(frame)
	Mock.step(0.5)
	check(not frame.Visible and math.abs(frame.BackgroundTransparency - 0.25) < 1e-4, "a hidden thing is left whole")
	Anim.close(screen:FindFirstChild("AnimProbe"))
	check(button.Interactable == false, "a closing button stops answering")
	Mock.step(0.5)
	check(not screen:FindFirstChild("AnimProbe"), "closing destroys")

	local label = Mock.Instance.new("TextLabel", screen)
	Anim.count(label, 5, tostring)
	Anim.count(label, 40, tostring)
	Mock.step(1)
	check(label.Text == "40", "numbers roll to their new value")
	screen:Destroy()
end

Arcade.done("animation")
