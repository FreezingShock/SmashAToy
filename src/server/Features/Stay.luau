-- The free gift offered when a player opens Roblox's menu (client/Leaving). The screen only asks and
-- picks; who is due, what can be given and the giving are all decided here. Rules: shared/Stay.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local Stay = require(Shared.Stay)

local Server = script.Parent.Parent
local ClawGame = require(Server.ClawGame)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)
local Smash = require(script.Parent.Smash)

type Session = Sessions.Session

local send, toast = Sessions.send, Sessions.toast

local Desk = {}

-- this visit, none of it saved
type Visit = { played: number, offered: boolean, open: boolean }
local visits: { [Session]: Visit } = setmetatable({} :: any, { __mode = "k" })

local function visitOf(session: Session): Visit
	local visit = visits[session]
	if not visit then
		visit = { played = 0, offered = false, open = false }
		visits[session] = visit
	end
	return visit
end

-- a toy standing on the pad, its owner's to break, with enough of it left to be worth giving
local function canSmash(session: Session): boolean
	local view, info = session.pad, session.padInfo
	if not view or not info or info.first or info.keeper or session.unseen or os.clock() < session.risingUntil then
		return false
	end
	local grid = view.grid
	return grid.count - grid.coreCount >= (grid.total - grid.coreTotal) * Stay.Worth
end

local function canToy(session: Session): boolean
	return #session.data.stash < Rules.StashMax
end

local function gifts(session: Session): { Stay.Kind }
	local list: { Stay.Kind } = {}
	if canSmash(session) then
		table.insert(list, "smash")
	end
	if canToy(session) then
		table.insert(list, "toy")
	end
	return list
end

-- `dt` seconds in the game
function Desk.step(session: Session, dt: number)
	visitOf(session).played += dt
end

local function offer(session: Session): boolean
	local list = gifts(session)
	if #list == 0 then
		return false
	end
	local visit = visitOf(session)
	visit.offered, visit.open = true, true
	local view, info = session.pad, session.padInfo
	send(session.player, "stayOffer", {
		gifts = list,
		toy = if view and info and table.find(list, "smash")
			then { id = view.toy.id, name = view.toy.name, rarity = view.toy.rarity, trait = info.trait, size = info.size }
			else nil,
		tier = session.data.tier,
		rarity = Economy.ToyTiers[session.data.tier].rarity,
	})
	return true
end

local handlers: { [string]: (Session, any) -> () } = {}

handlers.stayAsk = function(session)
	local visit = visitOf(session)
	if visit.offered or session.game or session.below or not Stay.due(session.data, os.time(), visit.played) then
		return
	end
	offer(session)
end

handlers.stayTake = function(session, kind)
	local visit = visitOf(session)
	-- the save is checked again: nothing else may have given it since
	if not visit.open or os.time() - session.data.stayGift < Stay.Every then
		return
	end
	if session.game then
		toast(session.player, "Finish your game first, then take your gift.", "warn", { kind = "claw" })
		return
	end
	local won: any = nil
	if kind == "smash" and canSmash(session) then
		Smash.burst(session)
	elseif kind == "toy" then
		won = ClawGame.free(session)
		if not won then
			return
		end
	else
		offer(session) -- it is gone since it was offered: show what there is now
		return
	end
	visit.open = false
	session.data.stayGift = os.time()
	session.dirty = true
	send(session.player, "stayGiven", { kind = kind, toy = won })
end

-- Studio's `stay` command (server/Dev): offer it now, whatever the clock and the save say
function Desk.force(session: Session): boolean
	session.data.stayGift = 0
	return offer(session)
end

Desk.handlers = handlers

return Desk
