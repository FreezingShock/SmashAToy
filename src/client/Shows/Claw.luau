-- Another player's go at the claw machine, as whoever stands beside it sees it. What happens when comes from the
-- record alone (server/Spectate), so somebody who walks up half way sees the same thing as the rest.
-- `s` is what client/Spectate gives every show: the record, the machine and its origin, the toys, and `sound`, `sparks`,
-- `say` and `once`, which leave out what is long past or too far away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClawRules = require(Shared:WaitForChild("Claw"))
local Config = require(Shared:WaitForChild("Config"))
local DiceKinds = require(Shared:WaitForChild("DiceKinds"))
local Drift = require(Shared:WaitForChild("Drift"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Client = script.Parent.Parent
local ClawHeld = require(Client.ClawHeld)
local ClawIdle = require(Client.ClawIdle)
local ClawRig = require(Client.ClawRig)
local Motion = require(Client.Motion)
local ToyModel = require(Client.ToyModel)

local K = Config.Claw
local CATCH_UP = 6 -- times as fast, once the player has pressed through it all
local STAMP, FALL = 1.1, 0.56 -- seconds: the finished toy is whirled round once and shown, and falls down the hole
local CHEER = 6 -- seconds the machine is happy about a win
local WHIRL = 0.7

local Show = {}

-- seconds from GRAB to each beat, as the player's own screen has them (client/ClawGame)
local pace = K.Chase
local STOPS = pace.Scatter + pace.Time
local SLAM = STOPS + pace.Hold
local LIFT = SLAM + pace.Slam

function Show.new(s: any)
	s.g = { origin = s.origin, rig = ClawRig.new(s.machine, s.origin), goX = 0, goZ = 0, x = K.Hole.x, z = K.Hole.z, lower = K.AimLower, prong = ClawRig.Open,
		lastX = K.Hole.x, lastZ = K.Hole.z, lastVx = 0, lastVz = 0, ax = 0, az = 0, sx = 0, sz = 0, stick = Vector2.zero, pressed = 0, sag = 0, tipX = 0, tipZ = 0, phase = "aim" }
	s.toys:put(s.record.toys, s.record.tier)
	s.hit = 0
	local drift = s.record.drift
	if drift then
		local toy = s.record.toys[drift.toy] -- it is over the picked toy already
		s.g.x, s.g.z, s.g.lastX, s.g.lastZ = toy.x, toy.z, toy.x, toy.z
	end
end

local function height(toy: any): number
	return ClawRules.shape(K, ToyModel.data(toy.id), toy.size).height
end

local function colorOf(s: any, toy: any): Color3
	local trim = Rarity.Info[Economy.toy(toy.rarity or s.record.tier).rarity].trim
	return Color3.fromRGB(trim[1], trim[2], trim[3])
end

local function follow(g: any, toy: any, dt: number)
	local way = Vector2.new(math.clamp(toy.x - g.x, -1, 1), math.clamp(toy.z - g.z, -1, 1))
	g.stick = g.stick:Lerp(way, Motion.follow(12, dt))
	ClawRig.glide(g, toy.x, toy.z, dt)
end

-- the light stands on toy `index`: a beam in the toy's color, and the toy hops
local function light(s: any, index: number?)
	if s.lit == index then
		return
	end
	if s.lit then
		s.toys:model(s.lit):move(s.toys:at(s.lit))
	end
	s.lit = index
	ClawIdle.gaze(s.machine, index and s.toys:at(index).Position)
	if not index then
		if s.beam then
			s.beam:Destroy()
			s.beam = nil
		end
		return
	end
	if not s.beam then
		local beam = Instance.new("Part")
		beam.Name, beam.Shape, beam.Material = "Spot", Enum.PartType.Cylinder, Enum.Material.Neon
		beam.Anchored, beam.CanCollide, beam.CanQuery, beam.CanTouch, beam.CastShadow = true, false, false, false, false
		beam.Size, beam.Transparency = Vector3.new(6, 2.3, 2.3), 0.8
		beam.Parent = s.folder
		s.beam = beam
	end
	s.beam.Color = colorOf(s, s.toys.want[index])
	s.beam.CFrame = CFrame.new(s.toys:at(index).Position + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
end

-- the light wanders from the picked toy to the one that is won, one neighbor at a time
local function chase(s: any, drift: any, t: number)
	local at, since, step = drift.toy, 0, 0
	for i, hop in ClawRules.hops(K) do
		if t >= pace.Scatter + hop then
			at, since, step = drift.path[i], pace.Scatter + hop, i
		end
	end
	light(s, at)
	s.once(`hop {step}`, t, since, function()
		s.sound("claw_over", 0.8 + step * 0.06)
	end)
	local f = math.min(1, (t - since) / 0.16)
	s.toys:model(at):move(s.toys:at(at) + Vector3.new(0, 0.45 * math.sin(f * math.pi), 0))
	s.once("stops", t, STOPS, function()
		s.sound("claw_lined")
		s.sparks("beat_good", s.toys:at(at).Position + Vector3.new(0, 1.5, 0), { color = colorOf(s, s.toys.want[at]), scale = 0.8 })
	end)
end

-- the toy in the claw after `count` dice: it changes the way its player sees it change
local function become(s: any, drift: any, count: number, color: Color3)
	local g = s.g
	local look = ClawHeld.after(drift.cards, count, s.record.toys, drift.lit, drift.into, s.record.tier)
	if g.held:turn(look, s.toys.folder, color) then
		local toy = table.clone(s.toys.want[drift.lit])
		toy.id, toy.trait, toy.size, toy.rarity = look.id, look.trait, look.size, look.rarity
		s.toys:became(drift.lit, toy, g.held.toy)
	end
end

local function hold(s: any, index: number, key: string)
	local model = s.toys:model(index)
	s.g[key] = { toy = model, offset = ClawRig.hub(s.g):ToObjectSpace(model.cframe) }
end

-- the claw comes down on the toy, takes it up, and the dice hit it. `t` is seconds since GRAB
local function take(s: any, drift: any, t: number)
	local g, toy = s.g, s.record.toys[drift.lit]
	light(s, nil)
	g.phase = "carry"
	local reach = ClawRules.reach(K, height(toy))
	s.once("lower", t, SLAM, function()
		s.sound("claw_lower")
	end)
	local down = pace.Slam * 0.62
	if t < SLAM + down then
		s.from = s.from or { x = g.x, z = g.z }
		local f = (t - SLAM) / down
		g.x, g.z = Motion.lerp(s.from.x, toy.x, f), Motion.lerp(s.from.z, toy.z, f)
		g.lower = Motion.lerp(K.AimLower, reach, Motion.into(f))
		return
	end
	if not g.held then
		g.x, g.z, g.lower = toy.x, toy.z, reach
		local model = s.toys:model(drift.lit)
		model:unbase()
		g.held = ClawHeld.new(g, model, { id = toy.id, trait = toy.trait, size = toy.size }, ClawRig.hub(g))
		s.once("bite", t, SLAM + down, function()
			s.sound("claw_touch")
			s.sparks("grab", s.toys:at(drift.lit).Position, { color = s.color, tier = s.record.tier })
		end)
	end
	g.prong = Motion.lerp(ClawRig.Open, ClawRig.Shut, Motion.back(math.min(1, (t - SLAM - down) / (pace.Slam - down))))
	local up = math.clamp((t - LIFT) / pace.Lift, 0, 1)
	g.lower = Motion.lerp(reach, K.CarryLower, Motion.back(up))
	if not s.up then
		g.held:settle(Motion.out(up))
		s.up = up >= 1
	end
	s.once("lift", t, LIFT, function()
		s.sound("claw_grab")
	end)
	for i = s.hit + 1, #drift.hits do
		if t < drift.hits[i] - drift.at then
			break
		end
		s.hit = i
		local card = drift.cards[i]
		local kind = DiceKinds.roll(card.id)
		local rare = Drift.rank(card) > 0 and kind ~= nil
		s.once(`die {i}`, t, drift.hits[i] - drift.at, function()
			g.sz += if i % 2 == 0 then 1 else -1
			s.sparks(if rare then "push_gold" else "push", ClawRig.hub(g).Position - Vector3.new(0, 1.4, 0), { scale = if rare then 1.3 else 0.8 })
			s.sound(if rare then "beat_perfect" else "arrow_push")
			if rare then
				s.say(`{string.upper(kind.name)}!`)
			end
		end)
		become(s, drift, i, if kind then Color3.fromRGB(table.unpack(DiceKinds.bright(kind))) else s.color)
	end
end

-- over to the hole, open, and down it. True once the toy is gone
local function drop(s: any, drift: any, t: number): boolean
	local g = s.g
	if s.record.grab.second and not g.second and not s.falling then
		hold(s, s.record.grab.second, "second")
	end
	if t < STAMP then
		s.once("whirl", t, 0, function()
			s.sound("reveal_step")
			ClawIdle.cheer(s.machine, CHEER)
			s.sparks("beat_good", ClawRig.hub(g).Position - Vector3.new(0, 1.4, 0), { color = colorOf(s, s.toys.want[drift.lit]), scale = 1.2 })
		end)
		g.twist = -math.pi * 2 * (1 - Motion.out(math.min(1, t / WHIRL)))
		return false
	end
	g.twist = 0
	t -= STAMP
	local toy = s.record.toys[drift.lit]
	local f = Motion.smooth(math.min(1, t / pace.Carry))
	g.x, g.z = Motion.lerp(toy.x, K.Hole.x, f), Motion.lerp(toy.z, K.Hole.z, f)
	t -= pace.Carry
	if t < 0 then
		return false
	end
	s.once("open", t, 0, function()
		s.sound("claw_open")
	end)
	g.prong = Motion.lerp(ClawRig.Shut, ClawRig.Open, math.min(1, t / 0.14))
	if not s.falling then
		if g.held then
			g.held:finish()
		end
		s.falling = {}
		for _, one in { g.held or false, g.second or false } :: { any } do
			if one then
				table.insert(s.falling, { toy = one.toy, from = ClawRig.hub(g) * one.offset })
			end
		end
		g.held, g.second = nil, nil
	end
	for i, one in s.falling do
		local late = math.max(0, t - (i - 1) * 0.09)
		one.toy:move(CFrame.new(0, -34 * late * late, 0) * one.from * CFrame.Angles(late * 0.9, late * 2.2, 0))
	end
	return t >= FALL
end

function Show.step(s: any, dt: number, now: number): boolean
	local g, r = s.g, s.record
	local drift = r.drift
	local done = false
	if drift then
		-- the beats run by the record's clock; a player who hurries is done sooner, and the show catches up
		local ends, real = drift.hits[#drift.hits] - drift.at, now - drift.at
		if r.grab and real < ends and (s.t or 0) < ends then
			s.t = math.min(ends, (s.t or real) + dt * CATCH_UP)
			s.freed = now
		else
			s.t = math.max(s.t or 0, real)
		end
		g.pressed = if s.t < 0.25 then 1 else 0
		if s.t < SLAM then
			chase(s, drift, s.t)
			follow(g, s.toys.want[s.lit], dt)
		else
			g.stick = g.stick:Lerp(Vector2.zero, Motion.follow(12, dt))
			take(s, drift, s.t)
			if r.grab and s.t >= ends then
				done = drop(s, drift, now - (s.freed or math.max(r.grab.at, drift.at + ends)))
			end
		end
	else
		-- picking: the claw hangs over the toy they look at
		local toy = r.toys[r.aim or ClawRules.favorite(Economy, r.toys, r.tier)]
		if now - r.start > Config.Insert.Time then
			follow(g, toy, dt)
		end
	end
	ClawRig.swing(g, dt)
	if g.held then
		g.held:step()
	end
	ClawRig.pose(g)
	return done
end

-- the toys that were won leave the machine
function Show.take(s: any)
	local grabbed = s.record.grab
	s.g.held, s.g.second = nil, nil
	light(s, nil)
	if grabbed then
		s.toys:take(grabbed.index)
		if grabbed.second then
			s.toys:take(grabbed.second)
		end
	end
end

function Show.mouth(s: any): Vector3
	return s.origin * Vector3.new(K.Hole.x, K.Floor - 1.4, 6.6)
end

function Show.rest(s: any)
	ClawIdle.gaze(s.machine, nil)
	ClawRig.rest(s.g)
end

return Show
