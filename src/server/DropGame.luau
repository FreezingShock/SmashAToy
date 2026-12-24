-- Toy Drop's server side: the toys in the cups, the capsule, every random number of a drop, and the
-- win. The client plays the fall from the same numbers (shared/Drop) and answers with the nudges.
--
-- A round is kept in `session.game`, like a claw round, so everything that waits for the claw waits for
-- this too. The messages it sends: "cups", "dropAim", "dropRolls", then the claw's own "result".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Drop = require(Shared.Drop)
local Pool = require(Shared.Pool)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local Server = script.Parent
local Checkout = require(Server.Checkout)
local ClawGame = require(Server.ClawGame)
local WorkerChute = require(Server.WorkerChute)
local World = require(Server.World)

local K = Config.Drop

export type Host = {
	toysByTier: { { any } },
	toys: { [string]: any },
	send: (Player, string, any?) -> (),
	toast: (Player, string, string?, { [string]: any }?) -> (),
	near: (Player, Vector3, number) -> boolean,
	alive: (any) -> boolean,
}

local DropGame = {}

local host: Host

function DropGame.init(given: Host)
	host = given
end

local function sendCups(session: any)
	local board = session.board
	host.send(session.player, "cups", {
		tier = board.tier,
		stage = session.data.dropStage,
		cups = board.cups,
		lit = board.lit,
		room = session.plot.model.Name,
		origin = session.plot.drop:GetAttribute("Origin"),
	})
end

-- a board for the machine's level: a golden one when its wins towards one are there
local function deal(session: any)
	local data = session.data
	local tier, stage, lit = data.dropTier, data.dropStage, {}
	for _, peg in Drop.light(Drop.litPegs(Economy, stage), {}, math.random) do
		lit[peg] = true
	end
	local golden = Pool.golden(Economy, data.dry.drop or 0)
	local picks = Pool.picks(Economy, ClawGame.pools(), ClawGame.odds(session, tier, stage, golden), data.won, tier, Drop.Cups, math.random, golden)
	session.board = { tier = tier, stage = stage, golden = golden, cups = Drop.fill(picks, math.random, Checkout.perk(session, "luck")), lit = lit }
end

-- wins towards a golden board, after winning a toy of `rarity` from this one
local function countDry(session: any, rarity: number)
	local dry, board = session.data.dry, session.board
	dry.drop = if board.golden then 0 else Pool.dry(Economy, dry.drop or 0, rarity, board.tier)
end

-- dresses the machine for its rarity and stage and shows its toys, dealing new ones when either changed
function DropGame.stock(session: any)
	local data = session.data
	local board = session.board
	if not board or board.tier ~= data.dropTier or board.stage ~= data.dropStage then
		deal(session)
	end
	World.skinDrop(session.plot, Economy.ToyTiers[data.dropTier].rarity, data.dropStage)
	sendCups(session)
end

function DropGame.play(session: any)
	local data = session.data
	if session.game or not session.board then
		return
	end
	if not ClawGame.room(session) then
		return
	end
	if not host.near(session.player, (session.plot.prompts.drop.Parent :: BasePart).Position, K.PlayRange) then
		return
	end
	if data.capsules < 1 then
		local left = Economy.Drop.every - data.dropSmashed
		host.toast(session.player, `Smash {left} more {if left == 1 then "toy" else "toys"} for a capsule.`, "warn", { kind = "capsule" })
		return
	end
	data.capsules -= 1
	local now, aim = Workspace:GetServerTimeNow(), Config.Insert.Time + K.Aim
	local round = { machine = "drop", phase = "chute", start = now, deadline = now + aim, fee = 0, ticket = false, capsule = true }
	session.game, session.dirty = round, true
	host.send(session.player, "dropAim", { start = now, deadline = round.deadline, tier = session.board.tier, stage = data.dropStage,
		cups = session.board.cups, lit = session.board.lit })
	-- the client lets go by itself when time is up; this catches one that never does
	task.delay(aim + Config.Claw.Latency, function()
		if host.alive(session) and session.game == round and round.phase == "chute" then
			DropGame.stop(session, round.deadline)
		end
	end)
