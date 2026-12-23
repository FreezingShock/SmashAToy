-- lune run tests/spawn            (from the game folder)
-- Where players start: always their own room; on the very first visit, by their free toy.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V = roblox.Vector3
local check, load = Arcade.check, Arcade.load
local Rules = load("Rules")
local Rooms = Mock.require(Arcade.shared:FindFirstChild("Rooms"))
local rooms

-- which room a body stands in, or nil for the hall
local function roomAt(body: any): number?
	for i = 1, 6 do
		if Rooms.contains(i, 0, body.Position) then
			return i
		end
	end
	return nil
end
local function roomOf(id: number): any
	for i = 1, 6 do
		if rooms["Plot" .. i]:GetAttribute("Owner") == id then
			return i
		end
	end
	return nil
end
local function newBody(): any
	local model = Mock.Instance.new("Model")
	local part = Mock.Instance.new("Part", model)
	part.Name, part.Color, part.Size = "HumanoidRootPart", roblox.Color3.new(1, 1, 1), V.new(2, 2, 1)
	Mock.Instance.new("Attachment", model.HumanoidRootPart).Name = "RootAttachment"
	Mock.Instance.new("Humanoid", model).Health = 100
	model.Parent = Mock.workspace
	return model
end
local function respawn(player: any): any
	player.Character.Humanoid.Health = 0
	player.Character.Humanoid.Died:Fire()
	Mock.step(1.5)
	player.Character.Parent = nil
	player.Character = newBody()
	player.CharacterAdded:Fire(player.Character)
	Mock.step(0.5)
	return player.Character.HumanoidRootPart
end

-- which saves count as never played
check(Rules.neverPlayed(Rules.newData()), "a new save has never been played")
for name, change in {
	starter = function(d) d.starter = true end,
	coins = function(d) d.coins = 5 end,
	grabs = function(d) d.grabs = 1 end,
	won = function(d) d.won.biscuit_bot = 1 end,
	bag = function(d) d.bagVoxels = 3 end,
} do
	local data = Rules.newData()
	change(data)
	check(not Rules.neverPlayed(data), name .. " means it has been played")
end

-- a first visit, on the player's own screen: in their Arcade, facing the free toy
local game = Arcade.start()
rooms = Mock.workspace.Factories
local mine = roomOf(Arcade.USER)
check(roomAt(game.rootPart) == mine, "a new player starts in their own Arcade")
local pad = rooms["Plot" .. mine]:FindFirstChild("PadTop", true)
local toPad = (pad.Position - game.rootPart.Position) * V.new(1, 0, 1)
check(toPad.Magnitude <= 18, "within a hammer's reach of the pad, got " .. toPad.Magnitude)
check((game.rootPart.CFrame.LookVector * V.new(1, 0, 1)).Unit:Dot(toPad.Unit) > 0.9, "facing the toy")
game.buttonNamed("^ PLAY$").Activated:Fire()
Mock.step(0.5)
check(#game.toyFolder:GetChildren() == 1, "the free toy waits on their pad")
check(string.find(game.texts(), "Smash ", 1, true) and not string.find(game.texts(), "Go to your", 1, true), "the card says to smash it")
local color = load("ArcadeColors").List[mine].name
game.rootPart.CFrame = roblox.CFrame.new(0, 4, 0)
Mock.step(0.1)
check(string.find(game.texts(), `Go to your {color} Arcade!`, 1, true), "walking out points them back")
game.rootPart.Color = roblox.Color3.new(1, 1, 1) -- the teleport cubes take it
game.click("QuestButton")
Mock.step(3)
check(roomAt(game.rootPart) == mine, "the card's button takes them there")

-- every later arrival: on the room's centre line, inside the door, looking straight at the back wall
local function straight(body: any, room: number, what: string)
	local floor = rooms["Plot" .. room]:FindFirstChild("PadTop", true)
	local off, look = body.Position - floor.Position, body.CFrame.LookVector
	check(math.abs(off.X) < 0.5, what .. " is centred, off by " .. off.X)
	check(math.abs(look.X) < 0.01 and look.Z * off.Z < 0, what .. " looks straight in, got " .. tostring(look))
end

-- dying, even on the first visit
local again = respawn(game.player)
check(roomAt(again) == mine, "a respawn is in their own room")
straight(again, mine, "a respawn")

-- on a phone Roblox's camera is off while it is turned (its follow camera would undo the turn)
local camera, input = Mock.workspace.CurrentCamera, Mock.game:GetService("UserInputService")
input.TouchEnabled = true
local Scriptable, Custom = roblox.Enum.CameraType.Scriptable, roblox.Enum.CameraType.Custom
camera.CameraType, camera.CFrame = Custom, roblox.CFrame.new(0, 50, 0)
again = respawn(game.player)
Mock.step(1)
check(camera.CameraType == Custom, "and on again afterwards")
check(camera.CFrame.LookVector:Dot(again.CFrame.LookVector) > 0.8, "looking the way they face")
input.TouchEnabled = false

-- the next visit, with nothing done but the free toy
game.players.PlayerRemoving:Fire(game.player)
Mock.step(0.5)
game.player.Character = newBody()
game.players.PlayerAdded:Fire(game.player)
Mock.step(1)
mine = roomOf(Arcade.USER)
check(roomAt(game.player.Character.HumanoidRootPart) == mine, "the second visit starts in their room")
straight(game.player.Character.HumanoidRootPart, mine, "the second visit")

-- two more players at once: one with an old save, one new
local function join(id: number): any
	local player = Mock.Instance.new("Player")
	player.Name, player.DisplayName = "P" .. id, "P" .. id
	rawget(player, "_props").UserId = id
	Mock.Instance.new("Backpack", player)
	player.Character = newBody()
	player.Parent = game.players
	game.players.PlayerAdded:Fire(player)
	return player
end
saves.put(7, { Data = { coins = 50, won = { sir_quackers = 2 } }, MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} },
	GlobalUpdates = { 0, {} } })
local old, new = join(7), join(8)
Mock.step(1)
check(roomOf(7) ~= roomOf(8) and roomOf(7) ~= mine, "everyone has their own room")
check(roomAt(old.Character.HumanoidRootPart) == roomOf(7), "an old save starts in its own room")
check(roomAt(new.Character.HumanoidRootPart) == roomOf(8), "a new player starts in their own room")
check(roomAt(respawn(old)) == roomOf(7) and roomAt(respawn(new)) == roomOf(8), "and each comes back to their own")

Arcade.done("spawn")
