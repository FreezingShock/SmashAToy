-- Where the goal trail leads and when it shows, and the guide card's SHOW ME.
-- GuideTrail draws it, Highlighter lights up what it leads to, Walkways finds the way, TrailLooks has its colors.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("MapLayout"))
local Rooms = require(Shared:WaitForChild("Rooms"))
local ToyMachines = require(Shared:WaitForChild("ToyMachines"))
local TrailLooks = require(Shared:WaitForChild("TrailLooks"))
local Walkways = require(Shared:WaitForChild("Walkways"))

local BuildButtons = require(script.Parent.Builds)
local ClawGame = require(script.Parent.ClawGame)
local ClawUpgrade = require(script.Parent.ClawUpgrade)
local CombatCam = require(script.Parent.CombatCam)
local GuideTrail = require(script.Parent.GuideTrail)
local Highlighter = require(script.Parent.Highlighter)
local Machine = require(script.Parent.Machine)
local Panorama = require(script.Parent.Panorama)
local Rebirth = require(script.Parent.Rebirth)
local Settings = require(script.Parent.Settings)
local Talk = require(script.Parent.Talk)

local player = Players.LocalPlayer

local Guide = {}

-- `kind` is a goal of TrailLooks, or "door" for the way home; `target` is what stands there; `room` and `level` are the player's own
export type Goal = { spot: Vector3, kind: string, room: number, level: number, target: string, build: string? }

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
type Turning = { began: number, body: Instance?, put: CFrame, focus: Vector3, far: number, heading: number, y: number, turn: number }
local turning: Turning? = nil

-- hands the camera back to Roblox, unless another scene has taken it meanwhile
local function release()
	local t = turning
	if not t then
		return
	end
	turning = nil
	local camera = Workspace.CurrentCamera
	if camera.CameraType == Enum.CameraType.Scriptable and (camera.CFrame.Position - t.put.Position).Magnitude < 0.05
		and not (Talk.isOpen() or ClawGame.playing() or ClawUpgrade.watching() or Panorama.active()) then
		camera.CameraType = Enum.CameraType.Custom
	else
		turnTo = nil
	end
end

function Guide.show(spot: Vector3?)
	release() -- a second press starts again from wherever the first one got to
	shownAt, turnTo = os.clock(), spot
end

-- where the camera can stand on the way from `focus` to `eye`: short of anything solid, as Roblox's own
-- camera would be (a scripted one goes straight into a roof)
local function clear(focus: Vector3, eye: Vector3, body: Instance): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { body }
	for _ = 1, 8 do
		params.FilterDescendantsInstances = skip
		local hit = Workspace:Raycast(focus, eye - focus, params)
		if not hit then
			break
		end
		local part = hit.Instance :: BasePart
		-- glass, glows and small trim are looked past. A large part that stops a body is solid even unseen: the
		-- sell booth's is, and the awning over it cannot be hit by a ray at all
		local large = math.max(part.Size.X, part.Size.Y, part.Size.Z) >= 4
		if (large and part.CanCollide) or (part.Transparency <= 0.25 and (large or part.CanCollide)) then
			return focus + (eye - focus).Unit * math.max(2, (hit.Position - focus).Magnitude - 1)
		end
		table.insert(skip, part)
	end
	return eye
end

local SWERVE = { 0, 20, -20, 40, -40, 60, -60 } -- degrees either side of the goal

local function lookAlong(heading: number, y: number): Vector3
	local level = math.sqrt(math.max(0, 1 - y * y))
	return Vector3.new(math.cos(heading) * level, y, math.sin(heading) * level)
end

-- How far round to turn: to the goal, or the nearest angle to it where the camera can stand at the player's
-- own zoom. Roblox's camera springs back out to that once it has the view, past what stopped this one (its own
-- camera sees through the sell booth's unseen wall). nil where no angle is clear: the floor arrows do it.
local function turnFor(focus: Vector3, heading: number, wanted: number, y: number, far: number, body: Instance): number?
	for _, off in SWERVE do
		local turn = wanted - heading + math.rad(off)
		turn = math.atan2(math.sin(turn), math.cos(turn))
		local eye = focus - lookAlong(heading + turn, y) * (far + 2) -- a little to spare
		if clear(focus, eye, body) == eye then
			return turn
		end
	end
	return nil
