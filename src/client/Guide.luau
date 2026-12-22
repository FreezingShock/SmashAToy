-- Where the goal trail leads and when it shows, and the guide card's SHOW ME.
-- GuideTrail draws it, Walkways finds the way, TrailLooks has its colors.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("MapLayout"))
local Rooms = require(Shared:WaitForChild("Rooms"))
local TrailLooks = require(Shared:WaitForChild("TrailLooks"))
local Walkways = require(Shared:WaitForChild("Walkways"))

local ClawGame = require(script.Parent.ClawGame)
local ClawUpgrade = require(script.Parent.ClawUpgrade)
local GuideTrail = require(script.Parent.GuideTrail)
local Panorama = require(script.Parent.Panorama)
local Settings = require(script.Parent.Settings)
local Talk = require(script.Parent.Talk)

local player = Players.LocalPlayer

local Guide = {}

-- `kind` is a goal of TrailLooks, or "door" for the way home; `room` and `level` are the player's own
export type Goal = { spot: Vector3, kind: string, room: number, level: number }

-- how far past "there" the player goes before the trail comes back
local AGAIN = 5

local goal: Goal? = nil
local look: TrailLooks.Look? = nil
local field: Walkways.Field? = nil
local fieldKey, lookKey = "", ""
local near = false
local KEEP = 6
local found: { [string]: Walkways.Field } = {}
local kept = 0

-- the guide card's SHOW ME: the trail swells and the camera turns that way
local SHOW_SECONDS, TURN_SECONDS = 2.5, 0.5
local shownAt = -math.huge
local turnTo: Vector3? = nil

function Guide.show(spot: Vector3?)
	shownAt, turnTo = os.clock(), spot
end

local function stepShow()
	local age = os.clock() - shownAt
	GuideTrail.swell(age < SHOW_SECONDS)
	local camera = Workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if turnTo and root and age < TURN_SECONDS and camera.CameraType == Enum.CameraType.Custom then
		-- turn about the player, keeping the camera's distance and height
		local look = camera.CFrame.LookVector
		local to = turnTo - (root :: BasePart).Position
		local flat = Vector3.new(to.X, 0, to.Z)
		if flat.Magnitude > 1 then
			local heading = flat.Unit * math.sqrt(1 - look.Y * look.Y)
			local wanted = look:Lerp(Vector3.new(heading.X, look.Y, heading.Z), 0.2).Unit
			local focus = camera.Focus.Position
			camera.CFrame = CFrame.lookAt(focus - wanted * (camera.CFrame.Position - focus).Magnitude, focus)
		end
	end
end

function Guide.setGoal(to: Goal?)
	goal = to
end

-- the flooded map for this goal, looked up again only when the goal or the room underfoot changes
local function findWay(to: Goal, from: Vector3)
	local rooms = { [to.room] = to.level }
	local key = `{math.round(to.spot.X)} {math.round(to.spot.Z)} {to.room} {to.level}`
	for i = 1, #Layout.rooms do
		if i ~= to.room and Rooms.contains(i, 0, from) then
			rooms[i] = 0
			key ..= ` {i}`
		end
	end
	if key ~= fieldKey then
		if not found[key] then
			-- the loop keeps coming back to the same few goals
			if kept >= KEEP then
				table.clear(found)
				kept = 0
			end
			found[key] = Walkways.field(to.spot, rooms)
			kept += 1
		end
		fieldKey, field = key, found[key]
		near = false
	end
	local dressed = `{to.kind} {to.room}`
	if dressed ~= lookKey then
		lookKey, look = dressed, TrailLooks.of(to.kind, to.room)
	end
end

function Guide.update(dt: number)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	stepShow()
	local from: Vector3? = nil
	if goal and root and Settings.on("guide") and not Talk.isOpen() and not ClawGame.playing() and not ClawUpgrade.watching()
		and not Panorama.active() then
		local at = (root :: BasePart).Position
		findWay(goal, at)
		local away = Walkways.away(field :: Walkways.Field, at)
		if near then
			near = away < AGAIN
		elseif away <= 0 then
			near = true
			GuideTrail.arrived()
		end
		if not near then
			from = at
		end
	end
	GuideTrail.update(dt, from, field, look)
end

return Guide
