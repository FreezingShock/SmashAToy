-- The client's side of the arcade map: the moving belts, the ceilings and turning the camera.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FrameCost = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameCost"))

local Atmosphere = require(script.Parent.Atmosphere)
local Belts = require(script.Parent.Belts)
local GodRays = require(script.Parent.GodRays)
local Marquee = require(script.Parent.Marquee)
local NeonFlow = require(script.Parent.NeonFlow)
local Roofs = require(script.Parent.Roofs)

local Map = {}

function Map.init()
	Belts.init()
	Roofs.init()
	NeonFlow.init()
	Atmosphere.init()
	GodRays.init()
end

local turn = 0

-- puts the camera behind a spot the server has just stood the player on, looking the same way.
-- It is held for a moment, because Roblox's own camera script may still be settling after a spawn.
function Map.face(at: CFrame)
	turn += 1
	local mine = turn
	local camera = Workspace.CurrentCamera
	local look = at.LookVector
	local eye = at.Position - look * 12 + Vector3.new(0, 6, 0)
	local view = CFrame.lookAt(eye, at.Position + Vector3.new(0, 1.5, 0))
	task.spawn(function()
		local started = os.clock()
		repeat
			if camera.CameraType ~= Enum.CameraType.Scriptable then
				camera.CFrame = view
			end
			RunService.RenderStepped:Wait()
		until mine ~= turn or os.clock() - started > 0.4
	end)
end

-- each counted on its own (shared/FrameCost), inside the frame's "map"
local belts = FrameCost.wrap("map.belts", Belts.update)
local marquee = FrameCost.wrap("map.marquee", Marquee.update)
local roofs = FrameCost.wrap("map.roofs", Roofs.update)
local atmosphere = FrameCost.wrap("map.atmosphere", Atmosphere.update)
local godRays = FrameCost.wrap("map.godRays", GodRays.update)

function Map.update(dt: number)
	belts(Workspace:GetServerTimeNow())
	marquee(Workspace:GetServerTimeNow())
	roofs()
	atmosphere()
	godRays(dt)
end

return Map
