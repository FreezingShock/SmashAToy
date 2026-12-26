-- lune run tests/rise        (from the game folder)
-- A new toy dropped on the pad ends exactly where the server put it, also when parts of it
-- turn up or are rebuilt half way through.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local V, CF = roblox.Vector3, roblox.CFrame
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local _, client, shared = Mock.loadProject(root)
local Config = Mock.require(shared:FindFirstChild("Config"))
local Chute = Mock.require(shared:FindFirstChild("Chute"))
local QueueLine = Mock.require(shared:FindFirstChild("QueueLine"))
local ARRIVAL = QueueLine.Arrival + 0.1
local BeltQueue = Mock.require(client:FindFirstChild("BeltQueue", true))
BeltQueue.init()

local factories = Mock.Instance.new("Folder", Mock.workspace)
factories.Name = "Factories"
local plot = Mock.Instance.new("Model", factories)
local pad = Mock.Instance.new("Folder", plot)
pad.Name = "Toy"

local function frameless(chute)
	return V.new(chute.station.X, 0, chute.station.Z)
end
local function block(model, y: number)
	local part = Mock.Instance.new("Part", model)
	part.CFrame, part.Size = CF.new(0, y, 0), V.new(2, 2, 2)
	return part
end
local function newToy(height: number)
	local model = Mock.Instance.new("Model", pad)
	model:SetAttribute("Floor", CF.new(0, 0, 0))
	model:SetAttribute("Small", 4.2 / height)
	model:SetAttribute("Carried", true)
	model:SetAttribute("Arrive", Mock.workspace:GetServerTimeNow())
	return model
end
local function play(seconds: number)
	for _ = 1, math.ceil(seconds * 30) do
		Mock.step(1 / 30)
		BeltQueue.update()
	end
end

local model = newToy(20)
local first = block(model, 1)
BeltQueue.update()
check(first.CFrame.Position.Y > 10 and first.Size.X < 1, "the toy starts up on the line, small")
play(ARRIVAL / 3)
local late = block(model, 10) -- arrives, or is rebuilt, at its true place
play(ARRIVAL)
check(math.abs(first.CFrame.Position.Y - 1) < 1e-3, "the first part ends on its own place")
check((first.Size - V.new(2, 2, 2)).Magnitude < 1e-3, "and is full size")
check(math.abs(late.CFrame.Position.Y - 10) < 1e-3, `a late part is not left in the air (at {late.CFrame.Position.Y})`)

-- an empty model whose parts all come later
local empty = newToy(8)
BeltQueue.update()
play(ARRIVAL / 3)
local only = block(empty, 2)
play(ARRIVAL)
check(math.abs(only.CFrame.Position.Y - 2) < 1e-3, "parts that all come late land in place")

-- moved by the server half way, as when a room grows
local moved = newToy(8)
local part = block(moved, 2)
play(ARRIVAL / 3)
part.CFrame = CF.new(0, 2, 30)
play(ARRIVAL)
check((part.CFrame.Position - V.new(0, 2, 30)).Magnitude < 1e-3, "a server move is kept")

-- still swinging as the next toy arrives: the wobble runs before the arrival, as in init.client
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 42
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
plot:SetAttribute("Owner", 42)
local React = Mock.require(client:FindFirstChild("React", true))
pad:ClearAllChildren()
local struck = newToy(20)
local body = block(struck, 3)
local function frames(seconds: number, hitting: boolean)
	for i = 1, math.ceil(seconds * 30) do
		Mock.step(1 / 30)
		if hitting and i % 3 == 1 then
			React.hit(1, V.new(0, -0.5, 1))
		end
		React.update()
		BeltQueue.update()
	end
end
frames(ARRIVAL * 2, true)
frames(2, false) -- the last wobble dies away
check((body.CFrame.Position - V.new(0, 3, 0)).Magnitude < 1e-3, `a toy hit while it arrives lands in place (at {body.CFrame.Position})`)
check(struck:GetAttribute("Arrive") == nil, "the arrival is over")

-- and a swing that only starts to wobble it half way up
pad:ClearAllChildren()
struck = newToy(20)
body = block(struck, 3)
frames(ARRIVAL / 2, false)
frames(ARRIVAL * 2, true)
frames(2, false)
check((body.CFrame.Position - V.new(0, 3, 0)).Magnitude < 1e-3, `a wobble starting mid flight leaves it in place (at {body.CFrame.Position})`)

