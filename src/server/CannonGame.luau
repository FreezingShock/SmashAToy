-- The Toy Cannon's server side: the toys in the rows, the fuse, the wind of every ball, and the win. The
-- client says where it aimed, how long it held and when it let go; both sides fly that ball by the same
-- rules (shared/Cannon), so the client can show it at once and the server decides what it hit.
--
-- A round is kept in `session.game`, like a claw round, so everything that waits for the claw waits for
-- this too. The messages it sends: "cannonToys", "cannonAim", then the claw's own "result".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Cannon = require(Shared.Cannon)
local Pool = require(Shared.Pool)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Rarity = require(Shared.Rarity)
local Server = script.Parent
local Checkout = require(Server.Checkout)
local ClawGame = require(Server.ClawGame)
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

local function award(session: any, toy: Cannon.Toy, more: { [string]: any })
	local round, data = session.game, session.data
	data.cannons += 1
	session.game = nil
	local range, rarity = session.range, toy.rarity or 1
	data.dry.cannon = if range.golden then 0 else Pool.dry(Economy, data.dry.cannon or 0, rarity, range.tier)
	more.golden = range.golden
	ClawGame.award(session, {
		toy = host.toys[toy.id],
		trait = toy.trait,
		size = toy.size,
		tier = rarity,
		gradeMult = 1,
		gold = Cannon.gold(Economy, round.ringed),
		bonus = Pool.pay(Economy, range.tier, range.stage),
		chance = toy.chance,
	}, more)
	deal(session)
	sendToys(session)
end

-- every ball gone, or the player's screen went quiet: a plain toy from the front row
local function console(session: any, seconds: number)
	local _, toy = Cannon.consolation(Economy, session.range.toys, seconds)
	award(session, toy, { machine = "cannon", missed = true, ring = session.game.ringed })
end

-- the client fires by itself when a ball's time is up; this catches one that never does
local function watch(session: any)
	local round = session.game
	local ball = round.ball
	task.delay(round.deadline - Workspace:GetServerTimeNow() + Config.Claw.Latency, function()
		if host.alive(session) and session.game == round and round.ball == ball then
			console(session, round.deadline - round.start)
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
		host.toast(session.player, "Start a frenzy for a fuse: smash without stopping.", "warn", { kind = "fuse" })
		return
	end
	data.fuses -= 1
	local now = Workspace:GetServerTimeNow()
	local round = { machine = "cannon", phase = "cannon", start = now, ready = now, deadline = now + Config.Insert.Time + K.Aim, ball = 1, ringed = false,
		winds = Cannon.winds(Economy, math.random), fee = 0, ticket = false, fuse = true }
	session.game, session.dirty = round, true
	host.send(session.player, "cannonAim", { start = now, tier = session.range.tier, stage = data.cannonStage, toys = session.range.toys, winds = round.winds })
	watch(session)
end

-- a ball left the barrel at `time`, after `held` seconds of charging
function CannonGame.fire(session: any, time: number, yaw: any, held: any)
	local round = session.game
	if not round or round.machine ~= "cannon" or time < round.ready or type(held) ~= "number" or held ~= held then
		return
	end
	local shot = { yaw = Cannon.aim(Economy, yaw), power = Cannon.power(Economy, math.clamp(held, 0, K.Aim * 2)), at = time - round.start }
	local flight = Cannon.fly(Economy, session.range.toys, shot, round.winds[round.ball])
	round.ringed = round.ringed or flight.ring ~= nil
	if flight.hit then
		local toy = session.range.toys[flight.hit]
		award(session, toy, { machine = "cannon", ring = round.ringed, row = toy.row })
	elseif round.ball >= Economy.Cannon.balls then
		console(session, shot.at + flight.seconds)
	else
		round.ball += 1
		round.ready = time + K.Skip -- the player may skip the rest of the flight
		round.deadline = time + flight.seconds + K.Between + K.Aim
		watch(session)
	end
end

-- A worker's go with one of the player's fuses (server/Crew). It hits something every time, more often
-- in the front rows.
function CannonGame.auto(session: any): any
	local data, range = session.data, session.range
	if data.fuses < 1 or not range then
		return nil
	end
	data.fuses -= 1
	local a, b = range.toys[math.random(#range.toys)], range.toys[math.random(#range.toys)]
	local toy = if a.row <= b.row then a else b
	data.cannons += 1
	local won = ClawGame.keep(session, { toy = host.toys[toy.id], trait = toy.trait, size = toy.size, tier = toy.rarity or 1, gradeMult = 1,
		gold = 1, bonus = Pool.pay(Economy, range.tier, range.stage), chance = toy.chance })
	deal(session)
	sendToys(session)
	return won
end

-- the player's screen could not open the game, so the round never happened
function CannonGame.refuse(session: any)
	local round = session.game
	if round and round.machine == "cannon" and round.ball == 1 then
		ClawGame.cancel(session)
		host.toast(session.player, "The Toy Cannon is still loading. You have your fuse back, try again in a moment.", "warn", { kind = "fuse" })
	end
end

return CannonGame
