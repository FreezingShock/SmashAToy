-- Plays every weapon's attack on every character near the camera: body, arms, the weapon's moving
-- parts, its streak and its effects. What moves when is data in Shared/Attacks/<tool>; anything
-- special is a function in Attacks/<tool> here. The server decides hits and the toy's damage.
--
--   Attack.play(character, tool, target, speed)      an attack starts
--   Attack.launch(character, tool, target, delay, free)   its shot is on the way; false if it has
--                                                    no effect. free: there is no toy to hit
--   Attack.hit(character, tool, position)            the toy broke here
--   Attack.point(character, "muzzle")                where a named point of the held weapon is
--   Attack.hide(character, "bomb", seconds)          takes a group out of the hand for a while
-- Effect functions get ctx: character, tool, info, own, calm, target, delay, position, and
-- ctx.point(name), ctx.hide(group, seconds), ctx.keep(instance or function) to clean up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AttackPose = require(Shared:WaitForChild("AttackPose"))
local Config = require(Shared:WaitForChild("Config"))
local Tools = require(Shared:WaitForChild("Tools"))

local Anim = require(script.Parent.Anim)
local Chain = require(script.Parent.Chain)
local Rig = require(script.Parent.Rig)
local Settings = require(script.Parent.Settings)

local Attack = {}

local C = Config.Attack
local states: { [Model]: any } = {}
local effects: { [string]: any } = {}

local function effectsOf(id: string): any
	if effects[id] == nil then
		local module = script.Parent:WaitForChild("Attacks"):FindFirstChild(id)
		effects[id] = if module then require(module) :: any else {}
	end
	return effects[id]
end

-- calls the weapon's own effect, if it has one. A shot can land after its weapon was put away, so
-- this works without a state.
local function call(character: Model, info: any, name: string, extra: { [string]: any }?): boolean
	local fn = effectsOf(info.id)[name]
	if not fn then
		return false
	end
	local state = states[character]
	if state and state.info ~= info then
		state = nil
	end
	local ctx = {
		character = character, tool = state and state.tool, info = info, target = state and state.target,
		own = character == Players.LocalPlayer.Character,
		calm = Settings.on("calm") or Anim.reduced(),
		point = function(point: string)
			return Attack.point(character, point)
		end,
		hide = function(group: string, seconds: number)
			if state then
				Attack.hide(character, group, seconds)
			end
		end,
		keep = function(item: any)
			if state then
				table.insert(state.kept, item)
			end
			return item
		end,
	}
	for key, value in extra or {} do
		(ctx :: any)[key] = value
	end
	task.spawn(fn, ctx)
	return true
end

-- the streak behind a swing: two points on the weapon joined by a fading ribbon
local function trailFor(state: any): Trail?
	local spec = state.data.trail
	local motor = spec and state.motors[spec.on or "Body"]
	if not motor then
		return nil
	end
	-- the model is written about its handle; the joint knows where its own pivot is on both
	local on = motor.Part1
	local fromModel = motor.C1 * CFrame.new(-AttackPose.vector(state.pivots[spec.on or "Body"]))
	local function attach(at: { number }): Attachment
		local a = Instance.new("Attachment")
		a.CFrame = CFrame.new(fromModel * AttackPose.vector(at))
		a.Parent = on
		return a
	end
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = attach(spec.a), attach(spec.b)
	trail.Color = ColorSequence.new(Color3.fromRGB(spec.color[1], spec.color[2], spec.color[3]))
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	trail.LightEmission = 0.8
	trail.Lifetime = spec.life or 0.16
	trail.MinLength = 0.05
	trail.Enabled = false
	trail.Parent = on
	return trail
end

