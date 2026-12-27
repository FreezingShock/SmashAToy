-- lune run tests/leaving   (from the game folder)
-- Players leaving: the save is written and the room goes to whoever comes next, even when a step fails.
local fs = require("@lune/fs")
local Mock = require("./mock")
local saves = require("./saves")

local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local server, _, shared = Mock.loadProject(if fs.isFile("default.project.json") then "." else "..")
local Rules = Mock.require(shared:FindFirstChild("Rules"))
Mock.run(server)
local players = Mock.game:GetService("Players")
local rooms = Mock.workspace.Factories
local kicked: { [any]: string } = {}
Mock.onKick = function(who, reason)
	kicked[who] = reason
end

local function join(id: number): any
	local player = Mock.Instance.new("Player")
	rawget(player, "_props").UserId = id
	player.Name, player.DisplayName = "Player" .. id, "Player" .. id
	Mock.Instance.new("PlayerGui", player)
	Mock.Instance.new("Backpack", player)
	player.Parent = players
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	return player
end
-- as in Studio, the player is already out of the game when the server hears of it
local function leave(player: any)
	player.Parent = nil
	players.PlayerRemoving:Fire(player)
	Mock.step(1)
end
local function roomOf(id: number): any
	for _, room in rooms:GetChildren() do
		if room:GetAttribute("Owner") == id then
			return room
		end
	end
	return nil
end
local function warned(text: string): boolean
	for _, warning in Mock.warnings do
		if string.find(warning, text, 1, true) then
			return true
		end
	end
	return false
end
local function save(id: number, coins: number)
	saves.put(id, { Data = { version = Rules.VERSION, coins = coins, starter = true, tier = 3, clawStage = 2, won = {}, upgrades = {} },
		MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
end

-- a full server
local here = {}
for id = 1, 6 do
	save(id, id * 100)
	here[id] = join(id)
	check(roomOf(id), `player {id} gets a room`)
end
local extra = join(7)
check(not roomOf(7) and kicked[extra], "a seventh player is told that every room is taken")
extra.Parent = nil

-- someone leaves, someone else gets that room
local room = roomOf(3)
local machine = room:FindFirstChild("ClawMachine")
check(machine:GetAttribute("Look") == "claw_rare_2", "the room shows its owner's claw machine")
leave(here[3])
check(not roomOf(3) and room:GetAttribute("Owner") == nil, "the room is free")
check(machine.Parent == nil and not room:GetAttribute("Furnished") and not room:FindFirstChild("ClawMachine"), "and bare again")
check(not warned("[Leave]"), "nothing failed on the way out")
check(saves.record(3).Data.coins == 300, "their coins are saved")
save(8, 800)
here[8] = join(8)
Mock.step(1) -- the room goes in over a few frames
check(roomOf(8) == room and not kicked[here[8]], "the next player gets that room")
machine = room:FindFirstChild("ClawMachine")
check(table.find(machine:GetPersistentPlayers(), here[8]), "with its machine kept loaded for them")

-- steps that fail stop neither the save nor the room
local Loose, World = Mock.require(server:FindFirstChild("Loose")), Mock.require(server:FindFirstChild("World"))
local drain, setSize = Loose.drain, World.setSize
Loose.drain = function()
	error("broken on purpose")
end
World.setSize = Loose.drain
leave(here[8])
Loose.drain, World.setSize = drain, setSize
check(warned("[Leave] loose parts") and warned("[Leave] room size"), "failures are reported by name")
check(saves.record(8).Data.coins == 800 and not saves.record(8).MetaData.ActiveSession, "the save is still written and let go")
save(9, 900)
here[9] = join(9)
check(roomOf(9) == room and not kicked[here[9]], "and the room is still free for the next player")

print(`OK: {passed} leaving checks passed`)
