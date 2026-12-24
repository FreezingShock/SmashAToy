-- Moves the ceiling lines, on this screen only: waiting toys glide along in their claws, a new one
-- comes up out of the hatch, and the arm takes the next toy over the pad and drops it, growing to
-- full size. The server says where things belong (server/Conveyor, ToyPad.deliver); where that is
-- at each moment is shared/QueueLine.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Layout = require(Shared:WaitForChild("MapLayout"))
local QueueLine = require(Shared:WaitForChild("QueueLine"))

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
-- `spot`: where on the line it is now; it goes `from` -> `to`, starting at `start`
type Glide = { offset: CFrame, claw: Claw, tall: number, spot: number, from: number, to: number, start: number, still: boolean, held: boolean, opened: boolean, gripped: boolean, waiting: boolean }
-- where each part really stands and its size (the server's), and where this screen last put it
type Home = { rel: CFrame, size: Vector3, shown: CFrame, shownSize: Vector3 }
type Hatch = { doors: { Model }, lift: BasePart?, lifts: boolean, start: number, still: boolean, frame: CFrame? }
-- `mode`: "held" hidden until whoever shows the win lets go, "lowered" by a claw of its own, else dropped
type Flight = { parts: { [BasePart]: Home }, dropped: boolean, landed: boolean, start: number, mode: string?, claw: Claw?, tall: number }
type Arm = { claw: Claw, beams: { Part }, start: number, tall: number, still: boolean, frame: CFrame? }

local glides: { [Instance]: Glide } = {}
local flights: { [Instance]: Flight } = {}
local arms: { [Instance]: Arm } = {}
local hatches: { [Instance]: Hatch } = {}
local holding, gripped = false, false
local folder: Folder

BeltQueue.HatchSeconds = QueueLine.HatchSeconds

-- While on, a toy that just joined this player's line stays under the shut hatch: whoever shows it
-- being won lets go when the hatch should open. `how` "carried": a claw already has it, and pulls it
-- from under the floor to the rail in one go; otherwise a lift brings it up and the claw comes down.
-- The same goes for a toy won straight onto the empty pad: carried, a claw lowers it at full size.
function BeltQueue.hold(on: boolean, how: string?)
	holding, gripped = on, not on and how == "carried"
	local now = Workspace:GetServerTimeNow()
	for _, state in flights do
		if state.mode == "held" and not on then
			state.mode = if gripped then "lowered" else nil
			state.start = if gripped then now else now - K.Carry
			gripped = false
		end
	end
end

-- where the toy being held will come out: "line" or "pad", or nil when it will not be seen (the
-- line is full, or it has moved on by itself), how tall it is there
-- and the size of the claw that lowers it
function BeltQueue.held(): (string?, number, number)
	for model, state in flights do
		if state.mode == "held" then
			return "pad", state.tall, 1 / (model:GetAttribute("Small") or 0.3)
		end
	end
	for _, state in glides do
		if state.waiting and not state.opened then
			return "line", state.tall, 1
		end
	end
	return nil, 0, 1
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

-- the hatch's doors and lift, for as long as they move
local function moveHatch(conveyor: Instance, frame: CFrame, now: number)
	local hatch = hatches[conveyor]
	if not hatch then
		hatch = { doors = {}, lift = nil, lifts = true, start = -100, still = true, frame = nil }
		hatches[conveyor] = hatch
	end
	if hatch.still and hatch.frame == frame then
		return
	end
	if #hatch.doors < 2 or not hatch.lift then -- the room may still be streaming in
		table.clear(hatch.doors)
		for _, child in conveyor:GetChildren() do
			if child.Name == "HatchDoor" and (child :: Model).PrimaryPart then
				table.insert(hatch.doors, child :: Model)
			end
		end
		hatch.lift = conveyor:FindFirstChild("HatchLift") :: BasePart?
	end
	local t = now - hatch.start
	local open = QueueLine.hatch(t)
	for _, door in hatch.doors do
		door:PivotTo(frame * door:GetAttribute("Hinge") * CFrame.Angles(0, 0, -door:GetAttribute("Side") * open * math.rad(112)))
	end
	if hatch.lift then
		-- up with the toy, and down again as the doors shut
		local up = if t < QueueLine.HatchSeconds + K.Shut then 1 - QueueLine.sunk(t, 0) / QueueLine.sunk(0, 0) else open
		local dock = QueueLine.pose(QueueLine.Dock)
		if not hatch.lifts then
			up = 0
		end
		hatch.lift.CFrame = frame * CFrame.new(dock.X, 0.3 + (dock.Y - 0.4) * up, dock.Z)
	end
	hatch.still, hatch.frame = t > QueueLine.HatchSeconds + K.Shut + K.Open, frame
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
		local fresh = enters ~= nil and now - enters < QueueLine.HatchSeconds + K.Enter
		state = { offset = stand:ToObjectSpace(model:GetPivot()), claw = LineClaw.new(folder), tall = model:GetAttribute("Tall") or K.ToySize,
			spot = place, from = place, to = place, start = -10, still = false, held = not fresh, opened = false, gripped = false, waiting = false }
		if fresh then
			state.spot, state.from, state.start = QueueLine.Dock, QueueLine.Dock, enters
		end
		glides[model] = state
	end
	if place ~= state.to then
		-- one still waiting for its claw keeps waiting, for the new place
		if state.held then
			state.from, state.start = state.spot, now
			if own then
				Fx.play("claw_motor")
			end
		end
		state.to, state.still = place, false
	elseif state.still then
		return
	end
	local age = now - state.start
	local grab, sunk = 1, 0 -- how far down the claw has come, and how deep in the hatch the toy still is
	if not state.held then
		if own and holding and not state.opened then
			state.start, age, state.waiting = now, 0, true
		elseif not state.opened then
			state.opened, state.gripped = true, own and gripped
			gripped = gripped and not own
			local hatch = hatches[conveyor]
			if hatch then
				hatch.start, hatch.still, hatch.lifts = state.start, false, not state.gripped
			end
			if own then
				Fx.play(if state.gripped then "claw_lift" else "claw_lower")
				Particles.play("poof", (frame * QueueLine.pose(QueueLine.Dock)).Position, { scale = 1.4 })
			end
		end
		local lead = QueueLine.HatchSeconds
		if state.gripped then
			lead = K.Open + K.Pull
			state.spot = QueueLine.Lifted
			sunk = QueueLine.pulled(age, state.tall)
		else
			sunk = QueueLine.sunk(age, state.tall)
			grab = math.clamp(age / lead, 0, 1)
		end
		age -= lead
		if age >= 0 then
			state.held = true
			state.start += lead
			if state.gripped then
				state.from, sunk = QueueLine.Lifted, 0
			elseif own then
				Fx.play("claw_grab")
			end
		end
	end
	local entering = state.from > QueueLine.Shown
	local seconds = if entering then math.max(K.Step, K.Enter * (state.from - QueueLine.Shown)) else K.Step
	local t = math.clamp(age / seconds, 0, 1)
	if state.held then
		state.spot = state.from + (state.to - state.from) * smooth(t)
	end
	-- sent to the front: down, along under the others, and up
	local dip = if not entering and state.from - state.to > 1.01 then K.Dip * math.min(1, math.sin(t * math.pi) * 1.6) else 0
	local pose = QueueLine.pose(state.spot)
	model:PivotTo(frame * (pose - Vector3.new(0, dip + sunk, 0)) * state.offset)
	-- a claw that already has the toy comes up with it
	local head = pose.Y - dip - (if state.gripped then sunk else 0) + state.tall + 0.5
	if grab < 1 then
		head += (RAIL - 2 - head) * (1 - smooth(grab))
	end
	LineClaw.pose(state.claw, frame * (CFrame.new(pose.X, RAIL, pose.Z) * pose.Rotation), frame.Y + head, 1 - grab)
	state.still = t >= 1 and state.held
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
	local t = now - (if state then state.start else start)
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
		if holding and mine(plot) and not model:GetAttribute("Carried") then
			state.mode, state.dropped, state.landed = "held", false, false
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
			moveHatch(conveyor, frame, now)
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
	for conveyor in hatches do
		if gone(conveyor) then
			hatches[conveyor] = nil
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
