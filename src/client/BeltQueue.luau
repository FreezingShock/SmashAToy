-- Moves the ceiling lines, on this screen only: waiting toys glide along in their claws, a new one
-- comes up a machine's chute (shared/Chute, drawn by client/ChutePod), and the arm takes the next toy over the pad and drops it, growing to
-- full size. The server says where things belong (server/Conveyor, ToyPad.deliver); where that is
-- at each moment is shared/QueueLine.
-- A won toy waits unseen until whoever shows the win lets go; `skip` puts it straight on the rail.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Chute = require(Shared:WaitForChild("Chute"))
local Config = require(Shared:WaitForChild("Config"))
local Layout = require(Shared:WaitForChild("MapLayout"))
local QueueLine = require(Shared:WaitForChild("QueueLine"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local ChutePod = require(script.Parent.ChutePod)
local Fx = require(script.Parent.Fx)
local LineClaw = require(script.Parent.LineClaw)
local Particles = require(script.Parent.Particles)
local Unbuilt = require(script.Parent.Unbuilt)

local BeltQueue = {}

local K = Config.Conveyor
local TOP = Layout.smashBay.padTop
local RAIL = QueueLine.Rail
local FAR = 160 -- studs from the camera: no dust or rings for a landing further off

local BEAMS = { Color3.fromRGB(58, 62, 92), Color3.fromRGB(255, 196, 61), Color3.fromRGB(154, 167, 184) }

type Claw = LineClaw.Claw
-- a toy on its way up a chute. `homes`: where each of its parts belongs, to put itself together from
type Trip = { chute: Chute.Chute, start: number, speed: number, flown: boolean, waiting: boolean, pod: ChutePod.Pod?,
	homes: { [BasePart]: { rel: CFrame, size: Vector3 } }, heard: number, own: boolean, room: string }
-- `spot`: where on the line it is now; it goes `from` -> `to`, starting at `start`. `riding`: down the
-- rail from a station, at the rail's own speed
type Glide = { offset: CFrame, claw: Claw, tall: number, spot: number, from: number, to: number, start: number, still: boolean, held: boolean,
	riding: boolean, trip: Trip? }
-- where each part really stands and its size (the server's), and where this screen last put it
type Home = { rel: CFrame, size: Vector3, shown: CFrame, shownSize: Vector3 }
-- `mode`: "held" hidden until whoever shows the win lets go, "lowered" by a claw of its own, else dropped
type Flight = { parts: { [BasePart]: Home }, dropped: boolean, landed: boolean, start: number, mode: string?, claw: Claw?, tall: number, speed: number?,
	room: string? } -- whose machine another player's "held" toy waits for
type Arm = { claw: Claw, beams: { Part }, start: number, tall: number, still: boolean, frame: CFrame? }

local glides: { [Instance]: Glide } = {}
local flights: { [Instance]: Flight } = {}
local arms: { [Instance]: Arm } = {}
-- the effects of each trip, which outlast it
local pods: { [Instance]: { pod: ChutePod.Pod, start: number, speed: number, tall: number, flown: boolean, frame: CFrame } } = {}
-- the trip this player is watching: what the camera follows (client/Delivery)
local watched: { model: Instance, start: number, speed: number, chute: Chute.Chute }? = nil
local holding, gripped = false, false
local waiting: { [string]: boolean } = {} -- the other Arcades whose owner still shows what they won (client/Spectate)
local folder: Folder

local pace = 1 -- how fast the trip being let go is played

-- While on, a toy that just joined this player's line stays unseen in its chute: whoever shows it being
-- won lets go. For one won straight onto the empty pad, `how` "carried": a claw lowers it at full size.
-- `speed` plays that, or the trip up the chute, faster.
function BeltQueue.hold(on: boolean, how: string?, speed: number?)
	holding, gripped = on, not on and how == "carried"
	pace = speed or 1
	if on then
		watched = nil
	end
	local now = Workspace:GetServerTimeNow()
	for _, state in flights do
		if state.mode == "held" and not state.room and not on then
			state.mode = if gripped then "lowered" else nil
			state.speed = pace
			state.start = if gripped then now else now - K.Carry
			gripped = false
		end
	end
end

-- the same for another player's Arcade: what they just won is not on their pad before they have shown it
function BeltQueue.holdRoom(room: string, on: boolean)
	waiting[room] = on or nil
	for _, state in flights do
		if state.mode == "held" and state.room == room and not on then
			state.mode, state.room, state.start = nil, nil, Workspace:GetServerTimeNow() - K.Carry
		end
	end
end

-- where the toy being held will come out: "line" or "pad", or nil when it will not be seen (the
-- line is full, or it has moved on by itself), how tall it is there, the size of the claw that lowers
-- it, and the chute it comes up
function BeltQueue.held(): (string?, number, number, Chute.Chute?)
	for model, state in flights do
		if state.mode == "held" and not state.room then
			return "pad", state.tall, 1 / (model:GetAttribute("Small") or 0.3), nil
		end
	end
	for _, state in glides do
		if state.trip and state.trip.waiting and state.trip.own then
			return "line", state.tall, 1, state.trip.chute
		end
	end
	return nil, 0, 1, nil
end

-- seconds into the trip this player is watching, by the trip's own clock
function BeltQueue.tripTime(): number
	local one = watched
	return if one then (Workspace:GetServerTimeNow() - one.start) * one.speed else Chute.Watch
end

function BeltQueue.init()
	folder = Instance.new("Folder")
	folder.Name = "LineClaws"
	folder.Parent = Workspace
end

-- the line -------------------------------------------------------------------------------------------

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

local function mine(plot: Instance): boolean
	local player = Players.LocalPlayer
	return player ~= nil and plot:GetAttribute("Owner") == player.UserId
end

local function show(claw: Claw, seen: boolean)
	for _, part in claw.parts do
		part.Transparency = if seen then 0 else 1
	end
end

-- every part back where it belongs, on a toy standing at `at`
local function assemble(state: Glide, at: CFrame)
	for part, home in (state.trip :: Trip).homes do
		part.Size, part.CFrame = home.size, at * home.rel
	end
end

-- the trip is over: the toy hangs at the station and goes down the rail from there
local function arrived(model: Instance, state: Glide, frame: CFrame, now: number)
	local trip = state.trip :: Trip
	local station = QueueLine.spotAt(Layout.queueLine.path[1][2] - trip.chute.z)
	assemble(state, frame * QueueLine.pose(station))
	state.trip = nil
	state.spot, state.from, state.start, state.held, state.riding, state.still = station, station, now, true, true, false
	show(state.claw, true)
end

local function newTrip(model: Model, conveyor: Instance, own: boolean, enters: number): Trip
	local from = model:GetAttribute("From")
	local chute = Chute.of(from)
	local flown = from ~= nil
	local homes = {}
	local pivot = model:GetPivot()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			homes[part] = { rel = pivot:ToObjectSpace(part.CFrame), size = part.Size }
		end
	end
	-- a toy from anywhere but a machine only appears at the station
	return { chute = chute, start = enters - (if flown then 0 else Chute.Out), speed = 1, flown = flown, waiting = false, homes = homes, heard = 0, own = own,
		room = (conveyor.Parent :: Instance).Name }
end

-- one frame of a trip up a chute; false once the toy has its claw
local function travel(model: Model, conveyor: Instance, frame: CFrame, own: boolean, state: Glide, now: number): boolean
	local trip = state.trip :: Trip
	if trip.flown and (if own then holding else waiting[trip.room]) then
		trip.waiting = true
		model:PivotTo(frame * CFrame.new(0, -60, 0) * state.offset) -- unseen under the floor
		show(state.claw, false)
		return true
	end
	if trip.waiting then -- let go
		trip.waiting, trip.speed = false, if own then pace else 1
		trip.start = now - (if trip.flown then 0 else Chute.Out / trip.speed)
	end
	local t = (now - trip.start) * trip.speed
	if own and trip.flown and not watched then
		watched = { model = model, start = trip.start, speed = trip.speed, chute = trip.chute }
	end
	if t >= Chute.Held then
		arrived(model, state, frame, now)
		if own then
			Fx.play("claw_grab")
		end
		return false
	end
	local camera = Workspace.CurrentCamera
	local near = own or (camera and (camera.CFrame.Position - frame.Position).Magnitude < FAR)
	if near and not pods[model] then
		local info = Rarity.Info[model:GetAttribute("Rarity")]
		local color = if info then Color3.fromRGB(info.trim[1], info.trim[2], info.trim[3]) else Color3.fromRGB(95, 255, 140)
		local pod = ChutePod.new(folder, trip.chute, color, conveyor:FindFirstChild(Chute.Models[trip.chute.id]))
		pods[model] = { pod = pod, start = trip.start, speed = trip.speed, tall = state.tall, flown = trip.flown, frame = frame }
	end
	-- its sounds: off it goes, the doors, the burst
	if own then
		if trip.heard < 1 and trip.flown then
			trip.heard = 1
			Fx.play("chute_whoosh")
		elseif trip.heard < 2 and t >= Chute.Out then
			trip.heard = 2
			Fx.play("claw_open")
		elseif trip.heard < 3 and t >= Chute.Burst then
			trip.heard = 3
			Fx.play("chute_pop")
			Fx.shake(0.5)
		end
	end
	local station = QueueLine.spotAt(Layout.queueLine.path[1][2] - trip.chute.z)
	local pose = QueueLine.pose(station)
	local at = frame * pose
	if t < Chute.Burst then
		model:PivotTo(frame * CFrame.new(0, -60, 0) * state.offset)
		show(state.claw, false)
		return true
	end
	-- the toy puts itself together, from the feet up
	local k = (t - Chute.Burst) / (Chute.Held - Chute.Burst - 0.05)
	local centre = at.Position + Vector3.new(0, state.tall / 2, 0)
	local index = 0
	for part, home in trip.homes do
		index += 1
		local height = math.clamp(home.rel.Y / math.max(state.tall, 0.1), 0, 1)
		local share = math.clamp((k - height * 0.35) / 0.65, 0, 1)
		if k < height * 0.35 then
			part.CFrame = at * CFrame.new(0, -60, 0)
		else
			local u = share - 1
			local e = 1 + u * u * (2.7 * u + 1.7) -- a little past, then home
			local belongs = at * home.rel
			local out = centre + ChutePod.way(index) * (3.5 + 3 * ChutePod.noise(index, 3))
			local loose = math.max(0, 1 - e)
			part.Size = home.size * (0.45 + 0.55 * math.min(e, 1))
			part.CFrame = CFrame.new(out:Lerp(belongs.Position, e)) * belongs.Rotation * CFrame.Angles(loose * 4 * ChutePod.noise(index, 4), loose * 5, 0)
		end
	end
	-- and its claw comes down out of the station to catch it
	local down = smooth(math.clamp((t - Chute.Burst - 0.1) / (Chute.Held - Chute.Burst - 0.1), 0, 1))
	local high, caught = RAIL - 1.2, pose.Y + state.tall + 0.5
	show(state.claw, true)
	LineClaw.pose(state.claw, frame * (CFrame.new(pose.X, RAIL, pose.Z) * pose.Rotation), frame.Y + high + (caught - high) * down,
		math.clamp((Chute.Held - t) / 0.12, 0, 1))
	return true
end

-- a waiting toy and its claw go from where they are to the toy's place
local function glide(model: Model, conveyor: Instance, frame: CFrame, own: boolean, now: number)
	local place, stand = model:GetAttribute("Place"), model:GetAttribute("Stand")
	if not place or not stand then
		return
	end
	local state = glides[model]
	if not state and not model.PrimaryPart then
		return -- streaming sends a model before its parts, and until then its pivot is the world's middle
	end
	if not state then
		local enters = model:GetAttribute("Enters")
		local fresh = enters ~= nil and now - enters < Chute.Held
		state = { offset = stand:ToObjectSpace(model:GetPivot()), claw = LineClaw.new(folder), tall = model:GetAttribute("Tall") or K.ToySize,
			spot = place, from = place, to = place, start = -10, still = false, held = not fresh, riding = false, trip = nil }
		if fresh then
			state.trip = newTrip(model, conveyor, own, enters)
		end
		glides[model] = state
	end
	if place ~= state.to then
		-- one still on its way keeps coming, for the new place
		if state.held then
			state.from, state.start, state.riding = state.spot, now, false
			if own then
				Fx.play("rail_move")
			end
		end
		state.to, state.still = place, false
	elseif state.still then
		return
	end
	if state.trip then
		if travel(model, conveyor, frame, own, state, now) then
			return
		end
	end
	local far = math.abs(state.from - state.to) * Layout.queueLine.spacing
	local seconds = if state.riding then math.max(K.Step, far / Chute.Ride) else K.Step
	local t = math.clamp((now - state.start) / seconds, 0, 1)
	state.spot = state.from + (state.to - state.from) * smooth(t)
	-- sent to the front: down, along under the others, and up
	local dip = if not state.riding and state.from - state.to > 1.01 then K.Dip * math.min(1, math.sin(t * math.pi) * 1.6) else 0
	local pose = QueueLine.pose(state.spot)
	model:PivotTo(frame * (pose - Vector3.new(0, dip, 0)) * state.offset)
	LineClaw.pose(state.claw, frame * (CFrame.new(pose.X, RAIL, pose.Z) * pose.Rotation), frame.Y + pose.Y - dip + state.tall + 0.5, 0)
	state.still = t >= 1
	if state.still then
		state.riding = false
	end
end

-- puts a toy still on its way straight onto the rail, in its place (the player skipped, or wants less motion)
function BeltQueue.skip()
	holding = false
	local now = Workspace:GetServerTimeNow()
	for model, state in glides do
		local conveyor = model.Parent and model.Parent.Parent
		local plot = conveyor and conveyor.Parent
		local frame = conveyor and conveyor:GetAttribute("Frame")
		if not state.trip or not plot or not frame or not mine(plot) then
			continue
		end
		arrived(model, state, frame, now)
		state.spot, state.from, state.riding, state.start = state.to, state.to, false, now - K.Step
		local pose = QueueLine.pose(state.spot)
		local toy = model :: Model
		toy:PivotTo(frame * pose * state.offset)
		LineClaw.pose(state.claw, frame * (CFrame.new(pose.X, RAIL, pose.Z) * pose.Rotation), frame.Y + pose.Y + state.tall + 0.5, 0)
		state.still = true
		local one = pods[model]
		if one then
			ChutePod.destroy(one.pod)
			pods[model] = nil
		end
	end
end

-- the arm --------------------------------------------------------------------------------------------

local function moveArm(conveyor: Instance, frame: CFrame, now: number)
	local arm = arms[conveyor]
	if not arm then
		local beams = {}
		for i, color in BEAMS do
			beams[i] = LineClaw.piece(folder, "ArmBeam", Vector3.new(1.9 - i * 0.35, 1.05 - i * 0.2, 1), color, Enum.Material.Metal)
		end
		arm = { claw = LineClaw.new(folder), beams = beams, start = -100, tall = K.ToySize, still = false, frame = nil }
		arms[conveyor] = arm
	end
	if arm.still and arm.frame == frame then
		return
	end
	local t = now - arm.start
	local out = QueueLine.arm(t)
	local hub, along = QueueLine.Hub, QueueLine.Along
	for i, beam in arm.beams do
		-- each section slides out of the one before it
		local far = 1.4 + i * 0.15 + (QueueLine.Reach - 1.85) * out * i / 3
		beam.Size = Vector3.new(beam.Size.X, beam.Size.Y, far)
		beam.CFrame = frame * CFrame.lookAt(hub + along * (far / 2), hub + along * (far + 1))
	end
	local going = t < K.Carry + K.Retract
	for _, part in arm.claw.parts do
		part.Transparency = if going then 0 else 1
	end
	if going then
		local tip = hub + along * (QueueLine.Reach * out)
		local up = math.clamp((t - K.Carry) / K.Retract, 0, 1)
		local head = RAIL - Layout.queueLine.hang + arm.tall + 0.5
		head += (RAIL - 1.8 - head) * up
		LineClaw.pose(arm.claw, frame * CFrame.new(tip), frame.Y + head, math.clamp((t - K.Carry) / 0.12, 0, 1))
	end
	arm.still, arm.frame = not going, frame
end

-- The new toy hangs from the arm, drops, grows and lands. Every part is set from its own true place
-- and size, never nudged by a difference: a part that turns up or is rebuilt half way through was
-- never moved, and nudging it with the rest would leave it astray for good.
local function arrive(plot: Instance, model: Instance, now: number)
	local start, floor = model:GetAttribute("Arrive"), model:GetAttribute("Floor")
	if not start or not floor then
		return
	end
	local state = flights[model]
	local t = (now - (if state then state.start else start)) * (if state and state.mode == "lowered" then state.speed or 1 else 1)
	if not state then
		if t >= QueueLine.Arrival then
			model:SetAttribute("Arrive", nil)
			return -- old news: the toy is already down
		end
		if model:GetAttribute("Carried") and not Unbuilt.stands(plot, "rail") then
			-- no arm to bring it yet: it drops in from the ceiling
			start = math.max(start, now - K.Carry)
			t = now - start
		end
		state = { parts = {}, dropped = t > K.Carry, landed = t > QueueLine.Landing, start = start, mode = nil, claw = nil,
			tall = model:GetAttribute("Tall") or K.ToySize }
		flights[model] = state
		local own = mine(plot)
		if (if own then holding else waiting[plot.Name]) and not model:GetAttribute("Carried") then
			state.mode, state.dropped, state.landed = "held", false, false
			state.room = if own then nil else plot.Name
		end
		local conveyor = plot:FindFirstChild("Conveyor")
		local arm = conveyor and arms[conveyor]
		if arm and model:GetAttribute("Carried") then
			arm.start, arm.still = start, false
			-- on the arm it is as tall as it was on the line
			arm.tall = (model:GetAttribute("Tall") or K.ToySize) * (model:GetAttribute("Small") or 1)
		end
	end
	local pad = floor * CFrame.new(0, -TOP, 0) * CFrame.Angles(0, -math.pi, 0) -- the middle of the pad, on the floor
	local small = model:GetAttribute("Small") or 0.3
	local pose, size, squash = QueueLine.flight(math.max(t, 0), small, TOP)
	local done, landing = t >= QueueLine.Arrival, QueueLine.Landing
	if state.mode == "held" then
		pose, size, squash, done = CFrame.new(0, -60, 0), 1, 1, false -- under the floor
	elseif state.mode == "lowered" then
		local high, tall, open, away = QueueLine.lowered(t, state.tall + 0.9 / small) -- the claw's head included
		pose, size, squash = CFrame.new(0, TOP + high, 0) * CFrame.Angles(0, math.pi, 0), 1, tall
		done, landing = t >= QueueLine.Lowered, K.Lower
		if not state.claw then
			state.claw = LineClaw.new(folder, 1 / small)
			Fx.play("claw_lower")
		end
		local claw = state.claw :: Claw
		local k = claw.scale
		local head = floor.Y + high + (state.tall * tall + 0.5 * k) + away * RAIL * 1.6
		LineClaw.pose(claw, pad * CFrame.new(0, RAIL * 3, 0), head, open)
	end
	local at = pad * pose
	local stretch = Vector3.new(size / math.sqrt(squash), size * squash, size / math.sqrt(squash))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local home = state.parts[part]
			if not home or (part.Position - home.shown.Position).Magnitude > 0.01 or (part.Size - home.shownSize).Magnitude > 0.01 then
				-- first seen, or the server has moved it since
				home = { rel = floor:ToObjectSpace(part.CFrame), size = part.Size, shown = part.CFrame, shownSize = part.Size }
				state.parts[part] = home
			end
			if done then
				part.Size, part.CFrame = home.size, floor * home.rel
			else
				part.Size = home.size * stretch
				part.CFrame = at * (CFrame.new(home.rel.Position * stretch) * home.rel.Rotation)
				home.shown, home.shownSize = part.CFrame, part.Size
			end
		end
	end
	local own = mine(plot)
	local flying = state.mode ~= "held"
	if own and flying and not state.dropped and t >= (if state.mode then K.Lower else K.Carry) then
		state.dropped = true
		Fx.play("claw_open")
	end
	if flying and not state.landed and t >= landing then
		state.landed = true
		if own then
			Fx.play("reveal_land")
			Fx.shake(0.6)
		end
		local camera = Workspace.CurrentCamera
		if own or (camera and (camera.CFrame.Position - floor.Position).Magnitude < FAR) then
			Particles.play("slam", floor.Position + Vector3.new(0, 0.3, 0), { scale = 1.3 })
		end
	end
	if done then
		if state.claw then
			LineClaw.destroy(state.claw)
		end
		flights[model] = nil
		model:SetAttribute("Arrive", nil) -- on this screen only: it is down
	end
end

local function gone(thing: Instance): boolean
	return not thing:IsDescendantOf(Workspace)
end

function BeltQueue.update()
	local factories = Workspace:FindFirstChild("Factories")
	if not factories then
		return
	end
	local now = Workspace:GetServerTimeNow()
	for _, plot in factories:GetChildren() do
		local pad = plot:FindFirstChild("Toy")
		for _, model in if pad then pad:GetChildren() else {} do
			arrive(plot, model, now)
		end
		local conveyor = plot:FindFirstChild("Conveyor")
		local frame = conveyor and conveyor:GetAttribute("Frame")
		if conveyor and frame and Unbuilt.stands(plot, "rail") then
			local queue = conveyor:FindFirstChild("Queue")
			local own = mine(plot)
			for _, model in if queue then queue:GetChildren() else {} do
				glide(model, conveyor, frame, own, now)
			end
			moveArm(conveyor, frame, now)
		end
	end
	for model, state in glides do
		if gone(model) then
			LineClaw.destroy(state.claw)
			glides[model] = nil
		end
	end
	for model, state in flights do
		if gone(model) then
			if state.claw then
				LineClaw.destroy(state.claw)
			end
			flights[model] = nil
		end
	end
	for model, one in pods do
		if gone(model) then
			ChutePod.destroy(one.pod)
			pods[model] = nil
		elseif not ChutePod.draw(one.pod, one.frame, (now - one.start) * one.speed, one.tall, one.flown) then
			pods[model] = nil
		end
	end
	for conveyor, arm in arms do
		if gone(conveyor) then
			LineClaw.destroy(arm.claw)
			for _, beam in arm.beams do
				beam:Destroy()
			end
			arms[conveyor] = nil
		end
	end
end

return BeltQueue
