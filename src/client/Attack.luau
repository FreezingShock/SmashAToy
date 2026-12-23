-- Plays every weapon's attack on every character near the camera: body, arms, the weapon's moving
-- parts, its streak and its effects. What moves when is data in Shared/Attacks/<tool>; anything
-- special is a function in Attacks/<tool> here. The server decides hits and the toy's damage.
-- Close-up weapons fight in combos (Shared/Combo): the body blinks round the toy, or lunges and
-- flips on the spot if there is none, and always ends up standing where the character really is.
--
--   Attack.play(character, tool, target, speed, from, strike)      an attack starts; for a combo,
--       where round the toy it comes from and which strike it is
--   Attack.launch(character, tool, target, delay, free)   its shot is on the way; false if it has
--                                                    no effect. free: there is no toy to hit
--   Attack.hit(character, tool, position)            the toy broke here
--   Attack.from(character)                           where the body is, which a blow comes from
--   Attack.point(character, "muzzle")                where a named point of the held weapon is
--   Attack.add(model), Attack.remove(model)          a worker, which fights like a player
--   Attack.hide(character, "bomb", seconds)          takes a group out of the hand for a while
-- Effect functions get ctx: character, tool, info, own, calm, target, last (a combo's finisher), delay, position, and
-- ctx.point(name), ctx.hide(group, seconds), ctx.keep(instance or function) to clean up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local AttackPose = require(Shared:WaitForChild("AttackPose"))
local Combo = require(Shared:WaitForChild("Combo"))
local Config = require(Shared:WaitForChild("Config"))
local Tiers = require(Shared:WaitForChild("Tiers"))
local Tools = require(Shared:WaitForChild("Tools"))

local Anim = require(script.Parent.Anim)
local Chain = require(script.Parent.Chain)
local Ghost = require(script.Parent.Ghost)
local Particles = require(script.Parent.Particles)
local Rig = require(script.Parent.Rig)
local Settings = require(script.Parent.Settings)
local SlowMo = require(script.Parent.SlowMo)

local Attack = {}

local C = Config.Attack
local FINISH, HOLD = 0.035, 0.11 -- seconds a finisher holds on top of its weapon's, and the longest hold

local states: { [Model]: any } = {}
local effects: { [string]: any } = {}
local workers: { [Model]: string } = {} -- avatars nobody plays (client/WorkerView): "seen" or "unseen"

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
		last = state ~= nil and state.strike ~= nil and state.strike.last,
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

local function ribbon(spec: any, on: BasePart, from: Vector3, to: Vector3, color: { number }): Trail
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.CFrame, b.CFrame = CFrame.new(from), CFrame.new(to)
	a.Parent, b.Parent = on, on
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Color = ColorSequence.new(Color3.fromRGB(color[1], color[2], color[3]))
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	trail.LightEmission = 0.8
	trail.Lifetime = spec.life or 0.16
	trail.MinLength = 0.05
	trail.Enabled = false
	trail.Parent = on
	return trail
end

-- the tier of the gloves being worn, 0 with bare hands
local function gloveTier(character: Model): number
	local gloves = character:FindFirstChild("Gloves")
	return gloves and gloves:GetAttribute("Tier") or 0
end

-- the streaks behind the two fists, in the color of the gloves
local function fistTrails(state: any): { [string]: Trail }
	local spec = state.data.trail
	local tier = gloveTier(state.character)
	local color = if tier > 0 then Tiers.get(tier).glow else spec.color
	local out = {}
	for _, side in { "right", "left" } do
		local hand, down = state.rig:fist(side)
		if hand then
			out[side] = ribbon(spec, hand, Vector3.new(spec.a[1], spec.a[2] - down, spec.a[3]),
				Vector3.new(spec.b[1], spec.b[2] - down, spec.b[3]), color)
		end
	end
	return out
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
	local from = (fromModel * CFrame.new(AttackPose.vector(spec.a))).Position
	local to = (fromModel * CFrame.new(AttackPose.vector(spec.b))).Position
	return ribbon(spec, on, from, to, spec.color)
end

-- `tool` is nil for the Fists, which hold nothing
local function newState(character: Model, tool: Instance?, info: any): any
	local rig = Rig.new(character)
	if not rig:ready() or not (info.bare or (tool :: Instance):FindFirstChild("Handle")) then
		return nil
	end
	local data = AttackPose.get(info.id)
	local state: any = {
		character = character, tool = tool, info = info, data = data, rig = rig, own = character == Players.LocalPlayer.Character,
		motors = {}, pivots = { Body = { 0, data.grip, 0 } }, spin = {}, spinSpeed = {}, hidden = {}, kept = {},
		pose = data.carry, weight = 0, carry = 0, turn = 0, next = 0, step = CFrame.identity, time = 0,
	}
	for _, d in if tool then tool:GetDescendants() else {} do
		if d:IsA("Motor6D") then
			state.motors[d.Name] = d
		end
	end
	for name, joint in data.joints do
		state.pivots[name] = joint.at
		state.spin[name] = Vector3.zero
		state.spinSpeed[name] = 0
	end
	if data.bare then
		state.fists, state.gloves = fistTrails(state), gloveTier(character)
	else
		state.trail = trailFor(state)
	end
	state.chain = data.chain and Chain.new(data)
	return state
end

local function drop(state: any)
	state.rig:apply({}, 0, 0, 0)
	state.rig:loosen(false)
	for group in state.hidden do
		Attack.hide(state.character, group, 0)
	end
	if state.trail then
		state.trail.Attachment0:Destroy()
		state.trail.Attachment1:Destroy()
		state.trail:Destroy()
	end
	for _, trail in state.fists or {} do
		trail.Attachment0:Destroy()
		trail.Attachment1:Destroy()
		trail:Destroy()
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

-- The state for whatever weapon the character holds now. Holding nothing there is one only once the
-- Fists (`want`) have been used.
local function current(character: Model?, want: any?): any
	if not character then
		return nil
	end
	local state = states[character]
	-- a worker's is a plain model: Roblox would try to equip a real Tool
	local tool: Instance? = character:FindFirstChildOfClass("Tool") or (if workers[character] then character:FindFirstChild("WorkerTool") else nil)
	local info = tool and Tools.get(tool:GetAttribute("SmashTool"))
	if not tool then
		info = if want and want.bare then want elseif state and state.info.bare then state.info else nil
	end
	-- new gloves mean new streaks
	if state and (state.tool ~= tool or state.info ~= info or not character.Parent
		or (state.fists and state.gloves ~= gloveTier(character))) then
		drop(state)
		state = nil
	end
	if not state and info then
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

-- the knuckles in a pose, seen from the root part: of one hand, or between the two
local function knuckles(state: any, turns: any, hand: string?): Vector3
	if hand == "both" then
		return (knuckles(state, turns, "right") + knuckles(state, turns, "left")) / 2
	end
	local frame, down = state.rig:limb(turns, hand or "right")
	return frame * (AttackPose.vector(state.data.tip) - Vector3.yAxis * down)
end

-- where the end of the weapon is in a pose, seen from the root part
local function tipOf(state: any, pose: any): Vector3
	if state.data.bare then
		return knuckles(state, state.rig:turns(pose, CFrame.identity), state.strike and state.strike.hand)
	end
	local _, model = modelFrame(state, state.rig:turns(pose, CFrame.identity), pose)
	if state.chain then
		return Chain.reach(state.data, model, pose.flail, CFrame.identity)
	end
	return (model * onGroup(state, state.data.tipOn, pose)) * AttackPose.vector(state.data.tip)
end

-- where the target is from the character, or nil if there is none within reach
local function targetFrom(state: any): Vector3?
	local at = state.target and state.rig.root.CFrame:PointToObjectSpace(state.target)
	return if at and at.Magnitude <= C.Blink then at else nil
end

-- which way round the body faces to hit the target
local function facing(state: any, at: Vector3): CFrame
	local from = if state.source and not state.calm then state.rig.root.CFrame:PointToObjectSpace(state.source) else Vector3.zero
	local way = (at - from) * Vector3.new(1, 0, 1)
	return if way.Magnitude < 0.5 then CFrame.identity else CFrame.Angles(0, math.atan2(-way.X, -way.Z), 0)
end

-- Where the body has to be, seen from the character, for the end of the weapon to be on the target
-- when it strikes; and which way it faces.
local function stance(state: any): (CFrame, CFrame)
	local at = targetFrom(state)
	if state.calm or not state.strike then
		local turn = if at then facing(state, at) else CFrame.identity
		return turn, turn
	end
	local turn = if at then facing(state, at) else CFrame.identity
	local spot: Vector3 = at or AttackPose.vector(state.strike.air)
	local lean = state.strike.lean
	local hips = state.rig.joints.body.C0.Position -- what the body turns about
	if state.data.bare then
		-- a puncher stands up straight, facing the toy; the arms do the aiming (aimArms)
		local offset = spot - hips - turn * (state.tip - hips)
		return CFrame.new(offset.X, math.max(offset.Y, -C.Crouch), offset.Z) * turn, turn
	end
	local body, offset
	local low = if at then -C.Crouch else -0.05
	-- a low spot needs the body tipped further over it, not pushed through the floor
	for extra = 0, 70, 7 do
		body = turn * CFrame.Angles(0, math.rad(lean[2]), 0) * CFrame.Angles(math.rad(lean[1] - extra), 0, 0) * CFrame.Angles(0, 0, math.rad(lean[3]))
		offset = spot - hips - body * (state.tip - hips)
		if offset.Y >= low then
			break
		end
	end
	return CFrame.new(offset.X, math.max(offset.Y, low), offset.Z) * body, turn
end

-- Punches stay at the player's own height: a higher or lower spot is reached by raising or dropping
-- the arms, so the body need not tip over or leave the floor.
local ARM = 2.2 -- studs from the shoulder to the knuckles, roughly
local function aimArms(state: any, move: { any }, height: number): { any }
	local turn = math.clamp(math.deg(math.atan2(height - state.tip.Y, ARM)), -50, 30)
	local out = {}
	for i, key in move do
		local pose = table.clone(key[2])
		for _, side in { "right", "left" } do
			if pose[side] and key[1] <= state.data.hit + 0.07 then
				pose[side] = { pose[side][1] + turn, pose[side][2], pose[side][3] }
			end
		end
		out[i] = { key[1], pose, key[3] }
	end
	return out
end

-- leaves a ghost where the body was; it is somewhere else the next frame
local function blink(state: any)
	local color = state.data.trail and state.data.trail.color or { 160, 225, 255 }
	Ghost.leave(state.character, Color3.fromRGB(color[1], color[2], color[3]))
	Particles.play("poof", (state.rig.root.CFrame * state.step).Position, { scale = 0.6 })
	if state.chain then
		state.chain:reset()
	end
end

function Attack.play(character: Model?, tool: any, target: Vector3?, speed: number?, from: Vector3?, strike: number?)
	local state = current(character, tool)
	if not state or state.info ~= tool then
		return
	end
	local data = state.data
	state.calm = Anim.reduced()
	state.strike, state.home = nil, nil
	if data.combo then
		state.strike = Combo.strike(data, strike or state.next)
		state.next = (strike or state.next) + 1
		state.move = state.strike.move
	else
		state.move = data.moves[state.next % #data.moves + 1]
		state.next += 1
	end
	state.from = AttackPose.unwound(state.pose)
	state.time, state.speed, state.frozen = 0, speed or 1, 0
	state.target, state.source, state.struck, state.fired = target, from, false, 0
	-- hold the pose a little past the end, so quick repeats run together
	state.busy = math.max(AttackPose.length(state.move), tool.interval * 1.15 + 0.07)
	state.over = state.busy
	state.tip = tipOf(state, AttackPose.sample(state.move, state.from, data.hit))
	local at = targetFrom(state)
	if state.strike and at and not state.calm then
		state.over = math.max(state.busy, Combo.wait(tool.interval)) -- the next click may be a moment away
	end
	if data.bare and at then
		state.move = aimArms(state, state.move, at.Y)
		state.tip = tipOf(state, AttackPose.sample(state.move, state.from, data.hit))
	end
	-- the way in: drawn back from the target, then through it
	state.began, state.coil, state.blinked = state.step, nil, false
	if state.strike and not state.calm then
		local goal, turn = stance(state)
		local dive = state.strike.kind == "dive"
		state.coil = turn * Vector3.new(0, if dive then 3.5 else 0.9, if dive then 1.5 elseif data.combo.hold then 1.6 else 2.4)
		if data.bare then
			state.coil = turn * Vector3.new(0, 0, 1.6) -- straight back, then straight in
		end
		if state.strike.fresh or state.strike.last then
			if (goal.Position - state.step.Position).Magnitude > C.Dash then
				blink(state)
				state.blinked = true
			end
		elseif data.combo.hold then
			state.coil = nil -- already there: keep leaning on it
		else
			state.coil *= 0.5
		end
	end
	call(character :: Model, tool, "start")
end

-- where the body is, seen from the character, during a strike
local function strikeStep(state: any): CFrame
	local goal, turn = stance(state)
	local hit = state.data.hit
	local along = math.min(1, state.time / hit)
	local ease = AttackPose.Ease.smooth(along)
	if not state.strike or state.calm then
		return state.began:Lerp(goal, ease)
	end
	local step = goal
	if along < 1 then
		if state.coil then
			local back = CFrame.new(state.coil) * goal
			if state.blinked then
				step = back:Lerp(goal, AttackPose.Ease.into(along))
			elseif along < 0.5 then
				step = state.began:Lerp(back, AttackPose.Ease.out(along * 2))
			else
				step = back:Lerp(goal, AttackPose.Ease.into(along * 2 - 1))
			end
		else
			step = state.began:Lerp(goal, ease)
		end
		return step * AttackPose.turn({ state.strike.flip[1] * (1 - ease), state.strike.flip[2] * (1 - ease), state.strike.flip[3] * (1 - ease) })
	end
	if state.data.combo.hold then
		return goal
	end
	-- springs back off the blow, then starts to drop
	local after = math.min(state.time - hit, 0.6)
	local off = goal * CFrame.new(0, 0, 1.1 * AttackPose.Ease.out(math.min(1, after / 0.3)))
	local y = math.max(off.Y - 5 * after * after, math.min(off.Y, -0.2))
	off += Vector3.new(0, y - off.Y, 0)
	-- a slow weapon has time to get back upright before the next one, on its feet if nothing holds it up
	local up = AttackPose.Ease.smooth(math.clamp((state.time - hit - 0.26) / 0.3, 0, 1))
	if up == 0 then
		return off
	end
	return off:Lerp(CFrame.new(off.X, if targetFrom(state) then off.Y else 0, off.Z) * turn, up)
end

local function walking(state: any): boolean
	return (state.rig.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 3
end

-- The combo is over: back to the character and onto both feet, however far away the body got.
local function goHome(state: any)
	local far = state.step.Position.Magnitude > C.Dash
	if not state.strike or state.calm or (walking(state) and not far) then
		return
	end
	local flip, move = Combo.home(state.next, state.data.bare)
	if far then
		blink(state)
		state.step = CFrame.new(0, 3, 0)
	elseif not state.strike.last or state.data.bare then
		flip = { 0, 0, 0 } -- a stray swing just settles
	end
	state.home = { time = 0, from = state.step, flip = flip, move = move, pose = AttackPose.unwound(state.pose), hop = if state.data.bare then 0 elseif far or state.strike.last then 1.4 else 0 }
end

local function approach(value: number, goal: number, step: number): number
	return if value < goal then math.min(goal, value + step) else math.max(goal, value - step)
end

local function homeStep(home: any): CFrame
	local along = math.min(1, home.time / Combo.Lands)
	local ease = AttackPose.Ease.smooth(along)
	local at = home.from:Lerp(CFrame.identity, ease) + Vector3.new(0, 4 * along * (1 - along) * home.hop, 0)
	return at * AttackPose.turn({ home.flip[1] * (1 - ease), home.flip[2] * (1 - ease), home.flip[3] * (1 - ease) })
end

local function update(state: any, dt: number)
	if state.own then
		dt *= SlowMo.rate() -- the last swing is seen slowly too
	end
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
				-- the last blow of a combo holds longest
				local finisher = if data.freeze and state.strike and state.strike.last then FINISH else 0
				state.frozen = math.min(HOLD, (data.freeze or 0) + finisher)
			end
			call(state.character, state.info, "hit")
		end
		for i, event in data.events or {} do
			if state.fired < i and state.time >= event[1] then
				state.fired = i
				call(state.character, state.info, event[2])
			end
		end
		if state.time >= state.over or (state.time >= state.busy and walking(state)) then
			state.move = nil
			state.from = nil
			state.last = pose
			goHome(state)
		end
	end
	local home = state.home
	if home then
		home.time += dt
		pose = AttackPose.sample(home.move, home.pose, home.time)
		state.last = pose
		state.rest = nil
		if home.time >= Combo.Home or (home.time >= Combo.Lands and walking(state)) then
			state.home, home = nil, nil
		end
	end
	local posing = attacking or home ~= nil

	-- arms go back to carrying, the body back to walking
	state.weight = approach(state.weight, if posing then 1 else 0, dt / (if posing then C.BlendIn else C.BlendOut))
	state.carry = approach(state.carry, 1, dt / 0.15)
	local ease = AttackPose.Ease.smooth(state.weight)
	if posing then
		state.pose = if ease < 1 then AttackPose.blend(data.carry, pose, ease) else pose
	elseif state.weight > 0 then
		state.pose = AttackPose.blend(data.carry, AttackPose.unwound(state.last), ease)
	else
		state.pose = data.carry
	end
	pose = state.pose

	if home then
		state.step = homeStep(home)
	elseif state.move then
		state.step = strikeStep(state)
		state.rest = state.step
	else
		state.step = if state.rest then CFrame.identity:Lerp(state.rest, ease) else CFrame.identity
	end
	local move = state.step
	local working = attacking and state.time < state.busy -- not while it waits for the next click
	if data.buzz and working and not state.calm then
		local t = os.clock() * 70
		move *= CFrame.new(math.sin(t) * data.buzz, math.cos(t * 1.3) * data.buzz, 0)
	end

	-- the weapon's own parts
	for name, rate in data.spins or {} do
		state.spinSpeed[name] = approach(state.spinSpeed[name], if working then 1 else 0, dt / (if working then 0.1 else 0.7))
		local spun = state.spin[name] + AttackPose.vector(rate) * state.spinSpeed[name] * dt
		state.spin[name] = Vector3.new(spun.X % 360, spun.Y % 360, spun.Z % 360)
	end
	local rig = state.rig
	local turns = rig:turns(pose, move)
	local chest, model = modelFrame(state, turns, pose)
	local leftWeight = state.weight
	-- empty arms are left to walk until a punch is thrown
	local carry = if data.bare then state.weight else state.carry
	if data.off then
		rig:reach(turns, chest, model * AttackPose.vector(data.off))
		leftWeight = 1
	end
	if state.own then
		rig:loosen(state.step.Position.Magnitude > 1)
	end
	rig:apply(turns, state.weight, carry, if data.carry.left or data.off then math.max(leftWeight, state.carry) else leftWeight)

	local motors = state.motors
	if motors.Body then
		motors.Body.Transform = AttackPose.turn(pose.tool)
	end
	if state.chain then
		state.chain:step(dt, rig.root.CFrame * model, rig.root.CFrame * state.step, if state.move then pose.flail else nil, state.weight)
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
	local spec = data.trail
	local streaking = spec ~= nil and attacking and state.time >= spec.from and state.time <= spec.to and Settings.get("particles") > 0
	if state.trail then
		state.trail.Enabled = streaking
	end
	for side, trail in state.fists or {} do
		local hand = state.strike and state.strike.hand
		trail.Enabled = streaking and (hand == side or hand == "both")
	end
end

-- stops a swing where it is for a moment, for the blow that finishes a toy
function Attack.hold(character: Model?, seconds: number)
	local state = character and states[character]
	if state and state.move and state.struck and not state.calm then
		state.frozen = math.max(state.frozen, math.min(HOLD, seconds))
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
		local weld = part:FindFirstChildOfClass("WeldConstraint") or part:FindFirstChildOfClass("Weld") -- a worker's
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
	if state.data.bare then
		local hand = state.strike and state.strike.hand
		return state.rig.root.CFrame * CFrame.new(knuckles(state, state.rig:turns(pose, state.step), hand))
	end
	local _, model = modelFrame(state, state.rig:turns(pose, state.step), pose)
	if state.chain then
		return state.rig.root.CFrame * CFrame.new(Chain.reach(state.data, model, pose.flail, state.step.Rotation))
	end
	return state.rig.root.CFrame * model * onGroup(state, group, pose) * CFrame.new(AttackPose.vector(at))
end

-- where the body is in the world, which is where a blow comes from
function Attack.from(character: Model?): Vector3?
	local state = character and states[character]
	return state and (state.rig.root.CFrame * state.step).Position
end

-- where the body will be when the blow lands
function Attack.goal(character: Model?): Vector3?
	local state = character and states[character]
	return state and (state.rig.root.CFrame * (stance(state))).Position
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
	local function step(character: Model?)
		local state = current(character)
		if state then
			if (state.rig.root.Position - eye).Magnitude <= C.See and workers[character :: Model] ~= "unseen" then
				state.away = false
				update(state, dt)
			elseif not state.away then
				state.away = true
				state.rig:apply({}, 0, 0, 0)
				state.rig:loosen(false)
				state.move, state.home, state.rest, state.weight, state.step = nil, nil, nil, 0, CFrame.identity
			end
		end
	end
	for _, player in Players:GetPlayers() do
		step(player.Character)
	end
	for worker in workers do
		step(worker)
	end
end

function Attack.add(model: Model)
	workers[model] = "seen"
end

-- a worker off the screen is not posed
function Attack.watched(model: Model, seen: boolean)
	workers[model] = if seen then "seen" else "unseen"
end

function Attack.remove(model: Model)
	if states[model] then
		drop(states[model])
	end
	workers[model] = nil
end

function Attack.init()
	-- after the walking animation has been worked out, before it is shown
	RunService.PreSimulation:Connect(FrameCost.wrap("attack", Attack.update))
end

return Attack
