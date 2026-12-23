-- The client's side of the arcade map: the moving belts, the ceilings and turning the camera.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Atmosphere = require(script.Parent.Atmosphere)
local Belts = require(script.Parent.Belts)
local GodRays = require(script.Parent.GodRays)
local Marquee = require(script.Parent.Marquee)
local NeonFlow = require(script.Parent.NeonFlow)
local Roofs = require(script.Parent.Roofs)
local Sight = require(script.Parent.Sight)

local Map = {}

function Map.init()
	Belts.init()
	Roofs.init()
	NeonFlow.init()
	Atmosphere.init()
	GodRays.init()
end

local turn = 0

-- where the camera stands behind a player at `at`
function Map.behind(at: CFrame, high: boolean?): CFrame
	local eye = at.Position - at.LookVector * 12 + Vector3.new(0, if high then 7 else 6, 0)
	return CFrame.lookAt(eye, at.Position + Vector3.new(0, 1.5, 0))
end

-- puts the camera behind a spot the server has just stood the player on, looking the same way.
-- It is held for a moment, because Roblox's own camera script may still be settling after a spawn.
-- `high` looks down a little more, so a new player sees their first toy above their own head,
-- under the health bar and clear of the SMASH ZONE sign
function Map.face(at: CFrame, high: boolean?)
	turn += 1
	local mine = turn
	local camera = Workspace.CurrentCamera
	local view = Sight.view(at, nil, high)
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

function Map.update(dt: number)
	Belts.update(Workspace:GetServerTimeNow())
	Marquee.update(Workspace:GetServerTimeNow())
	Roofs.update()
	Atmosphere.update()
	GodRays.update(dt)
end

return Map