end

-- The turn is made with Roblox's camera switched off. A touch screen's follow camera undoes any
-- turn it did not make itself, and switched back on it starts from wherever it is.
local function stepShow()
	local age = os.clock() - shownAt
	GuideTrail.swell(age < SHOW_SECONDS)
	local camera = Workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local mine = turning
	if mine and (not root or root.Parent ~= mine.body or camera.CameraType ~= Enum.CameraType.Scriptable
		or (camera.CFrame.Position - mine.put.Position).Magnitude > 0.05
		or Talk.isOpen() or ClawGame.playing() or ClawUpgrade.watching() or Panorama.active()) then
		release()
		turnTo = nil
	end
	if not turnTo or not root then
		return
	end
	if not turning then
		if age >= TURN_SECONDS or camera.CameraType ~= Enum.CameraType.Custom then
			turnTo = nil
			return
		end
		CombatCam.stop() -- turn the player's own view, not a fight's
		local focus, look = camera.Focus.Position, camera.CFrame.LookVector
		local far, heading = (camera.CFrame.Position - focus).Magnitude, math.atan2(look.Z, look.X)
		local to = turnTo - root.Position
		-- turn the heading only: blending look vectors tipped the camera down on turns past 90 degrees
		local wanted = if Vector3.new(to.X, 0, to.Z).Magnitude > 1 then math.atan2(to.Z, to.X) else heading
		local turn = turnFor(focus, heading, wanted, look.Y, far, root.Parent :: Instance)
		if not turn then
			turnTo = nil
			return
		end
		turning = {
			began = os.clock(), body = root.Parent, put = camera.CFrame,
			focus = focus - root.Position, far = far, heading = heading, y = look.Y, turn = turn,
		}
		camera.CameraType = Enum.CameraType.Scriptable
	end
	local t = turning :: Turning
	local p = math.clamp((os.clock() - t.began) / TURN_SECONDS, 0, 1)
	local look = lookAlong(t.heading + t.turn * p * p * (3 - 2 * p), t.y)
	local focus = root.Position + t.focus -- goes with the player if they walk
	camera.CFrame, camera.Focus = CFrame.lookAt(clear(focus, focus - look * t.far, root.Parent :: Instance), focus), CFrame.new(focus)
	t.put = camera.CFrame
	if p >= 1 then
		release()
		turnTo = nil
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

-- What to light up at the goal: the claw machine, its upgrade stand, the counter with Penny, Rusty, or the way into the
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
	if to.build then
		return BuildButtons.model(to.build)
	elseif to.target == "clawUp" then
		return plot and plot:FindFirstChild(ToyMachines.get("claw").stand)
	elseif to.target == "claw" then
		return Machine.find(`Plot{to.room}`)
	elseif to.target == "drop" then
		return Machine.drop(`Plot{to.room}`)
	elseif to.target == "cannon" then
		return Machine.cannon(`Plot{to.room}`)
	elseif to.target == "chute" then
		return Machine.chute(`Plot{to.room}`)
	elseif to.target == "sell" then
		return plot and plot:FindFirstChild("Sell")
	end
	if near then
		return toyOf(plot)
	end
	local bay = plot and plot:FindFirstChild("Bay")
	return bay and bay:FindFirstChild("Deck")
end

-- A toy machine reaches the ceiling, so the arrow for playing it hangs before its front: over what floats at
-- its opening and over the play card
local PLAYED = { claw = true, drop = true, cannon = true }
local PLAY_ARROW = Vector3.new(0, 9, 8)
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
	if to and to.build then
		return nil -- its billboard hangs where the arrow would
	end
	if to and to.target == "door" then
		return nil -- the arrow stays in the doorway, clear of the sign with the player's name
	end
	if to and PLAYED[to.target] and model then
		local origin = model:GetAttribute("Origin")
		if origin then
			return origin * PLAY_ARROW
		end
	end
	return top and top + Vector3.new(0, if to and to.target == "cart" then TAG_ROOM else 0, 0)
end

function Guide.update(dt: number)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	stepShow()
	local from: Vector3? = nil
	local lit: Goal? = nil
	if goal and root and Settings.on("guide") and not Talk.isOpen() and not ClawGame.playing() and not ClawUpgrade.watching()
		and not Panorama.active() and not Rebirth.active() then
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