-- the chute: unseen while held, up the duct when let go, together at the station, down the rail to its place
do
	local line = Mock.Instance.new("Model", plot)
	line.Name = "Conveyor"
	line:SetAttribute("Frame", CF.new(0, 0, 0))
	local queue = Mock.Instance.new("Folder", line)
	queue.Name = "Queue"
	local stand = QueueLine.pose(5)
	local function newWaiting(from: string)
		local toy = Mock.Instance.new("Model", queue)
		local cube = Mock.Instance.new("Part", toy)
		cube.Size, cube.CFrame = V.new(1, 1, 1), stand
		toy.PrimaryPart = cube
		toy:SetAttribute("Stand", stand)
		toy:SetAttribute("Tall", 4)
		toy:SetAttribute("Place", 5)
		toy:SetAttribute("From", from)
		toy:SetAttribute("Enters", Mock.workspace:GetServerTimeNow())
		return toy, cube
	end
	for _, id in Chute.Ids do
		queue:ClearAllChildren()
		local chute = Chute.of(id)
		local station = frameless(chute)
		BeltQueue.hold(true)
		local toy, cube = newWaiting(id)
		play(3)
		check(cube.Position.Y < -20, `{id}: a held toy is out of sight`)
		local place, _, _, found = BeltQueue.held()
		check(place == "line" and found.id == id, `{id}: it will come up this machine's chute`)
		BeltQueue.hold(false)
		play(Chute.Out)
		check(cube.Position.Y < -20, `{id}: still in the chute`)
		check(BeltQueue.tripTime() > Chute.Out - 0.2 and BeltQueue.tripTime() < Chute.Out + 0.2, `{id}: the camera can follow`)
		play(Chute.Held - Chute.Out + 0.1)
		check((cube.Position * V.new(1, 0, 1) - station * V.new(1, 0, 1)).Magnitude < 3, `{id}: it comes together at its station (at {cube.Position})`)
		play(3)
		check((cube.Position - stand.Position).Magnitude < 1e-3 and (cube.Size - V.new(1, 1, 1)).Magnitude < 1e-3, `{id}: and ends whole in the last place`)
		check(toy.Parent == queue, `{id}: still the same toy`)
	end

	-- a worker's toy arriving while yours waits is not held, and the camera follows yours
	queue:ClearAllChildren()
	play(0.1)
	BeltQueue.hold(true)
	local mine, cube = newWaiting("drop")
	local theirs, other = newWaiting("drop")
	theirs:SetAttribute("From", nil)
	theirs:SetAttribute("Place", 4)
	play(3)
	check(cube.Position.Y < -20 and other.Position.Y > 0, "only your own toy waits for you")
	local _, _, _, found = BeltQueue.held()
	check(found.id == "drop", "and it is the one to watch")
	BeltQueue.hold(false)
	play(0.2)
	check(BeltQueue.tripTime() < 0.5, "from the start of its trip")
	play(5)
	mine:Destroy()
	theirs:Destroy()

	-- skipped half way: straight to its place, whole, and the effects gone
	queue:ClearAllChildren()
	play(0.1)
	BeltQueue.hold(true)
	local _, cube = newWaiting("claw")
	play(0.5)
	BeltQueue.hold(false)
	play(0.6)
	BeltQueue.skip()
	check((cube.Position - stand.Position).Magnitude < 1e-3 and (cube.Size - V.new(1, 1, 1)).Magnitude < 1e-3, "a skip puts it on the rail at once")
	play(0.2)
	check((cube.Position - stand.Position).Magnitude < 1e-3, "and it stays there")
	check(not Mock.workspace:FindFirstChild("LineClaws"):FindFirstChild("ChutePod"), "with nothing left of the trip")

	cube.Parent:SetAttribute("Place", 1)
	play(0.3)
	check(cube.Position.Y < stand.Position.Y - 4, "sent to the front, it passes under the others")
	play(1)
	check((cube.Position - QueueLine.pose(1).Position).Magnitude < 1e-3, "to the first place")
end
check(#Mock.errors == 0, "no errors: " .. table.concat(Mock.errors, "; "))

print(`rise: {passed} checks passed`)
