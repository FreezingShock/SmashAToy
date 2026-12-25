-- lune run tests/cannon_play   (from the game folder)
-- The Toy Cannon played through the real client: the menu, holding and letting go, misses, a hit, the toy
-- going down the trapdoor into the claw's reveal, skipping, fuses, and nonsense from a client.
-- Its upgrades are in tests/cannon_upgrade.luau, the rules in tests/cannon.luau.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, shared = Arcade.check, Arcade.shared
local V, CF, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum

local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local Cannon, Config, Economy = load("Cannon"), load("Config"), load("Economy")
local K, RULES = Config.Cannon, Economy.Cannon
K.Aim = 5 -- shorter than in the game

local game = Arcade.start()
game.enter()
local last, player, plot = game.last, game.player, game.plot
local camera = Mock.workspace.CurrentCamera
local function serverModule(name: string)
	return Mock.require(Arcade.server:FindFirstChild(name))
end
local ToyPad = serverModule("ToyPad")
local session = serverModule("Sessions").all[player]
local data = session.data
local CannonGame = Mock.require(Arcade.client:FindFirstChild("CannonGame"))
data.tier, data.cannonTier, data.cannonStage, data.fuses = 6, 5, 2, 5
serverModule("CannonGame").stock(session)
session.dirty = true
Mock.step(0.3)
local machine = plot:FindFirstChild("CannonMachine")
local origin = machine:GetAttribute("Origin")

local function hold(key: string?)
	Mock.bound.ToyCannon("ToyCannon", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode[key or "Space"] })
end
local function letGo(key: string?)
	Mock.bound.ToyCannon("ToyCannon", Enum.UserInputState.End, { KeyCode = Enum.KeyCode[key or "Space"] })
end
local function untilTrue(what: string, seconds: number, test: () -> any)
	local finish = Mock.now + seconds
	while not test() do
		assert(Mock.now < finish, "FAILED: waited too long for " .. what)
		Mock.step(1 / 60)
	end
end
-- on to the first ball
local function dice()
	check(CannonGame.phase() == "dice" and last.cannonRolls, "the dice roll before the first ball")
	Mock.step(K.Skip + 0.05)
	Mock.bound.ToyCannon("ToyCannon", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.Space })
	Mock.bound.ToyCannon("ToyCannon", Enum.UserInputState.End, { KeyCode = Enum.KeyCode.Space })
	Mock.step(0.05)
	check(CannonGame.phase() == "aim", "a press skips them")
end
local function open(watch: boolean?)
	table.clear(last)
	local point = game.plot:FindFirstChild("CannonMachine"):FindFirstChild("PromptPoint", true)
	game.goTo(point.Position)
	camera.CFrame = CF.new(origin * V.new(0, 8, 14))
	point:FindFirstChild("CannonOdds").Triggered:Fire(player)
	Mock.step(0.3)
	check(last.openCannon, "the machine opens its menu")
	game.click("Play")
	Mock.step(0.3 + Config.Insert.Time)
	if not watch then
		dice()
	end
end
-- no wind, so the shots below can be worked out for straight ahead
Cannon.winds = function(rules)
	return table.create(rules.Cannon.balls, 0)
end
-- and dice that do nothing, unless a test asks for some
local Drift = load("Drift")
local asked: { any } = { { id = "none" }, { id = "none" }, { id = "none" } }
Drift.roll = function()
	return table.clone(asked)
end
-- holds until letting go now, straight ahead, would do what `test` wants
local function shoot(what: string, test: (Cannon.Flight) -> boolean)
	local aim = last.cannonAim
	hold()
	local began = Mock.now
	untilTrue(what, 4, function()
		local held = Mock.now - began
		if held < K.Tap + 0.02 then
			return false
		end
		local rolled = session.game.rolled
		local shot = { yaw = 0, power = Cannon.power(rolled.rules, held), at = Mock.now - aim.start }
		return test(Cannon.fly(rolled.rules, rolled.toys, shot, rolled.winds[session.game.ball]))
	end)
	letGo()
end
local function miss(flight): boolean
	return flight.hit == nil
end
local function hit(flight): boolean
	return flight.hit ~= nil
end
local places = {} -- of the parts the game moves; the crown turns by itself
for _, name in { "Barrel", "Ring", "Bumper", "Doors" } do
	for _, d in machine:FindFirstChild(name):GetDescendants() do
		if d:IsA("BasePart") then
			places[d] = d.CFrame
		end
	end
