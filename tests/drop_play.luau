-- lune run tests/drop_play   (from the game folder)
-- Toy Drop played through the real client: the menu, the chute, the cards, a nudged fall, the toy going
-- down with the camera into the claw's reveal, skipping every part of it, and capsules.
-- Its upgrades are in tests/drop_upgrade.luau.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, shared = Arcade.check, Arcade.shared
local V, CF, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum

local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local Config, Drop, Economy = load("Config"), load("Drop"), load("Economy")
local K = Config.Drop
K.Aim, K.Longest = 5, 7 -- the two waits, shorter than in the game

local game = Arcade.start()
game.enter()
local last, player, plot = game.last, game.player, game.plot
local machine = plot:FindFirstChild("DropMachine")
local origin = machine:GetAttribute("Origin")
local camera = Mock.workspace.CurrentCamera
local ToyPad = Mock.require(Arcade.server:FindFirstChild("ToyPad"))
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
local DropGame = Mock.require(Arcade.client:FindFirstChild("DropGame"))

local function standAt(model: any)
	game.goTo(model:FindFirstChild("PromptPoint", true).Position)
	camera.CFrame = CF.new(origin * V.new(0, 8, 20))
end
local function trigger(model: any, name: string)
	standAt(model)
	model:FindFirstChild("PromptPoint", true):FindFirstChild(name).Triggered:Fire(player)
	Mock.step(0.3)
end
local function press(key: string?)
	Mock.bound.ToyDrop("ToyDrop", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode[key or "Space"] })
end
local function untilTrue(what: string, seconds: number, test: () -> any)
	local finish = Mock.now + seconds
	while not test() do
		assert(Mock.now < finish, "FAILED: waited too long for " .. what)
		Mock.step(1 / 60)
	end
end
local function open()
	table.clear(last)
	trigger(machine, "DropOdds")
	check(last.openDrop, "the machine opens its menu")
	game.click("Play")
	Mock.step(0.3 + Config.Insert.Time)
end
local places = {}
for _, d in machine:GetDescendants() do
	if d:IsA("BasePart") then
		places[d] = d.CFrame
	end
end
local function restored(): boolean
	for part, at in places do
		if part.Parent and ((part.CFrame.Position - at.Position).Magnitude > 1e-3 or part.LocalTransparencyModifier == 1) then
			return false
		end
	end
	return player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 16 and camera.CameraType == Enum.CameraType.Custom and not DropGame.playing()
end

