-- lune run tests/pointers            (from the game folder)
-- No pointer draws over a prompt, a pop-up, a card or a window (Nate): on a button the hand is the button's own,
-- and in the world it is a billboard behind every other one.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, client = Arcade.check, Arcade.client
local V = roblox.Vector3

local TapHand = Mock.require(client:FindFirstChild("TapHand"))
local game = Arcade.start()
game.enter()

local camera = Mock.workspace.CurrentCamera
local pointer = TapHand.pointer(6, 1)
local spot = camera.CFrame.Position + camera.CFrame.LookVector * 20 + V.new(2, 1, 0)

pointer.point(spot)
local billboard = game.player.PlayerGui:FindFirstChild("HandBillboard")
check(billboard and billboard.ClassName == "BillboardGui", "a hand on a place in the world is a billboard, so every screen is over it")
check(billboard.AlwaysOnTop, "over the world itself")
local at = billboard.Adornee.Position
local out, to = at - camera.CFrame.Position, spot - camera.CFrame.Position
check(out.Magnitude > 500, "and far off, so that every other billboard is over it")
check(out.Unit:Dot(to.Unit) > 0.9999, "on the line to what it points at")
check(billboard:FindFirstChild("TapHand"), "with the hand in it")

local button = Mock.Instance.new("TextButton", game.player.PlayerGui)
button.Name = "Card"
pointer.point(button)
local hand = button:FindFirstChild("TapHand")
check(hand and not game.player.PlayerGui:FindFirstChild("HandBillboard"), "on a button the hand is the button's own child")
check(hand.Position.X.Scale > 0.7 and hand.Position.Y.Scale > 0.5, "low and to the right, clear of its words")

pointer.stop()
check(not button:FindFirstChild("TapHand") and not camera:FindFirstChild("HandAt"), "and it leaves nothing behind")

Arcade.done("pointer layering")
