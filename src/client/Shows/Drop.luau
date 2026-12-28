-- Another player's go at Toy Drop, for whoever stands beside it. See Shows/Claw for what `s` is.
-- The capsule falls here as it falls for them: their screen says when it starts and each push (client/Peek), and
-- `land` brings the way it really went. Without word of the start it falls once it has landed over there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DiceKinds = require(Shared:WaitForChild("DiceKinds"))
local Drift = require(Shared:WaitForChild("Drift"))
local Rules = require(Shared:WaitForChild("Drop"))
local Economy = require(Shared:WaitForChild("Economy"))

local Client = script.Parent.Parent
local DropRig = require(Client.DropRig)
local Motion = require(Client.Motion)

local K = Config.Drop

local BEHIND = 0.25 -- seconds this fall runs after theirs, so that a push is known before its peg

local Show = { finishes = true }

function Show.new(s: any)
	local r = s.record
	s.g = { origin = s.origin, machine = s.machine, rig = DropRig.new(s.machine, s.origin), chuteParts = {}, chuteFrames = {}, chuteX = 0 }
	s.painted = {}
	s.hit = 0
	s.toys:put(r.toys, r.tier)
	DropRig.gild(s.machine, r.lit, s.painted)
	s.g.ball = DropRig.capsule(s.folder, s.color, DropRig.Gold)
end

local function playCards(s: any, fall: any, now: number)
	local cards = fall.rolls.cards
	while s.hit < #cards and now >= fall.hits[s.hit + 1] do
		s.hit += 1
		local card = cards[s.hit]
		if card.pegs then
			local fresh = {}
			for _, peg in card.pegs do
				fresh[peg] = true
			end
			DropRig.gild(s.machine, fresh, s.painted)
		end
		if now - fall.hits[s.hit] < 0.5 then
			local kind = DiceKinds.roll(card.id)
			local rare = Drift.rank(card) > 0 and kind ~= nil
			s.sparks(if rare then "push_gold" else "push", s.origin * Vector3.new(s.g.chuteX, K.Mouth, K.Deep), { scale = 0.7 })
			s.sound(if rare then "beat_perfect" else "arrow_push")
			if rare then
				s.say(`{string.upper(kind.name)}!`)
			end
		end
		if s.hit == #cards then
			s.toys:put(fall.toys) -- moved, dressed or turned by the dice: as they are when the capsule comes
		end
	end
end

function Show.step(s: any, _: number, now: number): boolean
	local g, r = s.g, s.record
	local fall = r.fall
	if not fall then
		DropRig.chute(g, Rules.chute(Economy, now - r.start))
		DropRig.ball(g, g.chuteX, K.Mouth, 0)
		return false
	end
	if g.stopped ~= fall then
		g.stopped = fall
		DropRig.chute(g, fall.column)
		s.sound("claw_motor")
	end
	local live = r.falling
	if not r.land and not live then
		playCards(s, fall, now)
		local ready = s.hit == #fall.rolls.cards
		DropRig.ball(g, g.chuteX + (if ready then math.sin(now * 40) * 0.03 else 0), K.Mouth, 0)
		return false
	end
	playCards(s, fall, math.huge)
	if not s.fell then
		-- one who walks up after it all sees the end of it
		local since = now - (if live then live.at + BEHIND else r.land.at)
		s.fell = if live then math.clamp(since, -BEHIND, DropRig.Lands) elseif since > DropRig.Lands + 1 then DropRig.Lands else 0
		s.row, s.at = 1, now
	end
	-- down over there already: this one hurries
	s.fell += (now - s.at) * (if r.over then 2 elseif r.land then 1.4 else 1)
	s.at = now
	local t = math.max(0, s.fell)
	if live ~= s.pushed then
		s.pushed = live
		s.path = Rules.path(Economy, fall.column, fall.lean, fall.rolls, live.nudges)
	end
	if not r.land then
		t = math.min(t, DropRig.Lands - 0.01) -- what it lands on is theirs to say
	end
	local path = if r.land then r.land.path else s.path
	while s.row <= Rules.Rows and t >= DropRig.bounceAt(s.row) do
		local peg = Rules.peg(s.row, path[s.row])
		if t - DropRig.bounceAt(s.row) < 0.3 then
			local part = g.rig.pegs[peg]
			if part and s.painted[part] then
				s.sound("arrow_gold", 1 + s.row * 0.06)
				s.sparks("push_gold", part.Position, { scale = 0.5 })
			else
				s.sound("drop_peg", 1.1 + s.row * 0.09)
			end
		end
		s.row += 1
	end
	local cup = Rules.cupAt(path[#path])
	local toy = s.toys:model(cup)
	if t < DropRig.Lands then
		g.ball.trail.Enabled = true
		local x, y = DropRig.along(path, s.row, t, g.chuteX, K.Floor + toy.height + 0.3)
		DropRig.ball(g, x, y, t * 5)
		return false
	end
	-- the capsule bursts, the floor opens, the toy falls through
	t -= DropRig.Lands
	g.ball.model.Parent = nil
	s.once("burst", t, 0, function()
		s.sound("claw_prize", 1.3)
		s.sparks("drop", s.toys:at(cup).Position + Vector3.new(0, toy.height, 0), { color = s.color, tier = r.tier })
	end)
	local late = math.max(0, t - K.Open)
	for i, one in { cup, if r.land.second then Rules.beside(cup) else nil } do
		DropRig.doors(g, one, Motion.into(math.clamp(t / K.Open * 1.6 - 0.6, 0, 1)))
		local hop = if i == 1 and t < K.Open then 0.45 * math.sin(t / K.Open * math.pi) else 0
		s.toys:model(one):move(s.toys:at(one) * CFrame.new(0, hop - 32 * late * late, 0) * CFrame.Angles(late * 0.8, late * 2, 0))
	end
	return t >= K.Open + K.Dive
end

function Show.take(s: any)
	local land = s.record.land
	if land then
		local cup = Rules.cupAt(land.path[#land.path])
		s.toys:take(cup)
		if land.second then
			s.toys:take(Rules.beside(cup))
		end
	end
	s.g.ball.model.Parent = nil
end

function Show.mouth(s: any): Vector3
	return s.origin * Vector3.new(0, 3, 4.6)
end

function Show.rest(s: any)
	DropRig.unpaint(s.painted)
	DropRig.rest(s.g)
end

return Show
