-- The claw game and the machine's upgrade sign, joined to the room, the pad and the queue.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)

local Server = script.Parent.Parent
local ClawGame = require(Server.ClawGame)
local ClawUpgrade = require(Server.ClawUpgrade)
local Room = require(Server.Room)
local Sales = require(Server.Sales)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)
local ToyPad = require(Server.ToyPad)

type Session = Sessions.Session

local sessions, send, toast, near = Sessions.all, Sessions.send, Sessions.toast, Sessions.near
local toys, toysByTier = ToyList.byId, ToyList.byTier

local REVEAL_SPARE = 16 -- seconds for the lift, a slow connection and the trip to the pad

local Claw = {}

function Claw.init()
	ClawGame.init({
		toysByTier = toysByTier,
		toys = toys,
		send = send,
		toast = toast,
		tellOthers = function(player: Player, text: string, info: { [string]: any }?)
			for other in sessions do
				if other ~= player then
					toast(other, text, "good", info)
				end
			end
		end,
		near = near,
		alive = function(session: Session)
			return sessions[session.player] == session
		end,
		win = function(session: Session, toy: any, mult: number, trait: string?, size: string?): number
			-- the Stocker may have put a toy down while the claw was playing
			if session.pad and session.padInfo and session.padInfo.stocked then
				ToyPad.clear(session)
			end
			-- with a line waiting the new toy joins the back of it
			local lined = ToyPad.queued(session) and #session.data.stash < Rules.StashMax
			if session.pad or lined then
				table.insert(session.data.stash, { id = toy.id, mult = mult, removed = 0, trait = trait, size = size })
			else
				ToyPad.set(session, toy, mult, 0, trait, size)
				ToyPad.deliver(session, 0.2)
				-- the game is over here, but its owner is still watching the reveal: no worker touches the
				-- toy until they are done (`seen`), or have had more than enough time to be
				session.risingUntil, session.unseen = os.clock() + Config.Claw.AutoClose + REVEAL_SPARE, true
			end
			Room.refreshTrophies(session)
			return Rules.sellMultiplier(session.data, Economy, Sales.saleBonus(session))
		end,
	})

	ClawUpgrade.init({
		send = send,
		toast = toast,
		alive = function(session: Session)
			return sessions[session.player] == session
		end,
		refresh = Room.refresh,
	})
end

-- accept the client's press time only if it is close to the server's clock
local function pressTime(stamp: any): number?
	local now = Workspace:GetServerTimeNow()
	if type(stamp) ~= "number" or stamp ~= stamp or stamp > now + 0.15 or stamp < now - Config.Claw.Latency then
		return nil
	end
	return stamp
end

local handlers: { [string]: (Session, any) -> () } = {}

handlers.play = function(session, tier)
	if not ClawUpgrade.busy(session) then
		ClawGame.play(session, tier)
	end
end

handlers.noshow = function(session)
	ClawGame.refuse(session)
end

handlers.drop = function(session, payload)
	if type(payload) == "table" and pressTime(payload.time) then
		ClawGame.drop(session, payload)
	end
end

handlers.settle = function(session, payload)
	if type(payload) == "table" and pressTime(payload.time) then
		ClawGame.settle(session, payload)
	end
end

handlers.press = function(session, payload)
	if type(payload) == "table" and pressTime(payload.time) then
		ClawGame.press(session, payload)
	end
end

-- the reveal is over and the toy is on the pad, or dropping onto it
handlers.seen = function(session)
	if session.unseen then
		session.risingUntil, session.unseen = os.clock() + Config.Conveyor.Fall, false
	end
end

handlers.ready = function(session)
	ClawGame.stock(session, session.pitTier)
	session.dirty = true
end

Claw.handlers = handlers

return Claw
