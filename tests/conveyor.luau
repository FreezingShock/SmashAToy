-- lune run tests/conveyor        (from the game folder)
-- The queue belt: what stands on it, what goes down the hatch, and that no waiting toy is ever
-- lost or doubled across a rejoin.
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

math.randomseed(5)
local server, client, shared = Mock.loadProject(root)
local function load(name)
	return Mock.require(shared:FindFirstChild(name))
end
local Config, Rules, Layout = load("Config"), load("Rules"), load("MapLayout")
local belt = Layout.queueBelt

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

local saves = require("./saves")
local toServer
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.step(1)
toServer = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer")
local latest -- what the screen was last told
Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToClient").OnClientEvent:Connect(function(kind, payload)
	latest = if kind == "state" then payload else latest
end)

local plot
local function findPlot()
	for _, model in Mock.workspace.Factories:GetChildren() do
		if model:GetAttribute("Owner") == 42 then
			plot = model
		end
	end
end
findPlot()
local function conveyor()
	return plot:FindFirstChild("Conveyor")
end
local function onBelt()
	return conveyor():FindFirstChild("Queue"):GetChildren()
end
local function onPad()
	return plot:FindFirstChild("Toy"):GetChildren()
end
local function named(parent, name)
	for _, d in parent:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local function waiting(): (boolean, string)
	local board = named(conveyor(), "Waiting")
	return board.Enabled, board:FindFirstChildOfClass("TextLabel").Text
end

local function rejoin(change)
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	if change then
		saves.edit(42, change)
	end
	players.PlayerAdded:Fire(player)
	Mock.step(0.3)
	findPlot()
end

local ids = { "sir_quackers", "biscuit_bot" }
for _, id in ids do
	assert(shared:FindFirstChild("Toys"):FindFirstChild(id), "test toy " .. id .. " is gone")
end
local function line(n: number)
	local list = {}
	for i = 1, n do
		-- `removed` marks each record, so the order can be followed through the save
		list[i] = { id = ids[(i - 1) % 2 + 1], mult = 1 + i / 100, removed = 0 }
	end
	return list
end
local function mults(list)
	local out = {}
	for _, record in list do
		table.insert(out, string.format("%.2f", record.mult))
	end
	return table.concat(out, " ")
end

