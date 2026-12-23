-- Smashing in other players' Arcades: who is visiting whom, who may help, the team on each toy, and
-- telling every screen at the pad. What a hit does is Features/Smash; the numbers are Shared/Coop.
--
-- One message, sent when it changes:
--   coop  team = smashing now, and for a visitor: host = UserId, name, allowed, pad, toy (ToyPad.info);
--         meter = the smash meter of the pad they are now at, when that changes
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Coop = require(Shared.Coop)
local Economy = require(Shared.Economy)
local Frenzy = require(Shared.Frenzy)
local Rules = require(Shared.Rules)
local Settings = require(Shared.Settings)

local Server = script.Parent
local Sessions = require(Server.Sessions)
local ToyPad = require(Server.ToyPad)

type Session = Sessions.Session
type Visit = { host: Session?, allowed: boolean, sent: string }

local sessions, send, toast = Sessions.all, Sessions.send, Sessions.toast
local C = Config.Coop

local Team = {}

-- the team on each toy; a new toy on the pad starts a new one
local teams: { [any]: Coop.Team } = setmetatable({} :: any, { __mode = "k" })
local visits: { [Session]: Visit } = setmetatable({} :: any, { __mode = "k" })
local friends: { [Player]: { [number]: boolean } } = setmetatable({} :: any, { __mode = "k" })
local greeted: { [Player]: { [number]: number } } = setmetatable({} :: any, { __mode = "k" })

function Team.of(view: any): Coop.Team
	local team = teams[view]
	if not team then
		team = Coop.new()
		teams[view] = team
	end
	return team
end

-- Roblox is asked in the background; until it answers they count as strangers
local function areFriends(player: Player, other: Player): boolean
	local known = friends[player]
	if not known then
		known = {}
		friends[player] = known
	end
	if known[other.UserId] == nil then
		known[other.UserId] = false
		task.spawn(function()
			local ok, yes = pcall(function()
				return (player :: any):IsFriendsWithAsync(other.UserId)
			end)
			if ok then
				known[other.UserId] = yes == true
			else
				task.wait(10)
				known[other.UserId] = nil -- ask again
			end
		end)
	end
	return known[other.UserId] == true
end

-- the owner decides who smashes in their Arcade, in SETTINGS
function Team.mayHelp(host: Session, guest: Session): boolean
	local who = host.data.settings.coop or Settings.default("coop")
	return who >= 1 or who > 0 and areFriends(guest.player, host.player)
end

local function off(session: Session, host: Session): number
	local _, root = Sessions.character(session.player)
	return if root then ((root.Position - host.plot.padPosition) * Vector3.new(1, 0, 1)).Magnitude else math.huge
end

-- the owner of the toy this player's hit is meant for: themselves, or whoever they are visiting.
-- `id` is what their screen aimed at. Nil if it may not be hit.
function Team.host(session: Session, id: any): Session?
	if id == nil or id == session.player.UserId then
		return session
	end
	for _, host in sessions do
		if host.player.UserId == id then
			return if off(session, host) <= C.Leave and Team.mayHelp(host, session) then host else nil
		end
	end
	return nil
end

-- everyone at this pad who takes part, the owner included while they are in their Arcade
function Team.crew(host: Session): { Session }
	local list = {}
	for _, session in sessions do
		local visit = visits[session]
		if session == host then
			if off(host, host) <= C.Leave then
				table.insert(list, session)
			end
		elseif visit and visit.host == host and visit.allowed then
			table.insert(list, session)
		end
	end
	return list
end

-- the first hit on a toy by a helper: its owner hears who came
function Team.welcome(host: Session, guest: Session)
	toast(host.player, `{guest.player.DisplayName} is smashing with you!`, "good", { kind = "coop", key = "coop" .. guest.player.UserId })
end

local function greet(session: Session, host: Session, allowed: boolean)
	local seen = greeted[session.player] or {}
	greeted[session.player] = seen
	local now = os.clock()
	if seen[host.player.UserId] and now - seen[host.player.UserId] < C.Greet then
		return
	end
	seen[host.player.UserId] = now
	local name = host.player.DisplayName
	if allowed then
		toast(session.player, `Help smash {name}'s toy and keep your own share of the parts!`, "good", { kind = "coop" })
	elseif (host.data.settings.coop or 0) > 0 then
		toast(session.player, `Only {name}'s friends can smash here.`, "info", { kind = "coopShut" })
	else
		toast(session.player, `{name} is smashing alone right now.`, "info", { kind = "coopShut" })
	end
end

-- the smash meter on a pad, as the screen needs it on arriving there
local function meterOf(host: Session): { [string]: any }
	return { meter = host.frenzy.meter, full = Config.Frenzy.Full, seconds = Frenzy.left(host.frenzy, os.clock()),
		whole = Rules.stat(host.data, Economy, "frenzy") }
end

-- ten times a second
function Team.step(session: Session)
	local visit = visits[session]
	if not visit then
		visit = { host = nil, allowed = false, sent = "0" }
		visits[session] = visit
	end
	local host: Session? = nil
	for _, other in sessions do
		if other ~= session and off(session, other) <= (if visit.host == other then C.Leave else C.Near) then
			host = other
		end
	end
	if host and host ~= visit.host and friends[session.player] then
		friends[session.player][host.player.UserId] = nil -- they may have become friends since
	end
	local allowed = host ~= nil and Team.mayHelp(host, session)
	local moved = host ~= visit.host or allowed ~= visit.allowed
	if moved then
		visit.host, visit.allowed = host, allowed
	end
	local at = host or session
	local smashing = if at.pad then Coop.smashers(teams[at.pad], os.clock()) else 0
	local toy = if host and allowed then ToyPad.info(host) else nil
	local key = `{if host then host.player.UserId else ""}/{allowed}/{if toy then `{toy.number}/{toy.left}` else ""}/{smashing}`
	if key == visit.sent and not moved then
		return
	end
	visit.sent = key
	send(session.player, "coop", {
		team = smashing,
		host = host and host.player.UserId,
		name = host and host.player.DisplayName,
		allowed = allowed,
		pad = host and host.plot.padPosition,
		toy = toy,
		meter = if moved then meterOf(if allowed then at else session) else nil,
	})
end

-- after a moment in the doorway, so passing by says nothing and a friend is known as one
function Team.arrivals(session: Session)
	local visit = visits[session] :: any
	if not visit or not visit.host then
		if visit then
			visit.since = nil
		end
		return
	end
	visit.since = visit.since or os.clock()
	if os.clock() - visit.since >= C.Pause then
		greet(session, visit.host, visit.allowed)
	end
end

return Team
