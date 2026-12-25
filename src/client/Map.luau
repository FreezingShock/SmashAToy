-- The client's side of the arcade map: the moving belts, the ceilings and turning the camera.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local FrameCost = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameCost"))

local Atmosphere = require(script.Parent.Atmosphere)
local Belts = require(script.Parent.Belts)
local GodRays = require(script.Parent.GodRays)
local GoldGlow = require(script.Parent.GoldGlow)
local Marquee = require(script.Parent.Marquee)
local NeonFlow = require(script.Parent.NeonFlow)
local WinterFx = require(script.Parent.WinterFx)
local Roofs = require(script.Parent.Roofs)
local Sight = require(script.Parent.Sight)
local SpawnPad = require(script.Parent.SpawnPad)

local Map = {}

function Map.init()
	Belts.init()
	Roofs.init()
	NeonFlow.init()
	Atmosphere.init()
	GodRays.init()
	WinterFx.init()
	SpawnPad.init()
end

local turn = 0

-- where the camera stands behind a player at `at`
function Map.behind(at: CFrame, high: boolean?): CFrame
	local eye = at.Position - at.LookVector * 12 + Vector3.new(0, if high then 7 else 6, 0)
	return CFrame.lookAt(eye, at.Position + Vector3.new(0, 1.5, 0))
end

-- puts the camera behind a spot the server has just stood the player on, looking the same way.
-- It is held for a moment, because Roblox's own camera script may still be settling after a spawn.
-- On a touch screen that camera is switched off meanwhile: its follow camera undoes a turn it did
-- not make, and switched back on it starts from wherever it is. A scene that already has the camera,
-- or takes it meanwhile, keeps it.
-- `high` looks down a little more, so a new player sees their first toy above their own head,
-- under the health bar and clear of the SMASH ZONE sign
function Map.face(at: CFrame, high: boolean?)
	turn += 1
	local mine = turn
	local camera = Workspace.CurrentCamera
	local view = Sight.view(at, nil, high)
	task.spawn(function()
		local started, held = os.clock(), false
		local function ours(): boolean
			return held and (camera.CFrame.Position - view.Position).Magnitude < 0.05
		end
		repeat
			if camera.CameraType ~= Enum.CameraType.Scriptable or ours() then
				if UserInputService.TouchEnabled then
					camera.CameraType = Enum.CameraType.Scriptable
					held = true
				end
				camera.CFrame, camera.Focus = view, CFrame.new(at.Position + Vector3.new(0, 1.5, 0))
			end
			RunService.RenderStepped:Wait()
		until mine ~= turn or os.clock() - started > 0.4
		if camera.CameraType == Enum.CameraType.Scriptable and ours() then
			camera.CameraType = Enum.CameraType.Custom
		end
	end)
end

-- each counted on its own (shared/FrameCost), inside the frame's "map"
local belts = FrameCost.wrap("map.belts", Belts.update)
local marquee = FrameCost.wrap("map.marquee", Marquee.update)
local roofs = FrameCost.wrap("map.roofs", Roofs.update)
local goldGlow = FrameCost.wrap("map.goldGlow", GoldGlow.update)
local atmosphere = FrameCost.wrap("map.atmosphere", Atmosphere.update)
local godRays = FrameCost.wrap("map.godRays", GodRays.update)
local winterFx = FrameCost.wrap("map.winter", WinterFx.update)
local spawnPad = FrameCost.wrap("map.spawnPad", SpawnPad.update)

function Map.update(dt: number)
	belts(Workspace:GetServerTimeNow())
	marquee(Workspace:GetServerTimeNow())
	goldGlow(os.clock())
	roofs(dt)
	atmosphere()
	godRays(dt)
	winterFx(dt)
	spawnPad(Workspace:GetServerTimeNow())
end

return Map
