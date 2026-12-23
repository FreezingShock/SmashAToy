-- Where the goal trail leads and when it shows, and the guide card's SHOW ME.
-- GuideTrail draws it, Highlighter lights up what it leads to, Walkways finds the way, TrailLooks has its colors.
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
local Highlighter = require(script.Parent.Highlighter)
local Machine = require(script.Parent.Machine)
local Panorama = require(script.Parent.Panorama)
local Settings = require(script.Parent.Settings)
local Talk = require(script.Parent.Talk)

local player = Players.LocalPlayer

local Guide = {}

-- `kind` is a goal of TrailLooks, or "door" for the way home; `target` is what stands there; `room` and `level` are the player's own
export type Goal = { spot: Vector3, kind: string, room: number, level: number, target: string }

-- how far past "there" the player goes before the trail comes back
local AGAIN = 5

local goal: Goal? = nil
local look: TrailLooks.Look? = nil
local piled: TrailLooks.Look? = nil -- the loose parts have these colors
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
		if Vector3.new(to.X, 0, to.Z).Magnitude > 1 then
			-- turn the heading only: blending look vectors tipped the camera down on turns past 90 degrees
			local from = math.atan2(look.Z, look.X)
			local turn = math.atan2(to.Z, to.X) - from
			local heading = from + math.atan2(math.sin(turn), math.cos(turn)) * 0.2
			local level = math.sqrt(math.max(0, 1 - look.Y * look.Y))
			local wanted = Vector3.new(math.cos(heading) * level, look.Y, math.sin(heading) * level)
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

-- the voxels only, so it takes the place of a trait's own light
local function toyOf(plot: Instance?): Model?
	local pad = plot and plot:FindFirstChild("Toy")
	local toy = pad and pad:FindFirstChildOfClass("Model")
	return toy and toy:FindFirstChild("Body") :: Model?
end

-- how high the toy on the pad reaches, measured again now and then as it loses voxels
local measured: Model?, measuredAt, toyTop = nil, 0, 0
local function topOf(toy: Model): number
	local now = os.clock()
	if toy ~= measured or now - measuredAt > 0.5 then
		local frame, size = toy:GetBoundingBox()
		measured, measuredAt, toyTop = toy, now, frame.Position.Y + size.Y / 2
	end
	return toyTop
end

-- What to light up at the goal: the claw machine, the counter with Penny, Rusty, or the way into the
-- Arcade. The smash pad's deck shows the way to it, and its toy takes over once the player is there. Loose parts glow stronger as a pile instead.
local function thingAt(to: Goal): (Instance?, CFrame?, Vector3?)
	if to.kind == "grab" then
		return nil
	end
	if to.target == "door" then
		local room, door = Layout.rooms[to.room], Layout.door
		local origin = CFrame.new(room.x, 0, room.z) * CFrame.Angles(0, math.rad(room.yaw), 0)
		-- just outside the wall, inside the pillars
		return nil, origin * CFrame.new(0, door.height / 2, Layout.roomSize / 2 + 5), Vector3.new(door.width - 1, door.height - 0.5, 1)
	end
	local map = Workspace:FindFirstChild("Factories")
	if to.target == "cart" then
		local hall = map and map:FindFirstChild("Hall")
		return hall and hall:FindFirstChild("Character_rusty")
	end
	local plot = map and map:FindFirstChild(`Plot{to.room}`)
	if to.target == "claw" then
		return Machine.find(`Plot{to.room}`)
	elseif to.target == "clawUp" then
		return plot and plot:FindFirstChild("ClawSign")
	elseif to.target == "sell" then
		return plot and plot:FindFirstChild("Sell")
	end
	if near then
		return toyOf(plot)
	end
	local bay = plot and plot:FindFirstChild("Bay")
	return bay and bay:FindFirstChild("Deck")
end

local TAG_ROOM = 3.5 -- studs over a character's head for the name tag

-- `to` nil puts everything out. Returns the top of what is lit, for the big arrow.
local function light(to: Goal?): Vector3?
	local pile = if to and to.kind == "grab" then look else nil
	if pile ~= piled then
		piled = pile
		Highlighter.pile(pile)
	end
	local model, frame, size
	if to then
		model, frame, size = thingAt(to)
	end
	if not look or not model and not frame then
		Highlighter.set("goal", nil)
		return nil
	end
	Highlighter.set("goal", { model = model, frame = frame, size = size, colors = Highlighter.rarity(model) or look.colors, priority = Highlighter.Priority.goal })
	local top = Highlighter.top("goal")
	if to and to.target == "door" then
		return nil -- the arrow stays in the doorway, clear of the sign with the player's name
	end
	if top and to and to.target == "pad" and not near then
		-- the deck is lit, but the arrow hangs over the toy on it
		local map = Workspace:FindFirstChild("Factories")
		local toy = toyOf(map and map:FindFirstChild(`Plot{to.room}`))
		return if toy then Vector3.new(top.X, math.max(top.Y, topOf(toy)), top.Z) else top
	end
	return top and top + Vector3.new(0, if to and to.target == "cart" then TAG_ROOM else 0, 0)
end

function Guide.update(dt: number)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	stepShow()
	local from: Vector3? = nil
	local lit: Goal? = nil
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
		lit = goal -- until it is done, not only until the player is there
	end
	GuideTrail.update(dt, from, field, look, light(lit), goal and goal.room)
end

return Guide
