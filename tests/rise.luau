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
local QueueLine = Mock.require(shared:FindFirstChild("QueueLine"))
local ARRIVAL = QueueLine.Arrival + 0.1
local BeltQueue = Mock.require(client:FindFirstChild("BeltQueue", true))
BeltQueue.init()

local factories = Mock.Instance.new("Folder", Mock.workspace)
factories.Name = "Factories"
local plot = Mock.Instance.new("Model", factories)
local pad = Mock.Instance.new("Folder", plot)
pad.Name = "Toy"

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

-- the hatch: shut while held, opens when let go, the toy comes out of it and ends in its place
do
	local line = Mock.Instance.new("Model", plot)
	line.Name = "Conveyor"
	line:SetAttribute("Frame", CF.new(0, 0, 0))
	local queue = Mock.Instance.new("Folder", line)
	queue.Name = "Queue"
	local stand = QueueLine.pose(5)
	local toy = Mock.Instance.new("Model", queue)
	local cube = Mock.Instance.new("Part", toy)
	cube.Size, cube.CFrame = V.new(1, 1, 1), stand
	toy.PrimaryPart = cube
	toy:SetAttribute("Stand", stand)
	toy:SetAttribute("Tall", 4)
	toy:SetAttribute("Place", 5)
	toy:SetAttribute("Enters", Mock.workspace:GetServerTimeNow())
	BeltQueue.hold(true)
	play(3)
	check(cube.Position.Y < -2, "a held toy waits under the shut hatch")
	BeltQueue.hold(false)
	play(BeltQueue.HatchSeconds)
	local dock = QueueLine.pose(QueueLine.Dock)
	check((cube.Position - dock.Position).Magnitude < 0.6, `it comes up in the hatch (at {cube.Position})`)
	play(3)
	check((cube.Position - stand.Position).Magnitude < 1e-3, "and ends in the last place")
	toy:SetAttribute("Place", 1)
	play(0.3)
	check(cube.Position.Y < stand.Position.Y - 4, "sent to the front, it passes under the others")
	play(1)
	check((cube.Position - QueueLine.pose(1).Position).Magnitude < 1e-3, "to the first place")

	-- one a claw is already holding comes up in one pull
	BeltQueue.hold(true)
	local pulled = toy:Clone()
	pulled:SetAttribute("Place", 5)
	pulled:SetAttribute("Enters", Mock.workspace:GetServerTimeNow())
	pulled.PrimaryPart = pulled:FindFirstChildOfClass("Part") -- the mock's Clone leaves it out
	pulled:PivotTo(stand)
	pulled.Parent = queue
	local held = pulled:FindFirstChildOfClass("Part")
	play(1)
	check(held.Position.Y < 0, "held, it waits below")
	BeltQueue.hold(false, "carried")
	local last = held.Position.Y
	for _ = 1, math.ceil((Config.Conveyor.Open + Config.Conveyor.Pull) * 30) do
		play(1 / 30)
		check(held.Position.Y >= last - 1e-3, "it only goes up")
		last = held.Position.Y
	end
	check(math.abs(last - stand.Position.Y) < 0.5, `up at the rail (at {last})`)
	play(2)
	check((held.Position - stand.Position).Magnitude < 1e-3, "and along to the last place")
end
check(#Mock.errors == 0, "no errors: " .. table.concat(Mock.errors, "; "))

print(`rise: {passed} checks passed`)
