-- lune run tests/workers        (from the game folder)
-- The worker smash stations: who gets one, what is broken there, what it is worth and clean-up.
local process = require("@lune/process")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local V = roblox.Vector3
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

math.randomseed(3)
local server, client, shared = Mock.loadProject(root)
local function load(name)
	return Mock.require(shared:FindFirstChild(name))
end
local Workers, Rules, Economy = load("Workers"), load("Rules"), load("Economy")

do
	local data = Rules.newData()
	check(next(Workers.stations(data, 3)) == nil, "nobody hired, no stations")
	data.workers = { sweeper = 1, cashier = 1, basher = 1, stocker = 1 }
	local given = Workers.stations(data, 3)
	check(given.basher == 1 and given.cashier == 2 and given.stocker == 3 and not given.sweeper, "three stations, the Sweeper waits")
	data.resting.basher = true
	given = Workers.stations(data, 3)
	check(given.cashier == 1 and given.sweeper == 3 and not given.basher, "a resting worker gives up its station")
	for level = 1, Workers.MaxLevel do
		check(Workers.Station.share[level] < 0.2 and Workers.Station.swing[level] > 1, "stations pay little, level " .. level)
	end
end

Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
player.Name = "Tester"
rawget(player, "_props").UserId = 42
player.DisplayName = "Tester"
Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
local character = Mock.Instance.new("Model", Mock.workspace)
local rootPart = Mock.Instance.new("Part", character)
rootPart.Name = "HumanoidRootPart"
Mock.Instance.new("Humanoid", character)
player.Character = character

-- join once to make a save, then change it and come back
local saves = require("./saves")
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.step(1)
players.PlayerRemoving:Fire(player)
Mock.step(1)
saves.edit(42, function(data)
	data.coins, data.tier, data.starter, data.pad = 100, 3, true, nil
	data.bagValue, data.bagVoxels = 0, 0
	data.workers = { basher = 5 }
end)
players.PlayerAdded:Fire(player)
Mock.step(1)

local plot
for _, model in Mock.workspace.Factories:GetChildren() do
	if model:GetAttribute("Owner") == 42 then
		plot = model
	end
end
check(plot, "player was given a plot")
rootPart.CFrame = roblox.CFrame.new(0, 3, 0) -- out in the hall, collecting nothing
local stations = plot:FindFirstChild("Stations")
local function toyOn(i: number)
	return stations:FindFirstChild("Station" .. i):FindFirstChild("StationToy")
end
local function bot()
	for _, room in Mock.game:GetService("ReplicatedStorage"):FindFirstChild("WorkerState"):GetChildren() do
		local found = room:FindFirstChild("basher")
		if found then
			return found
		end
	end
	return nil
end

-- walks to the station, gets a toy and breaks it into parts
local sawToy, sawWork, pieces = false, false, 0
for _ = 1, 400 do
	Mock.step(0.25)
	sawToy = sawToy or #toyOn(1):GetChildren() > 0
	sawWork = sawWork or bot():GetAttribute("Act") == "work"
	pieces = math.max(pieces, #plot.Loose:GetChildren())
end
check(sawToy and sawWork and pieces > 0, "the worker breaks a toy at its station")
check(pieces <= Workers.Station.maxLoose + 4, "station parts stop piling up: " .. pieces)
check(#toyOn(2):GetChildren() == 0, "a station without a worker stays empty")

-- everything on the floor is worth a small share of real toys
local Loose = Mock.require(server:FindFirstChild("Loose"))
local value = 0
for _, piece in Loose.list(player) do
	check(not piece.core, "stations drop no Core")
	value += piece.value
end
check(value > 0 and value < 100 * 400 / 30 * Workers.Station.share[5], "station parts are cheap: " .. value)

-- leaving empties the stations
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
check(#toyOn(1):GetChildren() == 0, "the station is cleared when the room is freed")
local left = saves.record(42).Data
check(left.coins == 100, "nothing is paid without selling")
check(left.bagValue > 0 and left.bagValue < value + 1, "parts on the floor are banked")

print(`OK: {passed} checks passed`)
process.exit(0)
