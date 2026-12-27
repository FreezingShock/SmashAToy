-- The Worker Chute's server side: takes the ticket, rolls one floor at a time and gives the player their
-- new worker. The rules are shared/WorkerRoll; the client only shows each floor and answers with "on"
-- or the fan, so it never knows what comes next.
--
-- A ride is kept in `session.game`, like a claw round, so everything that waits for the claw waits for it.
-- The messages it sends: "rideFloor" for each floor, then "rideDone". A ride that has begun always ends
-- with a worker, whatever the player does: a refund after seeing a floor would be a free new draw.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local WorkerRoll = require(Shared.WorkerRoll)
local Workers = require(Shared.Workers)

local Server = script.Parent
local Reach = require(Server.Reach)
local Sessions = require(Server.Sessions)
local Spectate = require(Server.Spectate)

type Session = Sessions.Session

local K = Config.Chute

local WorkerChute = {}

local function finish(session: Session, round: any)
	if session.game ~= round then
		return
	end
	local ride, data = round.ride, session.data
	while not WorkerRoll.through(ride) do
		WorkerRoll.floor(ride, math.random)
	end
	local record = WorkerRoll.worker(ride, math.random)
	local first = true
	for _, other in data.workers do
		first = first and other.kind ~= record.kind
	end
	local uid = Workers.add(data, record)
	data.workerRolls += 1
	data.workerSince = if WorkerRoll.lucky(ride) then 0 else data.workerSince + 1
	session.game, session.dirty = nil, true
	Spectate.win(session, { worker = record }, Config.Spectate.Worker)
	Sessions.send(session.player, "rideDone", { id = uid, worker = record, first = first, working = Workers.working(data, uid), stations = Workers.places(data) })
end

-- whoever stops answering still gets their worker
local function watch(session: Session, round: any)
	round.turn += 1
	local turn = round.turn
	task.delay(K.Idle, function()
		if session.game == round and round.turn == turn and Sessions.all[session.player] == session then
			finish(session, round)
		end
	end)
end

local function showFloor(session: Session, round: any, again: boolean)
	local ride = round.ride
	Sessions.send(session.player, "rideFloor", {
		room = session.plot.model.Name, floor = ride.now, number = ride.floor + 1, again = again,
		rarity = ride.rarity, stars = ride.stars, sparks = ride.sparks, level = ride.level,
		fan = WorkerRoll.canFan(ride), sure = ride.sure,
	})
	round.shown = (round.shown or 0) + 1
	Spectate.add(session, { ride = { nth = round.shown, floor = ride.now, number = ride.floor + 1, again = again, rarity = ride.rarity, fan = WorkerRoll.canFan(ride) } })
	watch(session, round)
end

function WorkerChute.play(session: Session)
	local data = session.data
	if session.game then
		return
	end
	local point = session.plot.prompts.chute.Parent :: BasePart
	if not Reach.near(session.player, point.Position, K.PlayRange) then
		Sessions.toast(session.player, "Go to the Worker Chute", "info", { kind = "workerTicket" })
		return
	end
	if data.workerTickets < 1 then
		Sessions.toast(session.player, "Smash toys to find one", "warn", { kind = "workerTicket" })
		return
	end
	if Workers.full(data) then
		Sessions.toast(session.player, "No room. Let a worker go", "warn", { kind = "crewFull" })
		return
	end
	Reach.show(session, point, K.PlayRange)
	data.workerTickets -= 1
	local round = { machine = "worker", phase = "ride", fee = 0, ticket = false, turn = 0, ride = WorkerRoll.begin(data.workerSince) }
	session.game, session.dirty = round :: any, true
	Spectate.begin(session, "worker", {})
	WorkerRoll.floor(round.ride, math.random)
	showFloor(session, round, false)
end

-- the player goes on: through the door they are over, or up again on the fan. `number` is the floor
-- they mean, so a doubled message does nothing.
function WorkerChute.on(session: Session, number: any, fan: boolean)
	local round: any = session.game
	if not round or round.machine ~= "worker" or number ~= round.ride.floor + 1 then
		return
	end
	if fan then
		if WorkerRoll.blow(round.ride, math.random) then
			showFloor(session, round, true)
		end
	elseif WorkerRoll.through(round.ride) then
		finish(session, round)
	else
		WorkerRoll.floor(round.ride, math.random)
		showFloor(session, round, false)
	end
end

-- all the floors that are left at once: the player skips, leaves or dies
function WorkerChute.finish(session: Session)
	local round: any = session.game
	if round and round.machine == "worker" then
		finish(session, round)
	end
end

return WorkerChute
