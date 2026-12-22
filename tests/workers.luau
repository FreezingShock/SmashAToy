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
		check(Workers.Station.share[level] <= 0.5 and Workers.Station.swing[level] > 1, "stations pay under half, level " .. level)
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
	data.workers = { basher = 1 }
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

-- walks to the station, gets a toy and is paid as it breaks it
local function coins(): number
	return Mock.game:GetService("ReplicatedStorage"):FindFirstChild("WorkerState") and bot():GetAttribute("Pay") or 0
end
local sawToy, sawWork, first = false, false, nil
for step = 1, 400 do
	Mock.step(0.25)
	sawToy = sawToy or #toyOn(1):GetChildren() > 0
	sawWork = sawWork or bot():GetAttribute("Act") == "work"
	first = first or (coins() > 0 and step * 0.25)
end
check(sawToy and sawWork, "the worker breaks a toy at its station")
check(first and first < 15, "coins arrive within seconds of being hired: " .. tostring(first))
check((bot():GetAttribute("PaySeq") or 0) > 20, "it keeps being paid: the station never stalls")
check(bot():GetAttribute("Status") == "No toy on your pad", "it says why it is not at your pad")
check(Mock.require(server:FindFirstChild("Loose")).count(player) == 0, "stations leave nothing on the floor")
check(#toyOn(2):GetChildren() == 0, "a station without a worker stays empty")

-- leaving empties the stations
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
check(#toyOn(1):GetChildren() == 0, "the station is cleared when the room is freed")
local left = saves.record(42).Data
check(left.coins > 100, "the station paid coins")
check(left.bagValue == 0, "station toys never fill the bag")

print(`OK: {passed} checks passed`)
process.exit(0)