-- standing by ----------------------------------------------------------------------------------------
check(machine:GetAttribute("Look") == "drop_common_1", "a new player has the Common machine")
check((origin.Position - plot:FindFirstChild("ClawMachine"):GetAttribute("Origin").Position).Magnitude < 24, "it stands next to the claw machine")
standAt(machine)
Mock.step(1)
local toys = Mock.workspace:FindFirstChild("DropToys")
check(toys and #toys:GetChildren() == 7, "a toy in every cup")
local gold = 0
for _, peg in machine:FindFirstChild("Pegs"):GetChildren() do
	gold += if peg.Color == roblox.Color3.fromRGB(255, 205, 50) then 1 else 0
end
check(gold == Drop.litPegs(Economy, 1), "the gold pegs are lit")

-- a whole drop, watched and nudged ------------------------------------------------------------------------
trigger(machine, "DropOdds")
check(string.find(game.texts(), "CAPSULES", 1, true), "the menu counts capsules")
check(string.find(game.texts(), "Chances are rounded", 1, true), "every chance is on show before a drop") -- behind three tabs
game.click("Tab_dice")
Mock.step(0.5)
check(string.find(game.texts(), "Gust left", 1, true), "the dice's too")
game.click("Tab_traits")
Mock.step(0.5)
check(string.find(game.texts(), "STAR CUPS", 1, true), "and the star cups'")
open()
check(last.dropAim and last.state.capsules == Economy.Drop.start - 1, "a drop takes one capsule")
check(player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 0, "the character stands still")
local ball
for _, d in toys:GetChildren() do
	ball = if d.Name == "Capsule" then d else ball
end
local function ballY(): number
	return origin:PointToObjectSpace(ball:GetChildren()[1].Position).Y
end
local first = K.LastRow + (Drop.Rows - 1) * K.Row
check(ball and ballY() - K.Ball / 2 > first + K.Peg / 2 + 1.5, "the capsule hangs well clear of the first pegs")
check(string.find(game.texts(), "%", 1, true), "a chance stands under every cup")
game.toServer:FireServer("play", 1)
Mock.step(0.2)
check(not last.aim, "the claw machine waits meanwhile")
local x0 = ball:GetChildren()[1].Position
local swept = 0
for _ = 1, 7 do -- it may be turning round at a wall
	Mock.step(0.1)
	swept = math.max(swept, (ball:GetChildren()[1].Position - x0).Magnitude)
end
check(swept > 1, "the chute sweeps")
press()
Mock.step(0.1)
check(last.dropRolls and last.dropRolls.column % 2 == 0, "the server says what happens")
local rolls = last.dropRolls.rolls
rolls.bounces[2], rolls.grips[2] = 0.99, 0 -- the second bounce goes right: the client reads these tables
session.game.rolled.rolls.bounces[2], session.game.rolled.rolls.grips[2] = 0.99, 0
local fell
untilTrue("the fall", 4, function()
	return ballY() < K.Mouth - 0.05
end)
fell = Mock.now
Mock.step(K.First + K.Beat - 0.1)
press("A") -- a perfect nudge left, just before the second bounce
local low = math.huge
local eyeLow = math.huge
untilTrue("the win", 4, function()
	return last.result
end)
check(Mock.now - fell < 3.2, "a drop takes about three seconds")
local result = last.result
check(result.machine == "drop" and result.id and result.pegs, "the toy is won")
do
	-- the server's answer is the one the shared rules give
	local cups, lean, lit = Drop.deal(Economy, last.dropAim.cups, last.dropAim.lit, rolls.cards)
	local nudges = { 0, -0.09, 0, 0, 0, 0, 0, 0 }
	local path = Drop.path(Economy, last.dropRolls.column, lean, rolls, nudges)
	check(path[3] == path[2] - 1 or path[2] == 0, "the nudge turned the bounce")
	check(cups[Drop.cupAt(path[9])].id == result.id, "it is the toy in the cup the capsule fell in")
	check(result.pegs == Drop.touched(path, lit), "and every gold peg on the way counted")
end
-- the toy goes down through its trapdoor and the camera after it, into the prize chamber
local chamber
for _ = 1, 60 do
	Mock.step(1 / 60)
	for _, toy in toys:GetChildren() do
		if toy.Name ~= "Capsule" then
			for _, part in toy:GetDescendants() do
				low = if part:IsA("BasePart") then math.min(low, origin:PointToObjectSpace(part.Position).Y) else low
			end
		end
	end
	local eye = origin:PointToObjectSpace(camera.CFrame.Position)
	chamber = Mock.workspace:FindFirstChild("PrizeChamber")
	if math.abs(eye.X) < 8 and math.abs(eye.Z) < 20 then
		eyeLow = math.min(eyeLow, eye.Y)
	end
end
check(low < K.Floor - 1.2, `the toy drops through the floor of its cup ({low})`)
check(eyeLow < K.Floor + 0.5, `and the camera goes down with it ({eyeLow})`)
check(chamber, "it lands where the claw machine's toys do")
Mock.step(3.5)
check(string.find(game.texts(), "Smash Value", 1, true) and (string.find(game.texts(), "gold peg", 1, true) ~= nil) == (game.last.result.pegs > 0), "the same reveal, with the gold pegs that were hit")
untilTrue("the end", 12, function()
	press() -- the first may only finish the counting
	return not DropGame.playing()
end)
check(restored(), "everything is put back")
check(session.data.drops == 1 and session.data.won[result.id] >= 1, "the win is saved")
check(session.from == "drop", "the toy comes up Toy Drop's own chute")
Mock.step(1)
check(#toys:GetChildren() == 7, "new toys are dealt")

-- skipping every part of it ---------------------------------------------------------------------------------
local began = Mock.now
open()
began = Mock.now
for _, d in toys:GetChildren() do
	ball = if d.Name == "Capsule" then d else ball
end
press()
Mock.step(0.25)
press() -- the cards
Mock.step(0.25)
-- a click never ends the fall: the capsule goes on to the bottom, only faster and faster
local early = ballY()
press()
Mock.step(1 / 60)
check(math.abs(ballY() - early) < 1, "a click in the fall does not jump the capsule")
local lowest, before, steps = ballY(), ballY(), {}
local dropped = Mock.now
while last.dropAim and #steps < 90 and ball.Parent do
	Mock.step(1 / 60)
	before, lowest = lowest, math.min(lowest, ballY())
	table.insert(steps, before - lowest)
end
check(lowest < K.Floor + K.ToyTall + 0.6, `it reaches the cup ({lowest})`)
check(#steps < 60, `soon after ({Mock.now - dropped})`)
local jump = 0
for _, step in steps do
	jump = math.max(jump, step)
end
check(jump < 1.6, `every bit of the way down is shown ({jump})`)
Mock.step(0.15)
press() -- the toy going down
untilTrue("the skipped win", 2, function()
	return last.result and string.find(game.texts(), "Smash Value", 1, true)
end)
check(Mock.now - began < 2.2, `clicking through takes no time ({Mock.now - began})`)
Mock.step(0.9)
press()
untilTrue("the end", 6, function()
	press()
	return not DropGame.playing()
end)
check(restored(), "and everything is put back")

-- capsules --------------------------------------------------------------------------------------------------------
table.clear(last)
game.toServer:FireServer("dropPlay")
Mock.step(0.3)
check(not last.dropAim and last.toast, "no capsule, no drop")
local function smash()
	if not session.pad then
		ToyPad.set(session, Mock.require(Arcade.server:FindFirstChild("ToyList")).byTier[1][1], 1, 0, nil, nil)
	end
	ToyPad.finish(session)
	Mock.step(0.3)
end
while session.data.dropSmashed ~= 0 do
	smash()
end
local had = session.data.capsules
for _ = 1, Economy.Drop.every do
	smash()
end
check(session.data.capsules == had + 1 and last.capsule, "every third toy the player smashes makes one")
Mock.step(1.2)

-- F skips all of it, and a chute left alone lets go by itself
session.data.capsules = 5
session.dirty = true
Mock.step(0.3)
open()
untilTrue("the chute to let go", K.Aim + 1, function()
	return last.dropRolls
end)
Mock.step(0.2)
press("F")
untilTrue("the prize", 1, function()
	return last.result
end)
player.Character:FindFirstChildOfClass("Humanoid").Died:Fire()
Mock.step(0.3)
check(not DropGame.playing(), "dying closes it")
-- called off before the capsule fell: it comes back
had = session.data.capsules
open()
check(session.data.capsules == had - 1 and session.game, "playing")
player.Character:FindFirstChildOfClass("Humanoid").Died:Fire()
Mock.step(0.3)
check(session.data.capsules == had and not session.game and restored(), "a drop called off gives the capsule back")
-- once the cards are known there is no way back: leaving or dying lands the capsule as it was
for _, way in { "die", "leave" } do
	session.data.pad, session.data.stash = nil, {}
	if session.pad then
		ToyPad.finish(session)
	end
	open()
	had = session.data.capsules
	press()
	Mock.step(0.1)
	local rolled = last.dropRolls
	local cups, lean = Drop.deal(Economy, last.dropAim.cups, last.dropAim.lit, rolled.rolls.cards)
	local path = Drop.path(Economy, rolled.column, lean, rolled.rolls, table.create(Drop.Rows, 0))
	local due = cups[Drop.cupAt(path[#path])].id
	local drops = session.data.drops
	if way == "die" then
		player.Character:FindFirstChildOfClass("Humanoid").Died:Fire()
		Mock.step(0.3)
	else
		game.rejoin()
		machine = plot:FindFirstChild("DropMachine") -- the room emptied and was built again
		session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
		game.toServer:FireServer("ready")
		DropGame.leave()
		Mock.step(0.3)
	end
	check(session.data.capsules == had and session.data.drops == drops + 1 and not session.game, way .. ": the capsule is spent")
	check(session.data.pad and session.data.pad.id == due, way .. ": and its own toy is on the pad")
end
-- the plate of help draws the caps of whatever is being pressed
do
	local input = Mock.game:GetService("UserInputService")
	session.data.capsules = 5
	session.dirty = true
	Mock.step(0.3)
	local function help(): string
		local plate = player:FindFirstChild("PlayerGui"):FindFirstChild("ClawHud", true):FindFirstChild("Tip")
		local said = {}
		for _, d in plate:GetDescendants() do
			if d.ClassName == "TextLabel" and d.Text ~= "" then
				table.insert(said, d.Text)
			end
		end
		return table.concat(said, " ")
	end
	input.LastInputTypeChanged:Fire(Enum.UserInputType.Gamepad1)
	Mock.lastInput = Enum.UserInputType.Gamepad1
	open()
	check(string.find(help(), "A let go", 1, true), "a gamepad gets its own cap: " .. help())
	press("ButtonA")
	Mock.step(0.2)
	press("ButtonA")
	Mock.step(0.1)
	check(string.find(help(), "LB RB A speed up", 1, true), "through the fall: " .. help())
	Mock.lastInput = Enum.UserInputType.Keyboard
	input.LastInputTypeChanged:Fire(Enum.UserInputType.Keyboard)
	check(string.find(help(), "A D SPACE speed up", 1, true), "and a key press brings the keys back: " .. help())
	player.Character:FindFirstChildOfClass("Humanoid").Died:Fire()
	Mock.step(0.3)
	had = session.data.capsules
end
-- the server lets go by itself while the screen still aims (a phone in the background): the screen follows
do
	session.data.capsules, session.dirty = 5, true
	table.clear(last)
	open()
	Mock.require(Arcade.server:FindFirstChild("DropGame")).stop(session, Mock.now)
	Mock.step(0.2)
	check(last.dropRolls and not string.find(game.texts(), "to let go", 1, true), "the chute stops on this screen too")
	press("F")
	untilTrue("the win after it", 4, function()
		return last.result
	end)
	player.Character:FindFirstChildOfClass("Humanoid").Died:Fire()
	Mock.step(0.3)
	had = session.data.capsules
end
-- nonsense from a client changes nothing
for _, message in { { "dropStop", "x" }, { "dropStop", { time = 1e9 } }, { "dropLand", { nudges = 4 } }, { "dropUp", "x" }, { "dropUp", 99 } } do
	game.toServer:FireServer(message[1], message[2])
	Mock.step(0.1)
end
check(session.data.capsules == had and session.data.dropStage == 1, "bad messages do nothing")
-- a screen that never answers still wins its toy
open()
session.data.capsules = 3
DropGame.leave()
game.toServer:FireServer("dropStop", { time = Mock.now })
table.clear(last)
untilTrue("the server's own end", K.Longest + 4, function()
	return last.result
end)

Arcade.done("Toy Drop play")
