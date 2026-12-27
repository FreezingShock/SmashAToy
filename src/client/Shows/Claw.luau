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

local Client = script.Parent.Parent
local ClawRig = require(Client.ClawRig)
local Motion = require(Client.Motion)
local ToyModel = require(Client.ToyModel)

local K = Config.Claw
local STRAIN, HANG, FALL = 0.16, 0.32, 0.56 -- seconds: the prongs take the weight, over the hole, down it

local Show = {}

function Show.new(s: any)
	s.g = { origin = s.origin, rig = ClawRig.new(s.machine, s.origin), goX = 0, goZ = 0, x = K.Hole.x, z = K.Hole.z, lower = K.AimLower, prong = ClawRig.Open,
		lastX = K.Hole.x, lastZ = K.Hole.z, lastVx = 0, lastVz = 0, ax = 0, az = 0, sx = 0, sz = 0, stick = Vector2.zero, pressed = 0, sag = 0, tipX = 0, tipZ = 0, phase = "aim" }
	s.toys:put(s.record.toys, s.record.tier)
	s.hit = 0
	local drift = s.record.drift
	if drift then
		s.g.x, s.g.z = drift.x, drift.z -- it is over its toy already
		s.g.lastX, s.g.lastZ = drift.x, drift.z
	end
end

local function height(toy: any): number
	return ClawRules.shape(K, ToyModel.data(toy.id), toy.size).height
end

-- the dice that have hit by now
local function cards(s: any, drift: any, now: number): any
	local count = 0
	for i, at in drift.hits do
		count = if now >= at then i else count
	end
	local state = Drift.play(K, Economy, drift.cards, count, drift.x, drift.z, s.record.toys)
	while s.hit < count do
		s.hit += 1
		local card = drift.cards[s.hit]
		if now - drift.hits[s.hit] < 0.5 then
			local kind = DiceKinds.roll(card.id)
			local rare = Drift.rank(card) > 0 and kind ~= nil
			s.sparks(if rare then "push_gold" else "push", ClawRig.hub(s.g).Position, { scale = if rare then 1.3 else 0.8 })
			s.sound(if rare then "beat_perfect" else "arrow_push")
			if rare then
				s.say(`{string.upper(kind.name)}!`)
			end
		end
	end
	s.toys:put(state.toys)
	return state
end

local function stick(g: any, x: number, z: number, dt: number)
	local way = Vector2.new(math.clamp(x - g.x, -1, 1), math.clamp(z - g.z, -1, 1))
	g.stick = g.stick:Lerp(way, Motion.follow(12, dt))
end

-- down, the bite, up, over to the hole and in. True once the toy has gone down it
local function grab(s: any, dt: number, now: number): boolean
	local g, held = s.g, s.record.grab
	local t = now - held.at
	if not s.from then
		if s.record.drift then
			cards(s, s.record.drift, math.huge)
		end
		s.from = { x = g.x, z = g.z, lower = g.lower }
		s.touch = ClawRules.reach(K, height(s.toys.want[held.index]))
		g.phase = "drop"
	end
	local from = s.from
	g.pressed = if t < 0.25 then 1 else 0
	g.stick = g.stick:Lerp(Vector2.zero, Motion.follow(12, dt))
	if t < K.DropTime then
		s.once("lower", t, 0, function()
			s.sound("claw_lower")
		end)
		local f = t / K.DropTime
		local slide = Motion.smooth(math.min(1, f * 1.6))
		g.x, g.z = Motion.lerp(from.x, held.x, slide), Motion.lerp(from.z, held.z, slide)
		g.lower = Motion.lerp(from.lower, s.touch, Motion.into(f))
		return false
	end
	t -= K.DropTime
	if not s.bitten then
		s.bitten = true
		g.x, g.z, g.lower = held.x, held.z, s.touch
		local into, toy = held.into, s.toys.want[held.index]
		if into then
			-- the rare rolls turn it into something else right under the claw
			toy = table.clone(toy)
			toy.id, toy.trait, toy.size, toy.rarity = into.id, into.trait, into.size, into.tier
			local want = table.clone(s.toys.want)
			want[held.index] = toy
			s.toys:put(want)
			s.touch = ClawRules.reach(K, height(toy))
			g.lower = s.touch
		end
		local model = s.toys:model(held.index)
		s.once("bite", t, 0, function()
			s.sound("claw_touch")
			s.sparks("grab", model.cframe.Position, { color = s.color, tier = s.record.tier })
		end)
		g.held = { toy = model, offset = ClawRig.hub(g):ToObjectSpace(model.cframe) }
		g.tipX, g.tipZ, g.sag = (toy.z - g.z) * 0.2, -(toy.x - g.x) * 0.2, 0
		local second = held.second and s.toys:model(held.second)
		if second then
			g.second = { toy = second, offset = ClawRig.hub(g):ToObjectSpace(second.cframe) }
		end
		g.phase = "carry"
	end
	if t < K.Bite + STRAIN then
		g.prong = Motion.lerp(ClawRig.Open, ClawRig.Shut, Motion.back(math.min(1, t / K.Bite)))
		return false
	end
	t -= K.Bite + STRAIN
	s.once("lift", t, 0, function()
		s.sound("claw_grab")
	end)
	g.prong = ClawRig.Shut
	local lift = math.min(1, t / K.LiftTime)
	g.lower = Motion.lerp(s.touch, K.CarryLower, Motion.back(lift))
	g.sag = Motion.back(math.min(1, lift * 1.6))
	t -= K.LiftTime
	if t < 0 then
		return false
	end
	local far = math.sqrt((K.Hole.x - held.x) ^ 2 + (K.Hole.z - held.z) ^ 2)
	local trip = math.max(0.45, far * 1.35 / K.CarrySpeed)
	local f = Motion.smooth(math.min(1, t / trip))
	g.x, g.z = Motion.lerp(held.x, K.Hole.x, f), Motion.lerp(held.z, K.Hole.z, f)
	t -= trip + HANG
	if t < 0 then
		return false
	end
	-- let go: down the hole
	s.once("open", t, 0, function()
		s.sound("claw_open")
	end)
	g.prong = Motion.lerp(ClawRig.Shut, ClawRig.Open, math.min(1, t / 0.14))
	if not s.falling then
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
	local done = false
	if r.grab then
		done = grab(s, dt, now)
	elseif r.drift then
		local state = cards(s, r.drift, now)
		stick(g, state.x, state.z, dt)
		ClawRig.glide(g, state.x, state.z, dt)
	else
		-- picking: the claw hangs over the toy they look at
		local toy = r.toys[r.aim or ClawRules.favorite(r.toys)]
		if now - r.start > Config.Insert.Time then
			stick(g, toy.x, toy.z, dt)
			ClawRig.glide(g, toy.x, toy.z, dt)
		end
	end
	ClawRig.swing(g, dt)
	ClawRig.pose(g)
	return done
end

-- the toys that were won leave the machine
function Show.take(s: any)
	local grabbed = s.record.grab
	s.g.held, s.g.second = nil, nil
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
	ClawRig.rest(s.g)
end

return Show
