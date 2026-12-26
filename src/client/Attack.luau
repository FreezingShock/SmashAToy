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
--   Attack.glow(character, id)                       the two colors its weapon glows in, and its stage (0 to 5)
-- Effect functions get ctx: character, tool, info, own, calm, target, last (a combo's finisher), delay, position, tier
-- (0 to 5), way (the direction of the blow), floor (the height the character stands at), and
-- ctx.paint({ scale = 1 }), options for Particles.play in the stage's colors and size,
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
local Impacts = require(Shared:WaitForChild("Impacts"))
local WeaponGlow = require(Shared:WaitForChild("WeaponGlow"))
local Tools = require(Shared:WaitForChild("Tools"))

local Anim = require(script.Parent.Anim)
local Chain = require(script.Parent.Chain)
local Ghost = require(script.Parent.Ghost)
local Particles = require(script.Parent.Particles)
local Rig = require(script.Parent.Rig)
local Settings = require(script.Parent.Settings)
local StageIdle = require(script.Parent.StageIdle)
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

-- the way a blow goes: from where it comes from to what it hits, or straight ahead
local function wayOf(state: any, stands: CFrame, target: Vector3?): Vector3
	local from = state and state.source or stands.Position
	local way = if target then target - from else stands.LookVector
	return if way.Magnitude > 0.1 then way.Unit else stands.LookVector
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
	local tier = state and state.tier or 0
	local main, accent = WeaponGlow.of(info.id, tier)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local stands = if root then root.CFrame else CFrame.identity
	local target = extra and extra.target or state and state.target
	local ctx = {
		tier = tier, way = wayOf(state, stands, target), floor = stands.Position.Y - 3,
		paint = function(options: any?): any
			local out = table.clone(options or {})
			local at = out.near or target or stands.Position
			out.color, out.accent, out.tier = out.color or main, out.accent or accent, tier + 1
			out.white = out.white or WeaponGlow.glint(tier)
			-- close to the camera, light on light adds up to white
			out.glow = Impacts.glare((Workspace.CurrentCamera.CFrame.Position - at).Magnitude, 0)
			return out
		end,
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

-- One streak is up to three ribbons on top of each other: a wide soft halo, the color, and a hot thin
-- edge where the weapon's end goes. Phones leave the halo out. Higher stages leave longer streaks.
local function ribbon(state: any, on: BasePart, from: Vector3, to: Vector3)
	local spec, tier = state.data.trail, state.tier
	local main, accent = WeaponGlow.of(state.info.id, tier)
	local life = (spec.life or 0.16) * (1 + 0.14 * tier)
	local across = to - from
	local crystal = tier == StageIdle.Crystal -- it covers what is behind it more than it lights it up, or it is white
	local function add(a: Vector3, b: Vector3, colors: ColorSequence, clear: number, lasts: number, halo: boolean?)
		local first, second, trail = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
		first.CFrame, second.CFrame = CFrame.new(a), CFrame.new(b)
		first.Parent, second.Parent = on, on
		trail.Attachment0, trail.Attachment1 = first, second
		trail.Color = colors
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, clear), NumberSequenceKeypoint.new(0.45, clear + (1 - clear) * 0.35), NumberSequenceKeypoint.new(1, 1) })
		trail.LightEmission, trail.LightInfluence = if crystal then 0.35 else 1, 0
		trail.Lifetime, trail.MinLength, trail.FaceCamera = lasts, 0.05, false
		trail.Enabled = false
		trail.Parent = on
		table.insert(state.trails, { trail = trail, first = first, second = second, side = state.side, halo = halo })
	end
	if not Particles.phone() then
		add(from - across * 0.5, to + across * 0.3, ColorSequence.new(main, accent), 0.8, life * 1.3, true)
	end
	add(from, to, ColorSequence.new({ ColorSequenceKeypoint.new(0, main), ColorSequenceKeypoint.new(0.4, main), ColorSequenceKeypoint.new(1, accent) }), 0.3, life)
	add(from + across * 0.74, to + across * 0.06, ColorSequence.new(main:Lerp(Color3.new(1, 1, 1), if crystal then 0.25 else 0.7), main), 0.08, life * 0.75)
end

-- the tier of the gloves being worn, 0 with bare hands
local function gloveTier(character: Model): number
	local gloves = character:FindFirstChild("Gloves")
	return gloves and gloves:GetAttribute("Tier") or 0
end

-- where a point of the model is on the part that moves its group; nil if nothing does
local function partAt(state: any, group: string?, at: { number }): (BasePart?, Vector3?)
	local motor = state.motors[group or "Body"]
	if not motor then
		return nil, nil
	end
	-- the model is written about its handle; the joint knows where its own pivot is on both
	local fromModel = motor.C1 * CFrame.new(-AttackPose.vector(state.pivots[group or "Body"]))
	return motor.Part1, (fromModel * CFrame.new(AttackPose.vector(at))).Position