local function newState(character: Model, tool: Tool, info: any): any
	local rig = Rig.new(character)
	local handle = tool:FindFirstChild("Handle")
	if not rig:ready() or not handle then
		return nil
	end
	local data = AttackPose.get(info.id)
	local state: any = {
		character = character, tool = tool, info = info, data = data, rig = rig, own = character == Players.LocalPlayer.Character,
		motors = {}, pivots = { Body = { 0, data.grip, 0 } }, spin = {}, spinSpeed = {}, hidden = {}, kept = {},
		pose = data.carry, weight = 0, carry = 0, turn = 0, next = 0, step = CFrame.identity, time = 0,
	}
	for _, d in tool:GetDescendants() do
		if d:IsA("Motor6D") then
			state.motors[d.Name] = d
		end
	end
	for name, joint in data.joints do
		state.pivots[name] = joint.at
		state.spin[name] = Vector3.zero
		state.spinSpeed[name] = 0
	end
	state.trail = trailFor(state)
	state.chain = data.chain and Chain.new(data)
	return state
end

local function drop(state: any)
	state.rig:apply({}, 0, 0, 0)
	for group in state.hidden do
		Attack.hide(state.character, group, 0)
	end
	if state.trail then
		state.trail.Attachment0:Destroy()
		state.trail.Attachment1:Destroy()
		state.trail:Destroy()
	end
	for _, item in state.kept do
		if type(item) == "function" then
			item()
		else
			item:Destroy()
		end
	end
	states[state.character] = nil
end

-- the state for whatever weapon the character holds now
local function current(character: Model?): any
	if not character then
		return nil
	end
	local state = states[character]
	local tool = character:FindFirstChildOfClass("Tool")
	local info = tool and Tools.get(tool:GetAttribute("SmashTool"))
	if state and (state.tool ~= tool or not character.Parent) then
		drop(state)
		state = nil
	end
	if not state and tool and info then
		state = newState(character, tool, info)
		states[character] = state
	end
	return state
end

-- the model's own space, seen from the root part
local function modelFrame(state: any, turns: any, pose: any): (CFrame, CFrame)
	local chest, handle = state.rig:solve(turns)
	local grip = CFrame.new(0, state.data.grip, 0)
	return chest, handle * grip * AttackPose.turn(pose.tool) * grip:Inverse()
end

-- a joint's turn: posed, plus how far it has spun
local function jointTurn(state: any, name: string, pose: any): CFrame
	local spin = state.spin[name]
	return AttackPose.turn(pose[name]) * CFrame.Angles(math.rad(spin.X), math.rad(spin.Y), math.rad(spin.Z))
end

-- carries a point on a moving group back to where the model has it
local function onGroup(state: any, group: string?, pose: any): CFrame
	local out = CFrame.identity
	local name = group
	while name do
		local pivot = CFrame.new(AttackPose.vector(state.pivots[name]))
		out = pivot * jointTurn(state, name, pose) * pivot:Inverse() * out
		name = state.data.joints[name] and state.data.joints[name].parent
	end
	return out
end

-- where the end of the weapon is in a pose, seen from the root part
local function tipOf(state: any, pose: any): Vector3
	local _, model = modelFrame(state, state.rig:turns(pose, CFrame.identity), pose)
	if state.chain then
		return Chain.reach(state.data, model, pose.flail)
	end
	return (model * onGroup(state, state.data.tipOn, pose)) * AttackPose.vector(state.data.tip)
end

