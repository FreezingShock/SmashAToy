-- The REWARDS window: counts time played, opens timed rewards and the daily chests, and pays for friends brought
-- along. The rules and amounts are in Shared/Rewards and Shared/Daily.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Daily = require(Shared.Daily)
local Economy = require(Shared.Economy)
local Rewards = require(Shared.Rewards)
local Rules = require(Shared.Rules)
local Traits = require(Shared.Traits)

local Server = script.Parent.Parent
local ClawGame = require(Server.ClawGame)
local Friends = require(Server.Friends)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)

type Session = Sessions.Session

local send, toast = Sessions.send, Sessions.toast

local Desk = {}

-- what this server knows about a visit; none of it is saved
type Visit = { returned: boolean, ready: number, daily: boolean, friends: string }
local visits: { [Session]: Visit } = setmetatable({} :: any, { __mode = "k" })

local function today(): number
	return Rewards.day(os.time())
end

-- nobody has played on this save yet
local function isNew(data: Rules.Data): boolean
	return data.playSeconds == 0 and data.grabs == 0 and not data.sold and data.coins == Economy.Start.coins
end

-- Roblox says who sent the invite a player came through. It counts once, for someone who had never played.
local function arrive(session: Session): Visit
	local data = session.data
	if isNew(data) and data.invitedBy == 0 then
		local ok, from = pcall(function()
			return (session.player :: any):GetJoinData().ReferredByPlayerId
		end)
		if ok and type(from) == "number" and from > 0 and from ~= session.player.UserId then
			data.invitedBy = from
		end
	end
	local visit = { returned = data.rewardDay ~= today(), ready = 0, daily = Daily.ready(data, today()), friends = "" }
	visits[session] = visit
	return visit
end

-- The invited friend is paid after a few minutes, and whoever invited them once the two are on one server.
local function payInvite(session: Session)
	local data = session.data
	if data.invitedBy == 0 or data.playSeconds < Rewards.Friends.after then
		return
	end
	if not data.inviteGift then
		data.inviteGift = true
		local rows = Rewards.pay(data, Rewards.Friends.invite)
		toast(session.player, "A gift for joining through a friend", "good", { kind = "friendGift", amount = rows[1].amount })
		session.dirty = true
	end
	if data.invitePaid then
		return
	end
	local from = Players:GetPlayerByUserId(data.invitedBy)
	local host = from and Sessions.all[from]
	if not host or host.closing then
		return
	end
	data.invitePaid = true
	if host.data.friendsBrought < Rewards.Friends.invites then
		host.data.friendsBrought += 1
		local rows = Rewards.pay(host.data, Rewards.Friends.invite)
		toast(host.player, `{session.player.DisplayName} joined through your invite!`, "good", { kind = "friendGift", amount = rows[1].amount })
		host.dirty = true
	end
end

-- Gives the daily chests' toys that are owed, as far as the line has places. Returns the last that came.
local function giveToys(session: Session): any
	local owed = session.data.dailyToys
	local came = nil
	while owed[1] and #session.data.stash < Rules.StashMax do
		-- one that left the game since is dropped
		came = ClawGame.gift(session, owed[1].id, owed[1].trait) or came
		table.remove(owed, 1)
		session.dirty = true
	end
	return came
end

local function dailyToys(session: Session): { Daily.Toy | boolean }
	return Daily.toys(session.data, today(), session.player.UserId, ClawGame.pools())
end

-- `dt` seconds in the game
function Desk.step(session: Session, dt: number)
	local visit = visits[session] or arrive(session)
	local data = session.data
	data.playSeconds += dt
	data.rewardClock += dt
	if Rewards.turn(data, today(), visit.returned) then
		visit.returned = false
		visit.ready = 0
		session.dirty = true
	end
	local ready, first = Rewards.waiting(data.rewardClock, data.rewardClaimed)
	if ready ~= visit.ready then
		if ready > visit.ready and first then
			-- the newest one names it
			for _, stage in Rewards.Stages do
				first = if Rewards.isReady(stage, data.rewardClock, data.rewardClaimed) then stage else first
			end
			toast(session.player, `{(first :: Rewards.Stage).name} is ready! Open it in REWARDS.`, "good", { kind = "timed" })
		end
		visit.ready = ready
		session.dirty = true
	end
	local daily = Daily.ready(data, today())
	if daily ~= visit.daily then
		visit.daily = daily
		if daily then -- a new day came while playing: said, never opened over the game
			toast(session.player, "Your next daily chest is ready! Open it in REWARDS.", "good", { kind = "timed" })
		end
		session.dirty = true
	end
	if data.dailyToys[1] and not session.game then
		local won = giveToys(session)
		if won then
			toast(session.player, `Your {won.rarity} toy is here: {won.name}!`, "good", { kind = "timed" })
		end
	end
	payInvite(session)
	local friends = ""
	for _, friend in Friends.here(session.player) do
		friends ..= `{friend.UserId},`
	end
	if friends ~= visit.friends then
		visit.friends = friends
		session.dirty = true -- it changes what sales pay too
	end
end

-- for the screen (Snapshot)
function Desk.state(session: Session): { [string]: any }
	local data = session.data
	local friends = {}
	for _, friend in Friends.here(session.player) do
		table.insert(friends, { id = friend.UserId, name = friend.DisplayName })
	end
	return {
		clock = data.rewardClock,
		claimed = data.rewardClaimed,
		-- everything that can be opened now, for the badges: the day's chest too
		ready = (Rewards.waiting(data.rewardClock, data.rewardClaimed)) + (if Daily.ready(data, today()) then 1 else 0),
		daily = { ready = Daily.ready(data, today()), opened = Daily.opened(data, today()), toys = dailyToys(session) },
		played = data.playSeconds,
		friends = friends,
		brought = data.friendsBrought,
	}
end

local handlers: { [string]: (Session, any) -> () } = {}

handlers.openReward = function(session, id)
	local rows = Rewards.claim(session.data, id)
	if rows then
		send(session.player, "rewardOpened", { id = id, rows = rows })
		session.dirty = true
	end
end

handlers.openDaily = function(session)
	local toys = dailyToys(session) -- of the row as it was on the page
	local day, rows = Daily.claim(session.data, today())
	if day and rows then
		local toy = toys[day]
		local shown = nil
		if type(toy) == "table" then
			local info = ToyList.byId[toy.id]
			shown = { id = toy.id, trait = toy.trait, rarity = info.rarity, name = Traits.title(info.name, toy.trait) }
			-- through the list of what is owed, so a full line or a claw at work only delays it
			table.insert(session.data.dailyToys, { id = toy.id, trait = toy.trait })
			if not session.game then
				giveToys(session)
			end
		end
		send(session.player, "dailyOpened", { day = day, rows = rows, toy = shown })
		session.dirty = true
	end
end

-- Studio's `daily` command (server/Dev): the chest of that day is ready now
function Desk.setDaily(session: Session, day: number)
	session.data.dailyDay, session.data.dailyStep = today() - 1, math.clamp(day - 1, 0, Daily.Last - 1)
	session.dirty = true
end

Desk.handlers = handlers

return Desk
