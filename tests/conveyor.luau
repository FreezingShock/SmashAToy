-- lune run tests/conveyor        (from the game folder)
-- The ceiling line: what hangs on it, what the arm drops on the pad, new toys from the hatch, sending
-- one next, and that no waiting toy is ever lost or doubled across a rejoin.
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
local spec, QueueLine = Layout.queueLine, load("QueueLine")
local K = Config.Conveyor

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
Mock.game:GetService("ReplicatedStorage"):SetAttribute("DevFlags", "movein") -- moving in: tests/moving_in
players.PlayerAdded:Fire(player)
Mock.step(1)
toServer = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer")
local latest -- what the screen was last told
Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToClient").OnClientEvent:Connect(function(kind, payload)
	latest = if kind == "state" then Mock.state else latest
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
	return parent:FindFirstChild(name, true)
end
local function screen(): string
	return named(conveyor(), "Says").Text
end
local function placed(place: number)
	for _, model in onBelt() do
		if model:GetAttribute("Place") == place then
			return model
		end
	end
	return nil
end

local function rejoin(change)
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	if change then
		saves.edit(42, change)
	end
	players.PlayerAdded:Fire(player)
	Mock.step(1) -- the room goes in first, a step a frame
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

-- nine waiting and nothing on the pad: five hang on the line, four are a number
rejoin(function(data)
	data.pad, data.starter, data.stash = nil, true, line(9)
	data.stash[2].size = "colossal"
	data.stash[3].size, data.stash[3].trait = "tiny", "golden"
end)
check(#onBelt() == spec.shown, "the line shows " .. spec.shown .. " toys, got " .. #onBelt())
check(screen() == "+4 WAITING", "the rest are counted: " .. screen())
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
	check(math.max(size.X, size.Y, size.Z) <= K.ToyMax + 0.01, "a waiting toy fits the line: " .. tostring(size))
	table.insert(places, { low.Z, high.Z })
end
table.sort(places, function(a, b)
	return a[1] < b[1]
end)
for i = 2, #places do
	check(places[i][1] >= places[i - 1][2] - 0.01, "waiting toys do not run into each other")
end

-- the arm brings the front toy, and the one that steps on comes up out of the hatch
Mock.step(K.Wait)
check(#onPad() == 1 and onPad()[1].Name == "sir_quackers", "the front toy arrives on the pad")
do
	local toy = onPad()[1]
	check(toy:GetAttribute("Arrive") and toy:GetAttribute("Carried"), "the arm is told to carry it")
	check(toy:GetAttribute("Small") > 0 and toy:GetAttribute("Small") < 1, "from its size on the line")
end
check(#onBelt() == spec.shown, "the line closes up and the next one steps on")
check(screen() == "+3 WAITING", "one fewer waits")
check(placed(5):GetAttribute("Enters") and not placed(4):GetAttribute("Enters"), "only the new one comes from the hatch")
Mock.step(2)

-- leaving mid-queue keeps every toy, once, in order
rejoin()
local data = saves.record(42).Data
check(data.pad and string.format("%.2f", data.pad.mult) == "1.01", "the toy on the pad is saved")
check(mults(data.stash) == "1.02 1.03 1.04 1.05 1.06 1.07 1.08 1.09", "the line is saved in order: " .. mults(data.stash))
check(#onPad() == 1 and #onBelt() == spec.shown, "and comes back as it was")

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

-- five or fewer need no number
rejoin(function(save)
	save.stash = line(3)
end)
check(#onBelt() == 3 and screen() == "3 WAITING", "a short line is just counted")
check(placed(3):GetAttribute("Enters") == nil, "toys kept from last time are already hanging")

-- standing under a waiting toy sends it next; the others keep their order
do
	local prompts = {}
	for _, d in conveyor():GetDescendants() do
		if d.ClassName == "ProximityPrompt" then
			table.insert(prompts, d)
		end
	end
	table.sort(prompts, function(a, b)
		return math.abs(a.Parent.Position.Z - plot.Bay.PadTop.Position.Z) < math.abs(b.Parent.Position.Z - plot.Bay.PadTop.Position.Z)
	end)
	check(#prompts == spec.shown - 1, "one spot for each place but the first")
	check(prompts[2].Enabled and not prompts[3].Enabled, "only under a toy")
	check(prompts[2].ObjectText ~= "", "it names the toy")
	local last = placed(3)
	local other = Mock.Instance.new("Player")
	rawget(other, "_props").UserId = 7
	prompts[2].Triggered:Fire(other)
	Mock.step(0.5)
	check(last:GetAttribute("Place") == 3, "nobody else can choose")
	local numbers = { latest.stash[1].number, latest.stash[2].number, latest.stash[3].number }
	prompts[2].Triggered:Fire(player)
	Mock.step(0.5)
	check(last:GetAttribute("Place") == 1, "the chosen toy goes to the front")
	local listed = latest.stash
	check(listed[1].number == numbers[3] and listed[2].number == numbers[1] and listed[3].number == numbers[2],
		"the ITEMS window lists the new order, each toy under its own number")
	rejoin()
	check(mults(saves.record(42).Data.stash) == "1.03 1.01 1.02", "and the order is saved: " .. mults(saves.record(42).Data.stash))
	-- the ITEMS window still finds the toy after it was sent forward, and the line keeps the rest
	local before = latest.stash
	prompts = {}
	for _, d in conveyor():GetDescendants() do
		if d.ClassName == "ProximityPrompt" and d.Enabled then
			table.insert(prompts, d)
		end
	end
	check(#before == 3, "all three still wait")
	prompts[1].Triggered:Fire(player)
	toServer:FireServer("placeToy", before[2].number)
	Mock.step(0.5)
	check(latest.toy.number == before[2].number and #onBelt() == #latest.stash, "ITEMS puts the right toy on the pad right after")
end

-- choosing one from the queue swaps it with the toy on the pad, in the same place in line
rejoin(function(save)
	save.stash, save.pad = line(3), { id = "sir_quackers", mult = 1.5, removed = 0 }
end)
toServer:FireServer("placeToy", latest.stash[2].number)
Mock.step(Config.Conveyor.Wait + 0.5)
check(#onPad() == 1 and #onBelt() == 3, "one toy on the pad and the rest on the line")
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

-- a grown room takes the line back with the pad
local before = conveyor():GetAttribute("Frame")
rejoin(function(save)
	save.coins, save.stash = 1e9, line(4)
end)
load("Economy").RoomExpansions.open = true -- switched off in play for now
toServer:FireServer("expand")
Mock.step(1)
local moved = conveyor():GetAttribute("Frame")
check((moved.Position - before.Position).Magnitude > 4, "the line moves with the pad")
local pad = named(plot, "PadTop")
check(math.abs((moved:PointToObjectSpace(pad.Position)).Z) < 0.01, "and stays level with it")
check(#onBelt() == 4, "with its toys")
for _, model in onBelt() do
	check(math.abs(moved:PointToObjectSpace(model:GetAttribute("Stand").Position).X - spec.x) < 0.01, "hanging from the rail")
end

-- the client walks them along without errors, also when a toy streams in before its parts
local late, lateParts = placed(4), {}
local lateRoot = late.PrimaryPart
check(lateRoot, "a waiting toy has a root to move it by")
for _, part in late:GetDescendants() do
	if part:IsA("BasePart") then
		table.insert(lateParts, { part = part, parent = part.Parent, at = part.CFrame })
	end
end
late.PrimaryPart = nil
for _, one in lateParts do
	one.part.Parent = nil
end
Mock.run(client)
Mock.step(1)
for _, one in lateParts do
	one.part.Parent = one.parent
end
late.PrimaryPart = lateRoot
Mock.step(1)
toServer:FireServer("placeToy", latest.stash[1].number)
Mock.step(0.3)
for _, d in conveyor():GetDescendants() do
	if d.ClassName == "ProximityPrompt" and d.Enabled and math.abs(moved:PointToObjectSpace(d.Parent.Position).Z - QueueLine.pose(4).Z) < 1 then
		d.Triggered:Fire(player)
	end
end
for _ = 1, 60 do
	Mock.step(0.05)
end
local toy = onPad()[1]
check(toy, "a toy is up")
check(late:GetAttribute("Place") == 1, "the late toy was sent to the front")
for _, model in onBelt() do
	local at = moved * QueueLine.pose(model:GetAttribute("Place"))
	check((model.PrimaryPart.Position - at.Position).Magnitude < 0.05, "every toy hangs in its place on the screen")
end

players.PlayerRemoving:Fire(player)
Mock.step(0.5)
check(not conveyor(), "the line goes when the room is freed: a free room is bare")
check(#Mock.errors == 0, "no errors: " .. table.concat(Mock.errors, "; "))

print(`OK: {passed} checks passed`)
process.exit(0)
