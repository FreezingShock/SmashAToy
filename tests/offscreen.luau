-- lune run tests/offscreen
-- Lights wholly behind the camera are not written, so they cost nothing; what is in front still moves.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local check = Arcade.check
local game_ = Arcade.start()
game_.buttonNamed("^ PLAY$").Activated:Fire()
Mock.step(2)

local tubes = {}
for _, d in Mock.workspace:GetDescendants() do
	if d:IsA("BasePart") and d:HasTag("NeonChase") then
		table.insert(tubes, d)
	end
end
check(#tubes > 0, "there is neon that runs")

local tube = tubes[1]
local camera = Mock.workspace.CurrentCamera
local function changes(away: boolean): boolean
	local from = tube.Position + roblox.Vector3.new(0, 0, 30)
	camera.CFrame = roblox.CFrame.lookAt(from, if away then from + roblox.Vector3.new(0, 0, 30) else tube.Position)
	Mock.step(0.2)
	local before = tube.Color
	Mock.step(0.5)
	return tube.Color ~= before
end
check(changes(false), "a tube in view runs")
check(not changes(true), "a tube behind the camera is left alone")
check(changes(false), "and runs again when looked at")

Arcade.done("offscreen")
