-- Where a shot goes when there is no toy to hit: the spot under the pointer, as far as the weapon's
-- shot can fly. It always ends on something solid, so nothing bounces off or blows up in thin air.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local CombatCam = require(script.Parent.CombatCam)

local FreeAim = {}

local C = Config.Attack
local FALLS = { throw = true, drop = true, nuke = true, void = true, chomp = true } -- these come down on the floor
local HOVER = 3 -- studs over the floor the black hole opens

local function params(): RaycastParams
	local out = RaycastParams.new()
	out.FilterType = Enum.RaycastFilterType.Exclude
	local bodies = {}
	for _, someone in Players:GetPlayers() do
		table.insert(bodies, someone.Character)
	end
	out.FilterDescendantsInstances = bodies
	return out
end

local function under(at: Vector3, fallback: number, skip: RaycastParams): Vector3
	local hit = Workspace:Raycast(at + Vector3.yAxis * 0.5, Vector3.yAxis * -100, skip)
	return Vector3.new(at.X, if hit then hit.Position.Y else fallback, at.Z)
end

-- what the pointer is on, and where; the point is far away when it is on nothing.
-- `steady` is as the player's own view has it, so a held button stays on the toy while the fight
-- camera moves
function FreeAim.pointed(steady: boolean?): (Instance?, Vector3)
	local ray = Players.LocalPlayer:GetMouse().UnitRay
	if steady then
		ray = CombatCam.steady(ray)
	end
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 500, params())
	if hit then
		return hit.Instance, hit.Position
	end
	return nil, ray.Origin + ray.Direction * 500
end

function FreeAim.target(info: any, root: BasePart): Vector3
	local skip = params()
	local _, goal = FreeAim.pointed()
	local from = root.Position
	local feet = from.Y - 3
	local flat = (goal - from) * Vector3.new(1, 0, 1)
	if flat.Magnitude < C.Near then
		-- a click at the player's own feet shoots ahead, that way
		local way = if flat.Magnitude > 1 then flat.Unit else (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
		goal = Vector3.new(from.X, math.max(goal.Y, feet), from.Z) + way * C.Near
	end
	local along = goal - from
	along = along.Unit * math.min(along.Magnitude + 1, C.Range)
	local hit = Workspace:Raycast(from, along, skip)
	local at = if hit then hit.Position else under(from + along, feet, skip)
	if FALLS[info.kind] then
		-- off the wall it met, then down
		local wall = hit and math.abs(hit.Normal.Y) < 0.5
		at = under(if wall then at - along.Unit else at, feet, skip)
		if info.kind == "void" then
			at += Vector3.yAxis * HOVER
		end
	end
	return at
end

return FreeAim
