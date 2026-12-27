-- The Toy Cannon's server side: the toys in the rows, the fuse, the dice, the wind of every ball, and the win. The
-- client says where it aimed, how long it held and when it let go; both sides fly that ball by the same
-- rules (shared/Cannon), so the client can show it at once and the server decides what it hit.
--
-- A round is kept in `session.game`, like a claw round, so everything that waits for the claw waits for
-- this too. The messages it sends: "cannonToys", "cannonAim", "cannonRolls", then the claw's own "result".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Cannon = require(Shared.Cannon)
local Drift = require(Shared.Drift)
local Pool = require(Shared.Pool)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Rarity = require(Shared.Rarity)
local Rules = require(Shared.Rules)
local Traits = require(Shared.Traits)
local Server = script.Parent
local Checkout = require(Server.Checkout)
local ClawGame = require(Server.ClawGame)
local Spectate = require(Server.Spectate)
local World = require(Server.World)

local K = Config.Cannon

export type Host = {
	toysByTier: { { any } },
	toys: { [string]: any },
	send: (Player, string, any?) -> (),
	toast: (Player, string, string?, { [string]: any }?) -> (),
	near: (Player, Vector3, number) -> boolean,
	alive: (any) -> boolean,
}

local CannonGame = {}

local host: Host

function CannonGame.init(given: Host)
	host = given
end

local function sendToys(session: any)
	local range = session.range
	host.send(session.player, "cannonToys", {
		tier = range and range.tier,
		stage = session.data.cannonStage,
		toys = if range then range.toys else {},
		room = session.plot.model.Name,
		origin = session.plot.cannon:GetAttribute("Origin"),
	})
	Spectate.stock(session, "cannon", range and range.toys, range and range.tier)
end

-- toys for the machine's level: golden ones when its wins towards them are there
local function deal(session: any)
	local data = session.data
	local tier, stage = data.cannonTier, data.cannonStage
	local golden = Pool.golden(Economy, data.dry.cannon or 0)
	local picks = Pool.picks(Economy, ClawGame.pools(), ClawGame.odds(session, tier, stage, golden), data.won, tier, Cannon.places(Economy), math.random, golden)
	session.range = { tier = tier, stage = stage, golden = golden, toys = Cannon.fill(Economy, picks, tier, math.random, Checkout.perk(session, "luck")) }
end

-- dresses the machine for its rarity and stage and shows its toys, dealing new ones when the rarity changed
function CannonGame.stock(session: any)
	local data = session.data
	if not Cannon.built(data) then
		session.range = nil
		World.skinCannon(session.plot, Rarity.Order[Cannon.First], 1) -- what its button builds; hidden until then (client/Unbuilt)
	else
		if not session.range or session.range.tier ~= data.cannonTier or session.range.stage ~= data.cannonStage then
			deal(session)
		end
		World.skinCannon(session.plot, Rarity.Order[data.cannonTier], data.cannonStage)
	end
	sendToys(session)
end