end

-- the chute was stopped at `time`: everything random is decided here, then the capsule falls
function DropGame.stop(session: any, time: number)
	local round = session.game
	if not round or round.machine ~= "drop" or round.phase ~= "chute" then
		return
	end
	local seconds = math.clamp(time - round.start, 0, round.deadline - round.start)
	round.phase = "fall"
	round.column = Drop.hole(Economy, Drop.chute(Economy, seconds))
	round.rolls = Drop.roll(Economy, session.board.lit, math.random)
	host.send(session.player, "dropRolls", { column = round.column, rolls = round.rolls })
	task.delay(K.Longest, function()
		if host.alive(session) and session.game == round then
			DropGame.land(session, nil) -- the screen never answered: the fall as it was, without nudges
		end
	end)
end

-- the capsule has landed: `given` is what the player nudged
function DropGame.land(session: any, given: any)
	local round = session.game
	if not round or round.machine ~= "drop" or round.phase ~= "fall" then
		return
	end
	local board, data = session.board, session.data
	local cups, lean, lit = Drop.deal(Economy, board.cups, board.lit, round.rolls.cards)
	local path = Drop.path(Economy, round.column, lean, round.rolls, Drop.nudges(Economy, given))
	local cup = cups[Drop.cupAt(path[#path])]
	local touched = Drop.touched(path, lit)
	data.drops += 1
	session.game = nil
	countDry(session, cup.rarity or 1)
	ClawGame.award(session, {
		toy = host.toys[cup.id],
		trait = cup.trait,
		size = cup.size,
		tier = cup.rarity or 1,
		gradeMult = 1,
		gold = Drop.gold(Economy, touched),
		bonus = Pool.pay(Economy, board.tier, board.stage),
		chance = cup.chance,
	}, { machine = "drop", pegs = touched, star = cup.star, golden = board.golden })
	deal(session)
	sendCups(session)
end

-- a worker's go with one of the player's capsules (server/Crew): the fall as it is, without nudges
function DropGame.auto(session: any): any
	local data, board = session.data, session.board
	if data.capsules < 1 or not board then
		return nil
	end
	data.capsules -= 1
	local rolls = Drop.roll(Economy, board.lit, math.random)
	local cups, lean, lit = Drop.deal(Economy, board.cups, board.lit, rolls.cards)
	local start = Drop.hole(Economy, Drop.chute(Economy, math.random() * K.Aim))
	local path = Drop.path(Economy, start, lean, rolls, Drop.nudges(Economy, nil))
	local cup = cups[Drop.cupAt(path[#path])]
	data.drops += 1
	local won = ClawGame.keep(session, { toy = host.toys[cup.id], trait = cup.trait, size = cup.size, tier = cup.rarity or 1, gradeMult = 1,
		gold = Drop.gold(Economy, Drop.touched(path, lit)), bonus = Pool.pay(Economy, board.tier, board.stage), chance = cup.chance })
	deal(session)
	sendCups(session)
	return won
end

-- Ends whatever machine the player is at, as they leave or die. Once the capsule's rolls are out it lands
-- as it would have without pushes, and the toy is theirs: a refund there would be a free new draw.
-- Anything earlier gives back what was paid.
function DropGame.leave(session: any)
	local round = session.game
	if round and round.machine == "worker" then
		WorkerChute.finish(session) -- the same goes for the Worker Chute
	elseif round and round.machine == "drop" and round.phase == "fall" then
		DropGame.land(session, nil)
	else
		ClawGame.cancel(session)
	end
end

-- the player's screen could not open the game, so the round never happened
function DropGame.refuse(session: any)
	local round = session.game
	if round and round.machine == "drop" and round.phase == "chute" then
		ClawGame.cancel(session)
		host.toast(session.player, "Toy Drop is still loading. You have your capsule back, try again in a moment.", "warn", { kind = "capsule" })
	end
end

return DropGame