-- nine waiting and nothing on the pad: six stand on the belt, three are a number
rejoin(function(data)
	data.pad, data.starter, data.stash = nil, true, line(9)
	data.stash[2].size = "colossal"
	data.stash[3].size, data.stash[3].trait = "tiny", "golden"
end)
check(#onBelt() == belt.shown, "the belt shows " .. belt.shown .. " toys, got " .. #onBelt())
local shown, text = waiting()
check(shown and text == "+3 WAITING", "the rest are counted: " .. text)
check(#onPad() == 0, "the pad waits a moment before the first toy")

-- every size fits the belt and the toys do not touch
local places = {}
for _, model in onBelt() do
	local low, high = V.one * math.huge, V.one * -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local half = part.CFrame.Rotation * part.Size
			half = V.new(math.abs(half.X), math.abs(half.Y), math.abs(half.Z)) / 2
			low, high = low:Min(part.Position - half), high:Max(part.Position + half)
		end
	end
	local size = high - low
	check(math.max(size.X, size.Y, size.Z) <= Config.Conveyor.ToyMax + 0.01, "a waiting toy fits the belt: " .. tostring(size))
	table.insert(places, { low.Z, high.Z })
end
table.sort(places, function(a, b)
	return a[1] < b[1]
end)
for i = 2, #places do
	check(places[i][1] >= places[i - 1][2] - 0.01, "waiting toys do not run into each other")
end

-- the front toy goes down the hatch and comes up on the pad
Mock.step(Config.Conveyor.Wait)
check(#onPad() == 1 and onPad()[1].Name == "sir_quackers", "the front toy arrives on the pad")
check(onPad()[1]:GetAttribute("Rise") and onPad()[1]:GetAttribute("Height") > 0, "it is told to rise")
check(#onBelt() == belt.shown, "the line closes up and the next one steps on")
check(select(2, waiting()) == "+2 WAITING", "one fewer waits")
check(#conveyor():FindFirstChild("Falling"):GetChildren() == 1, "one toy is falling into the hatch")
Mock.step(2)
check(#conveyor():FindFirstChild("Falling"):GetChildren() == 0, "and is gone afterwards")

-- leaving mid-queue keeps every toy, once, in order
rejoin()
local data = saves.record(42).Data
check(data.pad and string.format("%.2f", data.pad.mult) == "1.01", "the toy on the pad is saved")
check(mults(data.stash) == "1.02 1.03 1.04 1.05 1.06 1.07 1.08 1.09", "the line is saved in order: " .. mults(data.stash))
check(#onPad() == 1 and #onBelt() == belt.shown, "and comes back as it was")

-- leaving in the second between two toys, and again during the drop, loses nothing
rejoin(function(save)
	save.pad = nil
end)
rejoin()
check(#saves.record(42).Data.stash == 8, "leaving before the drop keeps the whole line")
Mock.step(Config.Conveyor.Wait + 0.2)
rejoin()
local after = saves.record(42).Data
check(after.pad and #after.stash == 7, "leaving during the drop keeps one on the pad and the rest in line")

-- six or fewer need no label
rejoin(function(save)
	save.stash = line(3)
end)
check(#onBelt() == 3 and not (waiting()), "a short line has no label")

-- choosing one from the queue swaps it with the toy on the pad, in the same place in line
rejoin(function(save)
	save.stash, save.pad = line(3), { id = "sir_quackers", mult = 1.5, removed = 0 }
end)
toServer:FireServer("placeToy", latest.stash[2].number)
Mock.step(Config.Conveyor.Wait + 0.5)
check(#onPad() == 1 and #onBelt() == 3, "one toy on the pad and the rest on the belt")
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
local swapped = saves.record(42).Data
check(#swapped.stash == 3 and swapped.stash[2].mult == 1.5 and swapped.pad.mult ~= 1.5, "the two traded places: " .. mults(swapped.stash))
-- an almost smashed toy, swapped in and out, never makes parts from nothing
players.PlayerAdded:Fire(player)
Mock.step(0.3)
rejoin(function(save)
	save.pad = { id = "biscuit_bot", mult = 1, removed = 0 }
	save.stash = { { id = "sir_quackers", mult = 1, removed = 1e6 }, { id = "biscuit_bot", mult = 1, removed = 1e6 } }
end)
for i = 1, 8 do
	toServer:FireServer("placeToy", latest.stash[i % 2 + 1].number)
	Mock.step(0.3)
end
check(latest.loose == 0, `{latest.loose} parts from nothing`)

-- a grown room takes the belt back with the pad
local before = conveyor():GetAttribute("Frame")
rejoin(function(save)
	save.coins, save.stash = 1e9, line(4)
end)
load("Economy").RoomExpansions.open = true -- switched off in play for now
toServer:FireServer("expand")
Mock.step(1)
local moved = conveyor():GetAttribute("Frame")
check((moved.Position - before.Position).Magnitude > 4, "the belt moves with the pad")
local pad = named(plot, "PadTop")
check(math.abs((moved:PointToObjectSpace(pad.Position)).Z) < 0.01, "and stays beside it")
check(#onBelt() == 4, "with its toys")
for _, model in onBelt() do
	check(math.abs(moved:PointToObjectSpace(model:GetAttribute("At")).X) < 0.01, "standing on the belt")
end

-- the client walks them along without errors
Mock.run(client)
Mock.step(2)
toServer:FireServer("placeToy", latest.stash[1].number)
for _ = 1, 60 do
	Mock.step(0.05)
end
local toy = onPad()[1]
check(toy, "a toy is up")
for _, model in onBelt() do
	check((model:GetPivot().Position - model:GetAttribute("At")).Magnitude < 8, "the client put the line in place")
end

players.PlayerRemoving:Fire(player)
Mock.step(0.5)
check(#onBelt() == 0, "the belt empties when the room is freed")
check(#Mock.errors == 0, "no errors: " .. table.concat(Mock.errors, "; "))

print(`OK: {passed} checks passed`)
process.exit(0)
