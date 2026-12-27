-- lune run tests/rebirth_show
-- The way down to the rebirth area and back, through the real client and server: the console, the
-- window that asks twice, the pad opening, the room and its tree, and clicking through it all. How a
-- trip can end early is in rebirth_ends.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local Trip = require("./trip")

local check = Arcade.check
local trip = Trip.start(0)
local game, last, pad, camera, Lighting, Type = trip.game, trip.last, trip.pad, trip.camera, trip.Lighting, trip.Type
local Rebirth, Music, prompt = trip.Rebirth, trip.Music, trip.prompt
local look, clean, until_, goTo, press, atTree, down = trip.look, trip.clean, trip.until_, trip.goTo, trip.press, trip.atTree, trip.down

-- the console
Mock.step(1)
check(string.find(prompt.ActionText, "Rebirth"), "the console says it can be done")
goTo(prompt.Parent.Position)
Mock.step(0.5)
local before = look()
prompt.Triggered:Fire(game.player)
Mock.step(0.5)
local words = game.texts()
for _, said in { "STARTS OVER", "YOU KEEP", "Everything bought with Robux", "REBIRTH 1 GIVES YOU", "%+3", "STARS", "%+25%%" } do
	check(string.find(words, said), `the window says {said}`)
end
check(not (game.findButton("SPEND STARS") :: any).Visible, "nothing to spend before the first one")
press("^ ?REBIRTH")
Mock.step(0.3)
check(last.state.rebirths == 0, "one press does nothing yet")
press("PRESS AGAIN")
Mock.step(0.3)
check(last.rebirthed and last.rebirthed.rebirths == 1, "the second one does it")

-- down
check(Rebirth.active() and camera.CameraType == Type.Scriptable, "the trip has the camera")
Mock.step(1)
local root = game.player.Character.HumanoidRootPart
check(root.Anchored and root.Position.Y < pad.Position.Y - 8, "the body waits under the floor")
check(pad.LocalTransparencyModifier == 1 and Mock.workspace:FindFirstChild("Hatch"), "the pad is a hatch now")
for _, part in game.plot:GetDescendants() do
	if part:IsA("BasePart") and part.Transparency < 1 and (part.LocalTransparencyModifier or 0) < 1 and math.min(part.Size.X, part.Size.Z) > 4 then
		local off = part.Position - pad.Position
		local over = math.abs(off.X) < part.Size.X / 2 + 10 and math.abs(off.Z) < part.Size.Z / 2 + 10
		check(not over or math.abs(off.Y) > 4, part.Name .. " does not cover the hole")
	end
end
check(Lighting.Brightness ~= 0, "the room still has its own light")
check(not Mock.workspace:FindFirstChild("GoalTrail"), "the goal trail does not stand in front of the camera")
local seen, hushed = false, false
until_(function()
	for _, object in game.gui:GetDescendants() do
		if object:IsA("TextLabel") and object.Visible then
			check(object.TextSize <= 100, `Roblox draws no text above 100, and "{object.Text}" asks for {object.TextSize}`)
		end
	end
	seen = seen or string.find(game.texts(), "%+3 STARS") ~= nil
	hushed = hushed or Rebirth.music()
	return down()
end, 8)
check(seen, "the card says what it paid")
check(hushed, "no music on the way down: the dive has its own sound")
check(down() and Lighting.Brightness == 0, "in space, with the lights of space")
check(not Mock.workspace:FindFirstChild("Hatch"), "the hatch upstairs is gone meanwhile")
check(until_(atTree, 8) < 8, "the tree opens")
check(Music.playing() == "deep_shelf", "the galaxy room has its own song")
Mock.step(1)
check(#Mock.warnings == 0, tostring(Mock.warnings[1]))

-- only its own screen works there
game.toServer:FireServer("play", 1)
Mock.step(0.3)
check(not last.state.playing, "no claw game from down there")
check(not last.state.toy, "and no toy is put on the open pad")

-- the tree
press("STAR$")
Mock.step(2.5)
check(last.star and last.star.id == "big_bang" and last.state.tree.big_bang, "the first upgrade is bought from its card")
check(last.state.stars == 2, "and paid")

-- and back
press("GO BACK UP")
Mock.step(0.6)
Rebirth.setState(last.state) -- news from the server while the buttons are gone
Mock.step(0.2)
check(Rebirth.active() and not atTree(), "no button stays behind in the dark")
Mock.step(0.5)
check(Music.playing() == "ascension", "the way up has its own piece, from the moment the hatch opens")
check(until_(function()
	return not Rebirth.active()
end, 14) < 14, "the way back ends")
check(Music.playing() == "ascension", "which rings out in the Arcade")
Mock.step(1)
clean("back up", before)
Music.moment(nil)
Mock.step(4)
check(Music.playing() ~= "deep_shelf", "and then the Arcade's own songs go on")
root = game.player.Character.HumanoidRootPart
check((root.Position - pad.Position).Magnitude < 40 and root.Position.Y > pad.Position.Y, "the body stands by the pad")
until_(function()
	return last.state.toy ~= nil
end, 6)
check(last.state.toy, "the stored toy comes to the pad afterwards")
Mock.step(3)

local click = Mock.game:GetService("UserInputService").InputBegan

-- down again without starting over, with a toy on the pad, and clicking through everything
local function skip()
	click:Fire({ UserInputType = roblox.Enum.UserInputType.MouseButton1, KeyCode = roblox.Enum.KeyCode.F1, Position = roblox.Vector3.zero }, false)
end
before = look()
goTo(prompt.Parent.Position)
Mock.step(0.5)
prompt.Triggered:Fire(game.player)
Mock.step(0.5)
press("SPEND STARS")
local took = 0
while not atTree() and took < 12 do
	Mock.step(0.25)
	skip()
	took += 0.25
end
check(took < 6, "clicking makes the way down short")
check(last.state.rebirths == 1, "a visit is no rebirth")
Mock.step(0.5)
press("GO BACK UP")
took = 0
while Rebirth.active() and took < 12 do
	Mock.step(0.25)
	skip()
	took += 0.25
end
check(took < 6, "and the way up")
check(Music.playing() ~= "ascension", "without the end of a piece that no longer fits")
Mock.step(1)
clean("clicked through", before)
Arcade.done("rebirth trip")
