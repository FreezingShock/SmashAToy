-- The workers a player owns: rolling for them, who is at work, levels, letting go and more room.
-- What a worker does all day is Features/Workers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Rules = require(Shared.Rules)
local Workers = require(Shared.Workers)

local Server = script.Parent.Parent
local Buying = require(Server.Buying)
local ClawUpgrade = require(Server.ClawUpgrade)
local Sessions = require(Server.Sessions)
local WorkerChute = require(Server.WorkerChute)

type Session = Sessions.Session

local toast = Sessions.toast

local Roster = {}

local handlers: { [string]: (Session, any) -> () } = {}

handlers.ride = function(session)
	if not ClawUpgrade.busy(session) then
		WorkerChute.play(session)
	end
end

handlers.rideOn = function(session, payload)
	if type(payload) == "table" then
		WorkerChute.on(session, payload.number, payload.fan == true)
	end
end

handlers.rideSkip = function(session)
	WorkerChute.finish(session)
end

handlers.workerOn = function(session, uid)
	if not Workers.get(session.data, uid) or Workers.working(session.data, uid) then
		return
	end
	if Workers.equip(session.data, uid) then
		session.dirty = true
	else
		toast(session.player, if Workers.places(session.data) < Workers.Slots then "Build another Worker Station first."
			else `Only {Workers.Slots} can work at once. Send one home first.`, "warn", { kind = "crewFull" })
	end
end

handlers.workerOff = function(session, uid)
	session.dirty = Workers.unequip(session.data, uid) or session.dirty
end

handlers.workersBest = function(session)
	session.dirty = Workers.equipBest(session.data) or session.dirty
end

handlers.workerLock = function(session, uid)
	local record = Workers.get(session.data, uid)
	if record then
		record.locked = if record.locked then nil else true
		session.dirty = true
	end
end

-- { id, tier = true } buys every level up to the next tier
handlers.trainWorker = function(session, payload)
	local uid, reach = Buying.wanted(payload)
	local record = Workers.get(session.data, uid)
	if record and Workers.kind(record.kind) and not Buying.playing(session) then
		Buying.climb(session, "worker", uid :: string, Workers.step(session.data, uid :: string), reach)
	end
end

handlers.releaseWorker = function(session, uid)
	local record = Workers.get(session.data, uid)
	local coins = Workers.release(session.data, uid)
	if record and coins then
		Rules.refund(session.data, coins)
		toast(session.player, `{record.name} says thanks and goodbye`, "good", { kind = "letGo", amount = coins })
		session.dirty = true
	end
end

handlers.workerRoom = function(session)
	if Buying.playing(session) then
		return
	end
	if Rules.buyWorkerRoom(session.data) then
		Sessions.send(session.player, "bought", { key = "workerRoom" })
		toast(session.player, `Room for {Workers.room(session.data)} workers`, "good", { kind = "trained" })
		session.dirty = true
	else
		Buying.short(session, Workers.roomCost(session.data))
	end
end

Roster.handlers = handlers

return Roster