-- the player's dice, and the round's rules and toys once they have hit. `at` is when, in seconds of the round
local function throw(session: any, at: (cards: { Drift.Card }) -> number): any
	local toys, luck = session.range.toys, Checkout.perk(session, "luck")
	local set, cards = ClawGame.throw(session, "cannon", #toys)
	return { set = set, cards = cards, rules = Cannon.rules(Economy, cards, at(cards)),
		toys = ClawGame.turn(set, cards, Cannon.deal(toys, cards), function(toy, trait)
			if trait then
				return Cannon.chanceOf(Economy, toy.row, Traits.get(trait) :: Traits.Trait, luck)
			end
			local plain = 1
			for _, other in Traits.List do
				plain -= Cannon.chanceOf(Economy, toy.row, other, luck)
			end
			return plain
		end) }
end

local function prizeOf(session: any, rolled: any, toy: Cannon.Toy, ringed: boolean): any
	local range = session.range
	return { toy = host.toys[toy.id], trait = toy.trait, size = toy.size, tier = toy.rarity or 1, gradeMult = 1,
		gold = Cannon.gold(Economy, ringed) * Drift.value(Economy, rolled.cards, nil, toy.was or toy.rarity),
		bonus = Pool.pay(Economy, range.tier, range.stage), chance = toy.chance }
end

-- `index` is the toy's place in the round's list, `seconds` when it was won
local function award(session: any, toy: Cannon.Toy, index: number, seconds: number, more: { [string]: any })
	local round, data = session.game, session.data
	local rolled = round.rolled
	data.cannons += 1
	session.game = nil
	Spectate.add(session, { take = { index = index, seconds = seconds, second = Drift.twin(rolled.cards) } })
	local range, rarity = session.range, toy.was or toy.rarity or 1
	data.dry.cannon = if range.golden then 0 else Pool.dry(Economy, data.dry.cannon or 0, rarity, range.tier)
	more.golden = range.golden
	local won = prizeOf(session, rolled, toy, round.ringed)
	more.dice = won.gold / Cannon.gold(Economy, round.ringed) -- what the dice alone multiply its worth by
	ClawGame.award(session, won, more)
	ClawGame.shout(session, rolled.set, rolled.cards, won.toy, won.trait)
	if Drift.twin(rolled.cards) then
		ClawGame.alongside(session, rolled.toys[Cannon.beside(rolled.rules, rolled.toys, index, seconds)], won.bonus, "Twin Grab!")
	end
	deal(session)
	sendToys(session)
end

-- every ball gone, or the player's screen went quiet: a plain toy from the front row
local function console(session: any, seconds: number)
	local rolled = session.game.rolled
	local index, toy = Cannon.consolation(rolled.rules, rolled.toys, seconds)
	award(session, toy, index, seconds, { machine = "cannon", missed = true, ring = session.game.ringed })
end

-- the client fires by itself when a ball's time is up; this catches one that never does
local function watch(session: any)
	local round = session.game
	local deadline = round.deadline
	task.delay(round.deadline - Workspace:GetServerTimeNow() + Config.Claw.Latency, function()
		if host.alive(session) and session.game == round and round.deadline == deadline then
			if round.phase == "load" then
				CannonGame.roll(session)
			else
				console(session, deadline - round.start)
			end
		end
	end)
end

function CannonGame.play(session: any)
	local data = session.data
	if session.game or not session.range or not ClawGame.room(session) then
		return
	end
	if not host.near(session.player, (session.plot.prompts.cannon.Parent :: BasePart).Position, K.PlayRange) then
		return
	end
	if data.fuses < 1 then
		host.toast(session.player, "Smash nonstop for a fuse", "warn", { kind = "fuse" })
		return
	end
	data.fuses -= 1
	local now = Workspace:GetServerTimeNow()
	local round = { machine = "cannon", phase = "load", start = now, ready = now, deadline = now + Config.Insert.Time + K.Aim, ball = 1, ringed = false,
		fee = 0, ticket = false, fuse = true }
	session.game, session.dirty = round, true
	host.send(session.player, "cannonAim", { start = now, tier = session.range.tier, stage = data.cannonStage, toys = session.range.toys,
		dice = Rules.diceSet(data) })
	Spectate.begin(session, "cannon", { start = now, tier = session.range.tier, toys = Spectate.plains(session.range.toys), item = "fuse" })
	watch(session)
end

-- The player's screen is open and the fuse is in: their dice roll. From here on the fuse is spent.
function CannonGame.roll(session: any)
	local round = session.game
	if not round or round.machine ~= "cannon" or round.phase ~= "load" then
		return
	end
	round.phase = "cannon"
	local now = Workspace:GetServerTimeNow()
	local hits
	local rolled = throw(session, function(cards)
		hits = Drift.hits(Config.Claw, cards, now)
		return hits[#hits] - round.start
	end)
	round.rolled = rolled
	rolled.winds = Cannon.winds(rolled.rules, math.random)
	-- the first ball may be fired as soon as the player skips them
	round.deadline = hits[#hits] + Drift.show(Config.Claw, rolled.cards[#rolled.cards]) + Config.Claw.Drift.Settle + K.Aim
	host.send(session.player, "cannonRolls", { cards = rolled.cards, hits = hits, winds = rolled.winds, toys = rolled.toys, deadline = round.deadline })
	Spectate.add(session, { roll = { cards = rolled.cards, hits = hits, winds = rolled.winds, toys = Spectate.plains(rolled.toys) } })
	watch(session)
end

-- the player leaves or dies with the dice on the table: a toy from the front row, as after three misses
function CannonGame.give(session: any)
	console(session, Workspace:GetServerTimeNow() - session.game.start)
end

-- a ball left the barrel at `time`, after `held` seconds of charging
function CannonGame.fire(session: any, time: number, yaw: any, held: any)
	local round = session.game
	if not round or round.machine ~= "cannon" or round.phase ~= "cannon" or time < round.ready or type(held) ~= "number" or held ~= held then
		return
	end
	local rolled = round.rolled
	local rules = rolled.rules
	local shot = { yaw = Cannon.aim(rules, yaw), power = Cannon.power(rules, math.clamp(held, 0, K.Aim * 2)), at = time - round.start }
	local flight = Cannon.fly(rules, rolled.toys, shot, rolled.winds[round.ball])
	Spectate.add(session, { shot = { yaw = shot.yaw, power = shot.power, at = shot.at, ball = round.ball } })
	round.ringed = round.ringed or flight.ring ~= nil
	if flight.hit then
		local toy = rolled.toys[flight.hit]
		award(session, toy, flight.hit, shot.at + flight.seconds, { machine = "cannon", ring = round.ringed, row = toy.row })
	elseif round.ball >= rules.Cannon.balls then
		console(session, shot.at + flight.seconds)
	else
		round.ball += 1
		round.ready = time + K.Skip -- the player may skip the rest of the flight
		round.deadline = time + flight.seconds + K.Between + K.Aim
		watch(session)
	end
end

-- A worker's go with one of the player's fuses (server/Crew). It hits something every time, more often
-- in the front rows. The player's dice change the toys and what they are worth.
function CannonGame.auto(session: any): any
	local data, range = session.data, session.range
	if data.fuses < 1 or not range then
		return nil
	end
	data.fuses -= 1
	local rolled = throw(session, function()
		return 0
	end)
	local toys = rolled.toys
	local a, b = math.random(#toys), math.random(#toys)
	local index = if toys[a].row <= toys[b].row then a else b
	data.cannons += 1
	local won = ClawGame.crewWin(session, prizeOf(session, rolled, toys[index], false), rolled.set, rolled.cards,
		if Drift.twin(rolled.cards) then toys[Cannon.beside(rolled.rules, toys, index, 0)] else nil)
	deal(session)
	sendToys(session)
	return won
end

-- the player's screen could not open the game, so the round never happened
function CannonGame.refuse(session: any)
	local round = session.game
	if round and round.machine == "cannon" and round.phase == "load" then
		ClawGame.cancel(session)
		host.toast(session.player, "Still loading. Fuse returned", "warn", { kind = "fuse" })
	end
end

return CannonGame