end
local function restored(): boolean
	for part, at in places do
		if part.Parent and (part.CFrame.Position - at.Position).Magnitude > 1e-3 then
			return false
		end
	end
	return player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 16 and camera.CameraType == Enum.CameraType.Custom and not CannonGame.playing()
end

-- a whole round, watched ---------------------------------------------------------------------------------
ToyPad.finish(session) -- an empty pad for the prize
Mock.step(1)
open()
check(last.cannonAim and data.fuses == 4 and last.state.fuses == 4, "a round takes one fuse")
check(player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 0, "the character stands still")
check(string.find(game.texts(), "WIND", 1, true) and string.find(game.texts(), "POWER", 1, true), "the wind and the power are on show")
game.toServer:FireServer("play", 1)
Mock.step(0.2)
check(not last.aim, "the claw machine waits meanwhile")
local toys = Mock.workspace:FindFirstChild("CannonToys")
do
	-- the labels of toys near the ends lean to the middle, and no sliding toy asks for an outline
	local seen, leaned = 0, 0
	for _ = 1, 8 do
		Mock.step(0.1)
		for _, toy in toys:GetChildren() do
			local aura = toy:FindFirstChild("Aura")
			local label = aura and aura:FindFirstChild("Label")
			if label then
				local x, right = origin:PointToObjectSpace(aura.Position).X, label.StudsOffset.X
				seen += 1
				leaned += if right ~= 0 then 1 else 0
				check(math.abs(right) < 0.02 or right * x < 0, "a label only leans to the middle")
				check(math.abs(x) > 5 or math.abs(x + right) < 4.3, `and stays clear of the tunnels ({x} {right})`)
			end
			check(not aura or aura:GetAttribute("Restless"), "a sliding toy has no outline")
		end
	end
	check(seen == 0 or leaned > 0, "some of them lean")
end
local barrel = machine:FindFirstChild("Barrel"):FindFirstChild("BarrelMouth", true)
local x0 = origin:PointToObjectSpace(barrel.Position).X
hold("D")
Mock.step(0.4)
letGo("D")
Mock.step(0.3)
check(origin:PointToObjectSpace(barrel.Position).X > x0 + 0.2, "D turns the barrel to the right")
hold("A")
Mock.step(0.4)
letGo("A")
Mock.step(0.3)
CannonGame.update(0)
-- a click is not a shot
hold()
Mock.step(0.03)
letGo()
Mock.step(0.1)
check(session.game.ball == 1, "a click does not waste a ball")
local fired
Mock.step(0.1)
do -- the two turns cancel but for a frame; the shots below are worked out for straight ahead
	local real = Cannon.aim
	Cannon.aim = function(economy, yaw)
		return if math.abs(yaw) < 0.03 then 0 else real(economy, yaw)
	end
end
shoot("a miss", miss)
fired = Mock.now
Mock.step(0.05)
check(session.game.ball == 2, "the server takes the shot")
check(toys:FindFirstChild("Cannonball").Transparency == 0, "the ball flies")
untilTrue("the next ball", 4, function()
	return string.find(game.texts(), "hold to charge", 1, true) and Mock.now > fired + 0.5
end)
shoot("a hit", hit)
local row, low, eyeLow = nil, math.huge, math.huge
untilTrue("the win", 4, function()
	return last.result
end)
row = last.result.row
check(last.result.machine == "cannon" and last.result.id and row and not last.result.missed, "the toy it touched is won")
local chamber
for _ = 1, 240 do
	Mock.step(1 / 60)
	for _, toy in toys:GetChildren() do
		if toy:IsA("Model") then
			for _, part in toy:GetDescendants() do
				low = if part:IsA("BasePart") then math.min(low, origin:PointToObjectSpace(part.Position).Y) else low
			end
		end
	end
	local eye = origin:PointToObjectSpace(camera.CFrame.Position)
	if math.abs(eye.X) < 8 and math.abs(eye.Z) < 20 then
		eyeLow = math.min(eyeLow, eye.Y)
	end
	chamber = chamber or Mock.workspace:FindFirstChild("PrizeChamber")
