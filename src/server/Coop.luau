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
local Checkout = require(Server.Checkout)
local Friends = require(Server.Friends)
local Sessions = require(Server.Sessions)
local Funnels = require(Server.Funnels)
local ToyPad = require(Server.ToyPad)

type Session = Sessions.Session
type Visit = { host: Session?, allowed: boolean, sent: string, since: number?, greeted: Session? }

local sessions, send, toast = Sessions.all, Sessions.send, Sessions.toast
local C = Config.Coop

local Team = {}

-- the team on each toy; a new toy on the pad starts a new one
local teams: { [any]: Coop.Team } = setmetatable({} :: any, { __mode = "k" })
local visits: { [Session]: Visit } = setmetatable({} :: any, { __mode = "k" })
local greeted: { [Player]: { [number]: number } } = setmetatable({} :: any, { __mode = "k" })

function Team.of(view: any): Coop.Team
	local team = teams[view]
	if not team then
		team = Coop.new()
		teams[view] = team
	end
	return team
end

-- the owner decides who smashes in their Arcade, in SETTINGS
function Team.mayHelp(host: Session, guest: Session): boolean
	local who = host.data.settings.coop or Settings.default("coop")
	return who >= 1 or who > 0 and Friends.are(guest.player, host.player)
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
		toast(session.player, `Help {name} smash, keep your parts`, "good", { kind = "coop" })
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
		visit = { host = nil, allowed = false, sent = "0" } :: Visit
		visits[session] = visit
	end
	local host: Session? = nil
	for _, other in sessions do
		if other ~= session and off(session, other) <= (if visit.host == other then C.Leave else C.Near) then
			host = other
		end
	end
	if host and host ~= visit.host then
		Friends.forget(session.player, host.player) -- they may have become friends since
	end
	local allowed = host ~= nil and Team.mayHelp(host, session)
	local moved = host ~= visit.host or allowed ~= visit.allowed
	if moved then
		visit.host, visit.allowed = host, allowed
	end
	local at = host or session
	local smashing = if at.pad then Coop.smashers(teams[at.pad], os.clock()) else 0
	-- a toy just won stays a surprise until its owner has seen it
	local toy = if host and allowed and not host.unseen then ToyPad.info(host) else nil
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
			visit.since, visit.greeted = nil, nil
		end
		return
	end
	visit.since = visit.since or os.clock()
	if os.clock() - visit.since >= C.Pause and visit.greeted ~= visit.host then
		visit.greeted = visit.host -- once a visit, however long they stay
		greet(session, visit.host, visit.allowed)
	end
end

-- shows an attack to everyone close enough to see it, except whoever made it
function Team.tell(session: Session, kind: string, payload: { [string]: any })
	local _, root = Sessions.character(session.player)
	if not root then
		return
	end
	payload.who = session.player
	for player in sessions do
		if player ~= session.player and Sessions.near(player, root.Position, Config.Attack.Tell) then
			send(player, kind, payload)
		end
	end
end

-- the same, with whoever made it as well
function Team.show(session: Session, kind: string, payload: { [string]: any })
	send(session.player, kind, payload)
	Team.tell(session, kind, table.clone(payload))
end

function Team.took(host: Session, player: Player, voxels: number)
	local team = Team.of(host.pad)
	if not team.hits[player] then
		Coop.land(team, player, os.clock())
	end
	Coop.took(team, player, voxels)
end

-- The smash meter of a pad, for everyone smashing there. `seconds` is the frenzy that starts now, or 0;
-- `by` made the hit, and is told even from farther off.
function Team.meter(host: Session, seconds: number, by: Session?)
	local everyone = Team.crew(host)
	if by and not table.find(everyone, by) then
		table.insert(everyone, by)
	end
	local helped = #everyone > 1
	if not table.find(everyone, host) then
		table.insert(everyone, host) -- away in the hall: their meter fills, without the banner
	end
	for _, one in everyone do
		local away = one == host and by ~= nil and by ~= host and not Sessions.near(host.player, host.plot.padPosition, C.Leave)
		if seconds > 0 then
			-- everything is ready at once, to open the frenzy with a bang
			table.clear(one.readyAt)
		end
		send(one.player, "frenzy", {
			meter = host.frenzy.meter,
			full = Config.Frenzy.Full,
			seconds = seconds,
			team = helped,
			bought = seconds > 0 and by == nil, -- not set off by anybody's hit
			quiet = away or one.game ~= nil,
		})
	end
end

-- the last ordinary voxel is off: the Core pops, and helpers get their piece
function Team.finish(host: Session)
	local helpers = {}
	for player, part in Coop.shares(Team.of(host.pad)) do
		local one = sessions[player]
		if one and one ~= host and part >= C.Least then
			local value, voxels = Coop.cut(Economy, host.padInfo.tier, one.data.tier)
			local bonus = C.CoreShare / C.Share
			table.insert(helpers, { player = player, name = player.DisplayName, share = part, value = value * bonus, voxels = voxels * bonus })
		end
	end
	local middle = host.plot.padPosition + Vector3.new(0, 6, 0)
	ToyPad.finish(host, helpers)
	Funnels.broke(host)
	if Checkout.perk(host, "confetti") > 1 then
		-- the Confetti Smash pass: everyone near sees it
		send(host.player, "confetti", { position = middle, toy = true })
		Team.tell(host, "confetti", { position = middle, toy = true })
	end
end

return Team
