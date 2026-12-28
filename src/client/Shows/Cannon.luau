-- Another player's go at the Toy Cannon, for whoever stands beside it. See Shows/Claw for what `s` is. The balls fly by
-- the shared rules, so they hit here what they hit on the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Cannon"))
local Config = require(Shared:WaitForChild("Config"))
local DiceKinds = require(Shared:WaitForChild("DiceKinds"))
local Drift = require(Shared:WaitForChild("Drift"))
local Economy = require(Shared:WaitForChild("Economy"))

local Client = script.Parent.Parent
local CannonRig = require(Client.CannonRig)
local Motion = require(Client.Motion)
local Pace = require(Client.Pace)

local K = Config.Cannon

local Show = { finishes = true }

function Show.new(s: any)
	s.g = { origin = s.origin, rig = CannonRig.new(s.machine, s.origin), parts = {}, frames = {}, count = 0, yaw = 0, kick = 0, power = 0 }
	s.toys:put(s.record.toys, s.record.tier)
	s.ball = CannonRig.ball(s.folder, s.color)
	s.hit, s.frame, s.gone = 0, 0, {}
	s.rules = Economy
end

local function roll(s: any, r: any, now: number)
	local cards = r.roll.cards
	while s.hit < #cards and now >= r.roll.hits[s.hit + 1] do
		s.hit += 1
		local card = cards[s.hit]
		if now - r.roll.hits[s.hit] < 0.5 then
			local kind = DiceKinds.roll(card.id)
			s.g.kick = 0.5
			s.sound("arrow_push", 1.2)
			if Drift.rank(card) > 0 and kind then
				s.say(`{string.upper(kind.name)}!`)
			end
		end
		if s.hit == #cards then
			s.rules = Rules.rules(Economy, cards, r.roll.hits[#cards] - r.start)
			s.toys:put(r.roll.toys)
		end
	end
end

local function fire(s: any, r: any, now: number)
	local shot = r.shot
	s.fired, s.firedAt = shot, r.start + shot.at
	s.flight = Rules.fly(s.rules, r.roll.toys, shot, r.roll.winds[shot.ball])
	s.g.yaw, s.g.held, s.rung, s.bumped = shot.yaw, nil, false, false
	if now - s.firedAt < s.flight.seconds + 0.3 then
		-- it comes in a little late: from its start all the same, or the shot is not seen
		s.firedAt = now
		s.g.kick = 1
		s.ball.part.Transparency, s.ball.trail.Enabled = 0, true
		s.sound("cannon_fire", 1.15 - shot.power * 0.3)
		if s.g.tip then
			s.sparks("muzzle", s.origin * s.g.tip, { scale = 0.7 })
		end
	else
		s.flight = nil
	end
end

local function fly(s: any, now: number)
	local g, flight = s.g, s.flight
	local t = now - s.firedAt
	local at = CannonRig.place(Rules.along(flight, t))
	at += (g.tip - CannonRig.place(Rules.Muzzle)) * math.max(0, 1 - t / 0.25)
	s.ball.part.CFrame = s.origin * CFrame.new(at)
	if flight.ring and t >= flight.ring and not s.rung then
		s.rung = true
		s.sound("arrow_gold", 1.2)
		s.sparks("push_gold", s.origin * at, { scale = 0.9 })
	end
	if flight.bump and t >= flight.bump and not s.bumped then
		s.bumped = true
		s.sound("cannon_bonk")
	end
	if t >= flight.seconds then
		s.flight = nil
		s.ball.part.Transparency, s.ball.trail.Enabled = 1, false
		s.sparks(if flight.hit then "drop" else "poof", s.origin * at, { color = s.color, scale = 0.7 })
		s.sound(if flight.hit then "claw_prize" else "claw_touch")
	end
end

-- off its shelf in an arc, through the trapdoor
local function take(s: any, r: any, now: number): boolean
	local g, taken = s.g, r.take
	local list = { taken.index }
	if taken.second then
		table.insert(list, Rules.beside(s.rules, s.toys.want, taken.index, taken.seconds))
	end
	if not s.taking then
		s.taking = { at = if now - r.start - taken.seconds > 4 then now - K.Open - K.Dive else now, from = {} }
		for i, index in list do
			s.taking.from[i] = s.origin:PointToObjectSpace(s.toys:model(index).cframe.Position)
			s.gone[index] = true
		end
		s.won = list
	end
	local t = now - s.taking.at
	local over = Vector3.new(0, K.Deck + 1.3, K.Hatch.z)
	local f = math.min(1, t / K.Open)
	local late = math.max(0, t - K.Open)
	CannonRig.doors(g, Motion.into(math.clamp(f * 2 - 1, 0, 1)))
	for i, index in list do
		local from = s.taking.from[i]
		local top = math.max(from.Y, over.Y) + 2.6
		local at = from:Lerp(over + Vector3.new(0, (i - 1) * 1.7, 0), Motion.smooth(f))
		at += Vector3.new(0, 4 * (top - (from.Y + over.Y) / 2) * f * (1 - f) - 4 * late - 26 * late * late, 0)
		s.toys:model(index):move(s.origin * CFrame.new(at) * CFrame.Angles(f * math.pi * 2 + late, f * 4, 0))
	end
	return t >= K.Open + K.Dive
end

function Show.step(s: any, dt: number, now: number): boolean
	local g, r = s.g, s.record
	local done = false
	if r.roll then
		roll(s, r, if r.shot or r.take then math.huge else now)
	end
	if r.shot and r.shot ~= s.fired then
		fire(s, r, now)
	end
	if not s.fired or not s.flight then
		if r.yaw then
			g.yaw = Motion.lerp(g.yaw, Rules.aim(Economy, r.yaw), Motion.follow(10, dt))
		end
		if r.held and not g.held then
			g.held = now
		elseif not r.held then
			g.held = nil
		end
		g.power = if g.held then Rules.power(s.rules, now - g.held) else 0
	end
	g.kick *= math.exp(-9 * dt)
	CannonRig.barrel(g)
	CannonRig.sweepers(g, now - r.start)
	CannonRig.moveAll(g)
	if s.flight then
		fly(s, now)
	elseif r.take then
		done = take(s, r, now)
	end
	-- there are many toys: they move every second frame, and every fourth on a slow device
	s.frame += 1
	if s.frame % (if Pace.light() then 4 else 2) == 0 then
		s.toys:slide(now - r.start, s.rules, s.gone)
	end
	return done
end

function Show.take(s: any)
	for _, index in s.won or {} do
		s.toys:take(index)
	end
	s.ball.part.Transparency, s.ball.trail.Enabled = 1, false
end

function Show.mouth(s: any): Vector3
	return s.origin * Vector3.new(0, K.Deck - 1, 6.6)
end

function Show.rest(s: any)
	CannonRig.rest(s.g)
end

return Show
