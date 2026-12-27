-- What the other players nearby see of someone's play at a machine, and of their big moments. The machines only
-- report here what they tell their own player; this decides who is close enough, and what they still have to hear.
-- Nothing here changes a win.
--
-- A play is one record. Whoever is watching gets each new part of it, and whoever walks up later gets all of it, so
-- every screen can draw the same play from the same numbers (client/Spectate). The messages:
--   show        a play, or the new part of one: id, who (UserId), room, machine, then what the machine added
--   showToys    the toys standing in a machine: room, machine, toys (and cups' gold pegs)
--   showMoment  one short thing: kind "popped", "sold" or "rebirth", who, at
--   watched     to the player at the machine: whether anybody sees them, so that their screen says where they aim
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Drop = require(ReplicatedStorage.Shared.Drop)
local Sessions = require(script.Parent.Sessions)

type Session = Sessions.Session
type Record = { [string]: any }
type Show = { record: Record, round: any, at: Vector3, viewers: { [Player]: boolean }, watched: boolean, ends: number?, over: boolean? }
type Stock = { data: Record, at: Vector3, told: { [Player]: boolean } }

local K = Config.Spectate
local FALL = Config.Drop.First + Drop.Rows * Config.Drop.Beat + Config.Drop.Last -- no capsule falls longer
local MODELS = { claw = "machine", drop = "drop", cannon = "cannon", worker = "chute" }

local Spectate = {}

local shows: { [Session]: Show } = {}
local stocks: { [Session]: { [string]: Stock } } = {}
local ids = 0

local function placeOf(session: Session, machine: string): Vector3
	local model = (session.plot :: any)[MODELS[machine]]
	local origin = model:GetAttribute("Origin") :: CFrame?
	return if origin then origin.Position else session.plot.padPosition
end

-- a play has begun at `machine`; `session.game` is already its round
function Spectate.begin(session: Session, machine: string, part: Record)
	Spectate.finish(session)
	ids += 1
	part.id, part.who, part.room, part.machine = ids, session.player.UserId, session.plot.model.Name, machine
	part.start = part.start or Workspace:GetServerTimeNow()
	shows[session] = { record = part, round = session.game, at = placeOf(session, machine), viewers = {}, watched = false }
end

-- the next part of the play
function Spectate.add(session: Session, part: Record)
	local show = shows[session]
	if not show or show.over then
		return
	end
	for key, value in part do
		show.record[key] = value
	end
	local new = table.clone(part)
	new.id = show.record.id
	for player in show.viewers do
		Sessions.send(player, "show", new)
	end
end

-- it ended in a win: the prize stays in the player's hands until they have seen it themselves (`finish`)
function Spectate.win(session: Session, prize: Record, seconds: number?)
	local show = shows[session]
	if show and not show.ends then
		show.ends = os.clock() + (seconds or K.Longest)
		prize.at = Workspace:GetServerTimeNow()
		Spectate.add(session, { prize = prize })
	end
end

-- the play is over on the player's own screen too
function Spectate.finish(session: Session)
	local show = shows[session]
	if show then
		Spectate.add(session, { over = true })
		if show.watched then
			Sessions.send(session.player, "watched", { on = false })
		end
		shows[session] = nil
	end
end

-- Where the player aims, from their own screen. It only moves the picture other players see: `check` belongs to the
-- machine and returns what of it can be true, or nil.
function Spectate.peek(session: Session, given: any)
	local show = shows[session]
	if not show or not show.watched or show.ends or type(given) ~= "table" then
		return
	end
	local now = os.clock()
	if now - ((show :: any).peeked or 0) < K.Peek * 0.5 then
		return
	end
	(show :: any).peeked = now
	local toy, yaw = given.toy, given.yaw
	if show.record.machine == "claw" and type(toy) == "number" and show.record.toys[toy] then
		Spectate.add(session, { aim = toy })
	elseif show.record.machine == "cannon" and type(yaw) == "number" and yaw == yaw then
		Spectate.add(session, { yaw = math.clamp(yaw, -math.pi, math.pi), held = given.held == true })
	elseif show.record.machine == "drop" and show.record.fall and not show.record.land and type(given.nudges) == "table" then
		-- the capsule falls: with these pushes so far, and since then
		local fell = given.fell
		fell = if type(fell) == "number" and fell == fell then math.clamp(fell, 0, FALL) else 0
		Spectate.add(session, { falling = { nudges = Drop.nudges(given.nudges, Drop.Rows), at = Workspace:GetServerTimeNow() - fell } })
	end
end

-- the toys in a machine now, for whoever stands near it
function Spectate.stock(session: Session, machine: string, toys: { any }?, tier: number?, lit: any?)
	local all = stocks[session] or {}
	stocks[session] = all
	local plain = {}
	for i, toy in toys or {} do
		plain[i] = Spectate.plain(toy)
	end
	all[machine] = { data = { room = session.plot.model.Name, machine = machine, toys = plain, tier = tier, lit = lit }, at = placeOf(session, machine), told = {} }
end

-- a toy without what only its owner's save says about it
function Spectate.plain(toy: any): any
	local out = table.clone(toy)
	out.new, out.left, out.chance = nil, nil, nil
	return out
end

function Spectate.plains(toys: { any }): { any }
	local out = {}
	for i, toy in toys do
		out[i] = Spectate.plain(toy)
	end
	return out
end

-- something short that everyone near `at` may see, except those in `skip`, who see a bigger one of their own
function Spectate.moment(session: Session, kind: string, at: Vector3, more: Record?, skip: { [Player]: boolean }?)
	local part: Record = more or {}
	part.kind, part.who, part.at = kind, session.player.UserId, at
	for player in Sessions.all do
		if player ~= session.player and not (skip and skip[player]) and Sessions.near(player, at, K.Near) then
			Sessions.send(player, "showMoment", part)
		end
	end
end

function Spectate.leave(session: Session)
	Spectate.finish(session)
	stocks[session] = nil
	for _, show in shows do
		show.viewers[session.player] = nil
	end
	for _, all in stocks do
		for _, stock in all do
			stock.told[session.player] = nil
		end
	end
end

-- ten times a second: who is close enough now
function Spectate.step()
	for session, show in shows do
		if Sessions.all[session.player] ~= session then
			Spectate.leave(session)
			continue
		end
		-- called off, or watched for long enough
		if if show.ends then os.clock() > show.ends else session.game ~= show.round then
			Spectate.finish(session)
			continue
		end
		for player in Sessions.all do
			if player == session.player then
				continue
			end
			local seen = show.viewers[player]
			local near = Sessions.near(player, show.at, if seen then K.Far else K.Near)
			if near and not seen then
				show.viewers[player] = true
				Sessions.send(player, "show", show.record)
			elseif seen and not near then
				show.viewers[player] = nil
				Sessions.send(player, "show", { id = show.record.id, over = true })
			end
		end
		local watched = next(show.viewers) ~= nil
		if watched ~= show.watched then
			show.watched = watched
			Sessions.send(session.player, "watched", { on = watched })
		end
	end
	for session, all in stocks do
		for _, stock in all do
			for player in Sessions.all do
				if player == session.player or stock.told[player] then
					continue
				end
				if Sessions.near(player, stock.at, K.Near) then
					stock.told[player] = true
					Sessions.send(player, "showToys", stock.data)
				end
			end
		end
	end
end

return Spectate
