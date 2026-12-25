-- The claw game and the machine's upgrades, joined to the room, the pad and the queue.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Builds = require(Shared.Builds)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)

local Server = script.Parent.Parent
local ClawGame = require(Server.ClawGame)
local ClawUpgrade = require(Server.ClawUpgrade)
local Reach = require(Server.Reach)
local Room = require(Server.Room)
local Sales = require(Server.Sales)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)
local ToyPad = require(Server.ToyPad)

type Session = Sessions.Session

local sessions, send, toast, near = Sessions.all, Sessions.send, Sessions.toast, Reach.near
local toys, toysByTier = ToyList.byId, ToyList.byTier

local REVEAL_SPARE = 16 -- seconds for the lift, a slow connection and the trip to the pad

local SEEN_HOLD = 1.2 -- seconds after that for a toy to ride down the line before the arm may take it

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
			ToyPad.stepAside(session) -- a Keeper makes room
			-- with a line waiting the new toy joins the back of it
			local lined = ToyPad.queued(session) and #session.data.stash < Rules.StashMax
			-- with the Toy Line built every win comes up a chute onto the rail; the arm then takes it to the pad
			local rail = Builds.has(session.data, "rail") and #session.data.stash < Rules.StashMax
			if session.pad or lined or rail then
				session.fromRecord = { id = toy.id, mult = mult, removed = 0, trait = trait, size = size }
				table.insert(session.data.stash, session.fromRecord)
				-- it stays up there while its owner watches: `seen` says when they are done
				session.lineHold = os.clock() + Config.Claw.AutoClose + REVEAL_SPARE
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
		keep = function(session: Session, toy: any, mult: number, trait: string?, size: string?): number
			table.insert(session.data.stash, { id = toy.id, mult = mult, removed = 0, trait = trait, size = size })
			Room.refreshTrophies(session) -- an empty pad takes it from the line by itself (ToyPad.feed)
			return Rules.sellMultiplier(session.data, Economy, Sales.saleBonus(session))
		end,
	})

	ClawUpgrade.init({
		send = send,
		toast = toast,
		alive = function(session: Session)
			return sessions[session.player] == session
		end,
		refresh = function(session: Session)
			Room.refresh(session)
		end,
	})
end

local handlers: { [string]: (Session, any) -> () } = {}

handlers.play = function(session, tier)
	if not ClawUpgrade.busy(session) then
		Reach.show(session, session.plot.prompts.claw.Parent :: BasePart, Config.Claw.PlayRange)
		ClawGame.play(session, tier)
	end
end

handlers.noshow = function(session)
	ClawGame.refuse(session)
end

handlers.drop = function(session, payload)
	if type(payload) == "table" and Sessions.pressTime(payload.time) then
		ClawGame.drop(session, payload)
	end
end

handlers.back = function(session)
	ClawGame.back(session)
end

handlers.settle = function(session)
	ClawGame.settle(session)
end

-- the reveal is over and the toy is on the pad, or dropping onto it
handlers.seen = function(session)
	if session.lineHold then
		-- long enough for it to get down the rail to the front
		session.lineHold, session.feedAt = nil, os.clock() + SEEN_HOLD
	end
	if session.unseen then
		session.risingUntil, session.unseen = os.clock() + Config.Conveyor.Fall, false
	end
end

handlers.ready = function(session)
	ClawGame.stock(session)
	session.dirty = true
end

Claw.handlers = handlers

return Claw