end

-- The light that goes with a weapon: streaks behind a swing, what the swing sheds (`trail.sheds`), what
-- pours off a tool while it works (`work`), and what always drifts off it (`aura`).
local dress

-- the crystal and cosmic stages, round the weapon or round each glove
local function dressIdle(state: any)
	local data, tier, id = state.data, state.tier, state.info.id
	state.idles = {}
	if tier < StageIdle.Crystal then
		return
	end
	local parts = {}
	local worn = if data.bare then state.character:FindFirstChild("Gloves") else state.tool
	for _, part in if worn then worn:GetDescendants() else {} do
		if part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	if data.bare then
		for _, side in { "right", "left" } do
			local hand, down = state.rig:fist(side)
			if hand then
				table.insert(state.idles, StageIdle.new(id, tier, hand, CFrame.new(0, data.tip[2] - down, 0), data.swirl, if side == "right" then parts else {}))
			end
		end
		return
	end
	local swirl = StageIdle.swirl(id, tier, data)
	local on, at = partAt(state, swirl.on, swirl.at)
	if on and at then
		-- the part may be turned in the model; the rings are not
		local motor = state.motors[swirl.on or "Body"]
		table.insert(state.idles, StageIdle.new(id, tier, on, CFrame.new(at) * motor.C1.Rotation, swirl, parts))
	end
end

function dress(state: any)
	dressIdle(state)
	local data, spec, info = state.data, state.data.trail, state.info
	state.trails, state.loops = {}, {}
	local main, accent = WeaponGlow.of(info.id, state.tier)
	local function loop(name: string?, when: string, on: BasePart?, at: Vector3?)
		if name and on then
			local handle = Particles.attach(name, on, { at = at, color = main, accent = accent, white = WeaponGlow.glint(state.tier), tier = state.tier + 1, amount = if Particles.phone() then 0.5 else 1 })
			handle.rate(0)
			table.insert(state.loops, { handle = handle, when = when, side = state.side })
		end
	end
	local function all(on: BasePart?, at: Vector3?)
		loop(spec and spec.sheds, "streak", on, at)
		loop(data.work, "work", on, at)
		if not Particles.phone() then
			loop(data.aura, "always", on, at)
		end
	end
	if data.bare then
		for _, side in { "right", "left" } do
			local hand, down = state.rig:fist(side)
			if hand then
				state.side = side
				ribbon(state, hand, Vector3.new(spec.a[1], spec.a[2] - down, spec.a[3]), Vector3.new(spec.b[1], spec.b[2] - down, spec.b[3]))
				all(hand, Vector3.new(0, data.tip[2] - down, 0))
			end
		end
		state.side = nil
		return
	end
	if spec then
		local on, from = partAt(state, spec.on, spec.a)
		local _, to = partAt(state, spec.on, spec.b)
		if on and from and to then
			ribbon(state, on, from, to)
		end
	end
	if data.tip and (data.aura or data.work or (spec and spec.sheds)) then
		all(partAt(state, data.tipOn, data.tip))
	end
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
		tier = if tool then tool:GetAttribute("Tier") or 0 else gloveTier(character),
		pose = data.carry, weight = 0, carry = 0, turn = 0, next = 0, step = CFrame.identity, time = 0, twirl = 0, still = 0,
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
	dress(state)
	state.chain = data.chain and Chain.new(data)
	return state
end

local function drop(state: any)
	state.rig:apply({}, 0, 0, 0)
	state.rig:loosen(false)
	for group in state.hidden do
		Attack.hide(state.character, group, 0)
	end
	for _, one in state.trails do
		one.first:Destroy()
		one.second:Destroy()
		one.trail:Destroy()
	end
	for _, one in state.loops do
		one.handle:stop()
	end
	for _, one in state.idles do
		one:destroy()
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
		or (info.bare and state.tier ~= gloveTier(character))) then
		drop(state)
		state = nil
	end
	if not state and info then
		state = newState(character, tool, info)
		states[character] = state
	end
	return state
end

-- how the weapon is turned in the hand; `twirl` is round its own handle
local function held(state: any, pose: any): CFrame
	return AttackPose.turn(pose.tool) * CFrame.Angles(0, state.twirl, 0)
end

