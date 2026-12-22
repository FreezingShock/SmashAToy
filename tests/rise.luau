-- lune run tests/rise        (from the game folder)
-- A new toy coming up through the pad ends exactly where the server put it, also when parts of it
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
local BeltQueue = Mock.require(client:FindFirstChild("BeltQueue", true))
BeltQueue.init()

local factories = Mock.Instance.new("Folder", Mock.workspace)
factories.Name = "Factories"
local plot = Mock.Instance.new("Model", factories)
local pad = Mock.Instance.new("Folder", plot)
pad.Name = "Toy"

local function block(model, y: number)
	local part = Mock.Instance.new("Part", model)
	part.CFrame = CF.new(0, y, 0)
	return part
end
local function newToy(height: number)
	local model = Mock.Instance.new("Model", pad)
	model:SetAttribute("Height", height)
	model:SetAttribute("Rise", Mock.workspace:GetServerTimeNow())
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
check(first.CFrame.Position.Y < -15, "the toy starts under the pad")
play(Config.Conveyor.Rise / 3)
local late = block(model, 10) -- arrives, or is rebuilt, at its true place
play(Config.Conveyor.Rise)
check(math.abs(first.CFrame.Position.Y - 1) < 1e-3, "the first part ends on its own place")
check(math.abs(late.CFrame.Position.Y - 10) < 1e-3, `a late part is not left in the air (at {late.CFrame.Position.Y})`)

-- an empty model whose parts all come later
local empty = newToy(8)
BeltQueue.update()
play(Config.Conveyor.Rise / 3)
local only = block(empty, 2)
play(Config.Conveyor.Rise)
check(math.abs(only.CFrame.Position.Y - 2) < 1e-3, "parts that all come late land in place")

-- moved by the server half way, as when a room grows
local moved = newToy(8)
local part = block(moved, 2)
play(Config.Conveyor.Rise / 3)
part.CFrame = CF.new(0, 2, 30)
play(Config.Conveyor.Rise)
check((part.CFrame.Position - V.new(0, 2, 30)).Magnitude < 1e-3, "a server move is kept")

-- still swinging as the next toy arrives: the wobble runs before the rise, as in init.client
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 42
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
plot:SetAttribute("Owner", 42)
local React = Mock.require(client:FindFirstChild("React", true))
pad:ClearAllChildren()
local struck = newToy(20)
struck:SetAttribute("Floor", CF.new(0, 0, 0))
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
frames(Config.Conveyor.Rise * 2, true)
frames(2, false) -- the last wobble dies away
check((body.CFrame.Position - V.new(0, 3, 0)).Magnitude < 1e-3, `a toy hit while rising lands in place (at {body.CFrame.Position})`)
check(struck:GetAttribute("Rise") == nil, "the rise is over")

-- and a swing that only starts to wobble it half way up
pad:ClearAllChildren()
struck = newToy(20)
struck:SetAttribute("Floor", CF.new(0, 0, 0))
body = block(struck, 3)
frames(Config.Conveyor.Rise / 2, false)
frames(Config.Conveyor.Rise * 2, true)
frames(2, false)
check((body.CFrame.Position - V.new(0, 3, 0)).Magnitude < 1e-3, `a wobble starting mid rise leaves it in place (at {body.CFrame.Position})`)

print(`rise: {passed} checks passed`)