end
check(low < K.Deck - 1.5, `the toy drops through the trapdoor ({low})`)
check(eyeLow < K.Deck + 0.5, `and the camera goes down with it ({eyeLow})`)
check(chamber, "it lands where the claw machine's toys do")
Mock.step(3.5)
check(string.find(game.texts(), "Smash Value", 1, true) and (string.find(game.texts(), "Through the gold ring", 1, true) ~= nil) == (game.last.result.ring == true), "the same reveal, with the gold ring if the ball went through it")
check(not player:FindFirstChild("PlayerGui"):FindFirstChild("WindBox", true).Parent.Visible, "the balls and the wind are gone from the reveal")
untilTrue("the end", 14, function()
	if string.find(game.texts(), "Smash Value", 1, true) then
		hold()
	end
	return not CannonGame.playing()
end)
check(restored(), "everything is put back")
check(data.cannons == 1 and data.won[last.result.id] >= 1, "the win is saved")
check(session.from == "cannon", "the toy comes up the Toy Cannon's own chute")
Mock.step(1.5)
check(#toys:GetChildren() == 23, "new toys stand on the shelves")
check(session.pad, "the toy is on the pad")
do -- and it can be smashed as soon as the arm has set it down
	Mock.step(3)
	local toy = session.pad
	game.goTo(game.padPosition + V.new(0, 0, 9))
	for _ = 1, 3 do
		Mock.mouse.Hit = CF.new(game.padPosition + V.new(0, 1.5, 0))
		local hammer = game.character:FindFirstChild("Hammer")
		hammer.Activated:Fire()
		hammer.Deactivated:Fire()
		Mock.step(0.6)
	end
	check(session.pad ~= toy or toy.grid.count < toy.grid.total, "a hammer breaks it")
end

-- skipping, and three misses ------------------------------------------------------------------------------------
open()
local began = Mock.now
for i = 1, RULES.balls do
	shoot("a miss", miss)
	Mock.step(K.Skip + 0.05)
	hold() -- to the end of the flight
	letGo()
	Mock.step(K.Skip + 0.05)
	hold() -- on to the next ball, or to the prize
	letGo()
	Mock.step(0.05)
end
untilTrue("the plain toy", 3, function()
	return last.result and string.find(game.texts(), "Smash Value", 1, true)
end)
check(last.result.missed and not last.result.trait, "three misses still win a plain toy")
check(Mock.now - began < 12, "clicking through takes no time")
player.Character:FindFirstChildOfClass("Humanoid").Died:Fire()
Mock.step(0.3)
check(not CannonGame.playing(), "dying closes it")

-- F goes straight to the prize; a round left alone fires by itself
open()
shoot("a hit", hit)
Mock.step(K.Skip + 0.05)
hold("F")
untilTrue("the prize", 1, function()
	return last.result and string.find(game.texts(), "Smash Value", 1, true)
end)
CannonGame.leave()
Mock.step(0.5)
open()
untilTrue("the ball to go by itself", K.Aim + 5, function()
	return last.result or (session.game and session.game.ball == 2)
end)
player.Character:FindFirstChildOfClass("Humanoid").Died:Fire()
Mock.step(0.3)
check(not session.game or session.game.ball > 1, "a round with a ball gone is not given back")

-- fuses ------------------------------------------------------------------------------------------------------------
untilTrue("the server to finish the round", 30, function()
	return not session.game
end)
data.fuses = 1
session.dirty = true
Mock.step(0.3)
game.toServer:FireServer("cannonPlay")
Mock.step(0.1)
check(data.fuses == 0 and session.game.phase == "load", "the last fuse")
game.toServer:FireServer("cannonFire", { time = Mock.now, yaw = 0, held = 1 })
Mock.step(0.05)
check(session.game.ball == 1, "no shot before the dice")
player.Character:FindFirstChildOfClass("Humanoid").Died:Fire()
Mock.step(0.3)
check(data.fuses == 1 and not session.game and restored(), "a round called off before the dice gives the fuse back")
do
	local cannons = data.cannons
	open(true)
	game.toServer:FireServer("cannonNoshow")
	Mock.step(0.1)
	check(session.game and data.fuses == 0, "once the dice are out there is no way back to a new throw")
	player.Character:FindFirstChildOfClass("Humanoid").Died:Fire()
	Mock.step(0.3)
	check(data.fuses == 0 and not session.game and data.cannons == cannons + 1 and restored(), "dying then wins a plain toy")
end

data.fuses = 0
table.clear(last)
game.toServer:FireServer("cannonPlay")
Mock.step(0.3)
check(not last.cannonAim and last.toast, "no fuse, no round")
for _, message in { { "cannonFire", "x" }, { "cannonFire", { time = 1e9, yaw = 0, held = 1 } }, { "cannonFire", { time = Mock.now, yaw = "a", held = 0 / 0 } }, { "cannonUp", "x" }, { "cannonUp", 99 } } do
	game.toServer:FireServer(message[1], message[2])
	Mock.step(0.1)
end
check(data.cannonStage == 2 and not session.game, "bad messages do nothing")

Arcade.done("Toy Cannon play")