-- the model's own space, seen from the root part
local function modelFrame(state: any, turns: any, pose: any): (CFrame, CFrame)
	local chest, handle = state.rig:solve(turns)
	local grip = CFrame.new(0, state.data.grip, 0)
	return chest, handle * grip * held(state, pose) * grip:Inverse()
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
	local main, accent = WeaponGlow.of(state.info.id, state.tier)
	Ghost.leave(state.character, main)
	Particles.play("blink", (state.rig.root.CFrame * state.step).Position, { color = main, accent = accent, white = WeaponGlow.glint(state.tier), tier = state.tier + 1 })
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

-- A weapon is never quite still in the hand: it rides on the breath, and now and then the player
-- shows it off: a turn of the handle, a rev of the motor, or a heft.
local REST, SHOW = 5, 0.7 -- seconds of standing still before the first, and how long one takes
local function fidget(state: any, pose: any, dt: number, busy: boolean): any
	local data = state.data
	if data.bare or Anim.reduced() then
		return pose
	end
	state.still = if busy or walking(state) then 0 else state.still + dt
	local along = if state.still > REST then (state.still - REST) % (REST + SHOW) / SHOW else 1
	state.revs = data.spins ~= nil and along < 1
	state.twirl = if data.twirls and along < 1 then AttackPose.Ease.smooth(along) * math.pi * 2 else 0
	if busy then
		return pose
	end
	local t, ease = os.clock() * 2, math.min(1, state.still * 2)
	local heft = if along < 1 then math.sin(along * math.pi) else 0
	local out = table.clone(pose)
	local arm, tool = pose.right or { 0, 0, 0 }, pose.tool or { 0, 0, 0 }
	out.right = { arm[1] + (math.sin(t) * 2.4 + heft * 9) * ease, arm[2], arm[3] + math.sin(t * 0.5) * 1.2 * ease }
	out.tool = { tool[1] + math.sin(t + 0.8) * 3 * ease, tool[2], tool[3] + math.cos(t * 0.5) * 2 * ease }
	return out
end

local function update(state: any, dt: number)
	if state.own then
		dt *= SlowMo.body() -- the last swing is seen slowly too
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
	pose = fidget(state, pose, dt, posing or state.weight > 0)
	local away = data.thrown == true and next(state.hidden) ~= nil
	for _, one in state.idles do
		one:step(dt, state.weight, Anim.reduced(), away)
	end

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
	for name, rate in if state.calm then {} else data.idle or {} do
		local spun = state.spin[name] + AttackPose.vector(rate) * dt
		state.spin[name] = Vector3.new(spun.X % 360, spun.Y % 360, spun.Z % 360)
	end
	for name, rate in data.spins or {} do
		state.spinSpeed[name] = approach(state.spinSpeed[name], if working or state.revs then 1 else 0, dt / (if working then 0.1 elseif state.revs then 0.3 else 0.7))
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
		leftWeight = if data.brace then state.weight else 1
	end
	if state.own then
		rig:loosen(state.step.Position.Magnitude > 1)
	end
	rig:apply(turns, state.weight, carry, if data.carry.left or (data.off and not data.brace) then math.max(leftWeight, state.carry) else leftWeight)

	local motors = state.motors
	if motors.Body then
		motors.Body.Transform = held(state, pose)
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
	local hand = state.strike and state.strike.hand
	for _, one in state.trails do
		one.trail.Enabled = streaking and not (one.halo and Particles.low()) and (not one.side or hand == one.side or hand == "both")
	end
	for _, one in state.loops do
		local on = one.when == "always" or (one.when == "work" and working) or (one.when == "streak" and streaking)
		one.handle.rate(if on and (one.when == "always" or not one.side or hand == one.side or hand == "both") then 1 else 0)
	end
end

-- stops a swing where it is for a moment, for the blow that finishes a toy
function Attack.hold(character: Model?, seconds: number)
	local state = character and states[character]
	if state and state.move and state.struck and not state.calm then
		state.frozen = math.max(state.frozen, math.min(HOLD, seconds))
	end
end

function Attack.glow(character: Model?, id: string): (Color3, Color3, number)
	local state = character and states[character]
	local tier = if state and state.info.id == id then state.tier else 0
	local main, accent = WeaponGlow.of(id, tier)
	return main, accent, tier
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
			part:SetAttribute("Away", if seconds > 0 then true else nil) -- client/CombatCam fades it too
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
		local state = if character and character.Parent then current(character) else nil
		if state then
			if (state.rig.root.Position - eye).Magnitude <= C.See and workers[character :: Model] ~= "unseen" then
				state.away = false
				update(state, dt)
			elseif not state.away then
				state.away = true
				state.rig:apply({}, 0, 0, 0)
				state.rig:loosen(false)
				for _, one in state.trails do
					one.trail.Enabled = false
				end
				for _, one in state.loops do
					one.handle.rate(0)
				end
				for _, one in state.idles do
					one:show(false)
				end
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
