-- The client's side of the arcade map: the moving belts, the ceilings and turning the camera.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local FrameCost = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameCost"))

local Atmosphere = require(script.Parent.Atmosphere)
local Belts = require(script.Parent.Belts)
local DayNight = require(script.Parent.DayNight)
local GodRays = require(script.Parent.GodRays)
local GoldGlow = require(script.Parent.GoldGlow)
local Marquee = require(script.Parent.Marquee)
local NeonFlow = require(script.Parent.NeonFlow)
local WinterFx = require(script.Parent.WinterFx)
local Roofs = require(script.Parent.Roofs)
local SellArea = require(script.Parent.SellArea)
local Sight = require(script.Parent.Sight)
local SpawnPad = require(script.Parent.SpawnPad)

local Map = {}

function Map.init()
	Belts.init()
	Roofs.init()
	NeonFlow.init()
	Atmosphere.init()
	GodRays.init()
	DayNight.init()
	WinterFx.init()
	SpawnPad.init()
end

-- where the camera stands behind a player at `at`
function Map.behind(at: CFrame, high: boolean?): CFrame
	local eye = at.Position - at.LookVector * 12 + Vector3.new(0, if high then 7 else 6, 0)
	return CFrame.lookAt(eye, at.Position + Vector3.new(0, 1.5, 0))
end

-- puts the camera behind a spot the server has just stood the player on, looking the same way.
-- `high` looks down a little more, so a new player sees their first toy above their own head,
-- under the health bar and clear of the SMASH ZONE sign
function Map.face(at: CFrame, high: boolean?)
	Sight.hold(Sight.view(at, nil, high), at.Position + Vector3.new(0, 1.5, 0))
end

-- each counted on its own (shared/FrameCost), inside the frame's "map"
local belts = FrameCost.wrap("map.belts", Belts.update)
local marquee = FrameCost.wrap("map.marquee", Marquee.update)
local roofs = FrameCost.wrap("map.roofs", Roofs.update)
local goldGlow = FrameCost.wrap("map.goldGlow", GoldGlow.update)
local atmosphere = FrameCost.wrap("map.atmosphere", Atmosphere.update)
local godRays = FrameCost.wrap("map.godRays", GodRays.update)
local dayNight = FrameCost.wrap("map.dayNight", DayNight.update)
local winterFx = FrameCost.wrap("map.winter", WinterFx.update)
local sellArea = FrameCost.wrap("map.sellArea", SellArea.update)
local spawnPad = FrameCost.wrap("map.spawnPad", SpawnPad.update)

function Map.update(dt: number)
	belts(Workspace:GetServerTimeNow())
	marquee(Workspace:GetServerTimeNow())
	goldGlow(os.clock())
	roofs(dt)
	atmosphere()
	dayNight(dt)
	godRays(dt)
	winterFx(dt)
	spawnPad(Workspace:GetServerTimeNow())
	sellArea(dt)
end

return Map