function Attack.play(character: Model?, tool: any, target: Vector3?, speed: number?)
	local state = current(character)
	if not state or state.info ~= tool then
		return
	end
	local data = state.data
	local calm = Anim.reduced()
	state.move = data.moves[state.next % #data.moves + 1]
	state.next += 1
	state.from = AttackPose.unwound(state.pose)
	state.time, state.speed, state.frozen = 0, speed or 1, 0
	state.target, state.struck, state.fired = target, false, 0
	state.began = state.step
	-- hold the pose a little past the end, so quick repeats run together
	state.over = math.max(AttackPose.length(state.move), tool.interval * 1.15 + 0.07)
	state.tip = tipOf(state, AttackPose.sample(state.move, state.from, data.hit))
	state.calm = calm
	call(character :: Model, tool, "start")
end

-- how far the body steps, leaps and turns so the weapon's end meets the target
local function stepTo(state: any): CFrame
	if not state.target then
		return CFrame.identity
	end
	local at = state.rig.root.CFrame:PointToObjectSpace(state.target)
	if Vector3.new(at.X, 0, at.Z).Magnitude < 0.5 then
		return CFrame.identity
	end
	local turn = CFrame.Angles(0, math.atan2(-at.X, -at.Z), 0)
	if state.calm or state.data.far then
		return turn
	end
	local off = at - turn * state.tip
	local flat = Vector3.new(off.X, 0, off.Z)
	if flat.Magnitude > C.Step then
		flat = flat.Unit * C.Step
	end
	-- never backwards through whatever is behind the player
	local forward = turn.LookVector
	if flat:Dot(forward) < 0 then
		flat = Vector3.zero
	end
	return CFrame.new(flat + Vector3.new(0, math.clamp(off.Y, -C.Crouch, C.Leap), 0)) * turn
end

local function approach(value: number, goal: number, step: number): number
	return if value < goal then math.min(goal, value + step) else math.max(goal, value - step)
end

local function update(state: any, dt: number)
	local data = state.data
	local pose = data.carry
	local attacking = state.move ~= nil
	if attacking then
		if state.frozen > 0 then
			state.frozen -= dt
		else
			state.time += dt * state.speed
		end
		pose = AttackPose.sample(state.move, state.from, state.time)
		if not state.struck and state.time >= data.hit then
			state.struck = true
			if state.target and not state.calm then
				state.frozen = data.freeze or 0
			end
			call(state.character, state.info, "hit")
		end
		for i, event in data.events or {} do
			if state.fired < i and state.time >= event[1] then
				state.fired = i
				call(state.character, state.info, event[2])
			end
		end
		if state.time >= state.over then
			state.move = nil
			state.from = nil
			state.last = pose
		end
	end

	-- arms go back to carrying, the body back to walking
	state.weight = approach(state.weight, if attacking then 1 else 0, dt / (if attacking then C.BlendIn else C.BlendOut))
	state.carry = approach(state.carry, 1, dt / 0.15)
	local ease = AttackPose.Ease.smooth(state.weight)
	if attacking then
		state.pose = if ease < 1 then AttackPose.blend(data.carry, pose, ease) else pose
	elseif state.weight > 0 then
		state.pose = AttackPose.blend(data.carry, AttackPose.unwound(state.last), ease)
	else
		state.pose = data.carry
	end
	pose = state.pose

	if attacking then
		local along = math.min(1, state.time / data.hit)
		state.step = state.began:Lerp(stepTo(state), AttackPose.Ease.smooth(along))
		state.rest = state.step
	else
		state.step = if state.rest then CFrame.identity:Lerp(state.rest, ease) else CFrame.identity
	end
	local move = state.step
	if data.buzz and attacking and not state.calm then
		local t = os.clock() * 70
		move *= CFrame.new(math.sin(t) * data.buzz, math.cos(t * 1.3) * data.buzz, 0)
	end

	-- the weapon's own parts
	for name, rate in data.spins or {} do
		state.spinSpeed[name] = approach(state.spinSpeed[name], if attacking then 1 else 0, dt / (if attacking then 0.1 else 0.7))
		local spun = state.spin[name] + AttackPose.vector(rate) * state.spinSpeed[name] * dt
		state.spin[name] = Vector3.new(spun.X % 360, spun.Y % 360, spun.Z % 360)
	end
	local rig = state.rig
	local turns = rig:turns(pose, move)
	if move.Position.Y > 1 and state.weight > 0 then -- knees up when it leaves the ground
		turns.rightLeg *= CFrame.Angles(0.7 * ease, 0, 0)
		turns.rightKnee *= CFrame.Angles(-1.1 * ease, 0, 0)
		turns.leftLeg *= CFrame.Angles(-0.25 * ease, 0, 0)
		turns.leftKnee *= CFrame.Angles(-0.7 * ease, 0, 0)
	end
	local chest, model = modelFrame(state, turns, pose)
	local leftWeight = state.weight
	if data.off then
		rig:reach(turns, chest, model * AttackPose.vector(data.off))
		leftWeight = 1
	end
	rig:apply(turns, state.weight, state.carry, if data.carry.left or data.off then math.max(leftWeight, state.carry) else leftWeight)

	local motors = state.motors
	motors.Body.Transform = AttackPose.turn(pose.tool)
	if state.chain then
		state.chain:step(dt, rig.root.CFrame * model, rig.root.CFrame, if attacking then pose.flail else nil, state.weight)
	end
	for name in data.joints do
		if motors[name] then
			motors[name].Transform = if state.chain then state.chain:turn(name) else jointTurn(state, name, pose)
		end
	end
	for group, seen in state.hidden do
		if os.clock() >= seen then
			state.hidden[group] = nil
			Attack.hide(state.character, group, 0)
		end
	end
	if attacking then
		for group, span in data.hide or {} do
			if state.time >= span[1] and state.time < span[2] and not state.hidden[group] then
				Attack.hide(state.character, group, (span[2] - state.time) / state.speed)
			end
		end
	end
	if state.trail then
		local spec = data.trail
		state.trail.Enabled = attacking and state.time >= spec.from and state.time <= spec.to and Settings.get("particles") > 0
	end
end

-- 0 seconds shows the group again
function Attack.hide(character: Model?, group: string, seconds: number)
	local state = character and states[character]
	local motor = state and state.motors[group]
	if not motor then
		return
	end
	local root = motor.Part1
	state.hidden[group] = if seconds > 0 then os.clock() + seconds else nil
	for _, part in state.tool:GetChildren() do
		local weld = part:FindFirstChildOfClass("WeldConstraint")
		if part == root or (weld and weld.Part0 == root) then
			part.LocalTransparencyModifier = if seconds > 0 then 1 else 0
		end
	end
end

-- where a named point of the held weapon is, or the chest if nothing is held
function Attack.point(character: Model?, name: string): CFrame?
	local state = current(character)
	if not state then
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		return root and root.CFrame
	end
	local at = state.data.points[name] or state.data.tip or { 0, 0, 0 }
	local group = if state.data.points[name] then at.on else state.data.tipOn
	local pose = state.pose
	local _, model = modelFrame(state, state.rig:turns(pose, state.step), pose)
	if state.chain then
		return state.rig.root.CFrame * CFrame.new(Chain.reach(state.data, model, pose.flail))
	end
	return state.rig.root.CFrame * model * onGroup(state, group, pose) * CFrame.new(AttackPose.vector(at))
end

function Attack.launch(character: Model?, tool: any, target: Vector3, delay: number, free: boolean?): boolean
	return character ~= nil and call(character, tool, "launch", { target = target, delay = delay, free = free })
end

function Attack.hit(character: Model?, tool: any, position: Vector3)
	if character then
		call(character, tool, "bite", { position = position })
	end
end

function Attack.update(dt: number)
	local eye = Workspace.CurrentCamera.CFrame.Position
	for character, state in states do
		if not character.Parent then
			drop(state)
		end
	end
	for _, player in Players:GetPlayers() do
		local state = current(player.Character)
		if state then
			if (state.rig.root.Position - eye).Magnitude <= C.See then
				state.away = false
				update(state, dt)
			elseif not state.away then
				state.away = true
				state.rig:apply({}, 0, 0, 0)
			end
		end
	end
end

function Attack.init()
	-- after the walking animation has been worked out, before it is shown
	RunService.PreSimulation:Connect(Attack.update)
end

return Attack
