-- Shared by everything that costs coins.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Rules = require(Shared.Rules)
local Tiers = require(Shared.Tiers)

local Server = script.Parent
local Room = require(Server.Room)
local Sessions = require(Server.Sessions)

type Session = Sessions.Session

local send, toast = Sessions.send, Sessions.toast

local Buying = {}

-- too few coins, and how many are missing (no cost: there is nothing left to buy)
function Buying.short(session: Session, cost: number?)
	if cost and cost > session.data.coins then
		toast(session.player, "You still need", "warn", { kind = "broke", amount = math.ceil(cost - session.data.coins) })
	else
		toast(session.player, "You can't buy that right now.", "warn")
	end
end

-- a press is never dropped without a word
function Buying.playing(session: Session): boolean
	if session.game then
		toast(session.player, "Finish your claw turn first.", "warn", { kind = "claw" })
	end
	return session.game ~= nil
end

-- a request names the thing, or is { id, tier = true } to buy every level up to its next tier
function Buying.wanted(payload: any): (string?, Rules.Reach)
	if type(payload) == "table" then
		return if type(payload.id) == "string" then payload.id else nil, if payload.all == true then "all" elseif payload.tier == true then "tier" else "one"
	end
	return if type(payload) == "string" then payload else nil, "one"
end

-- Pays for levels and tells the client, which shows it happen. Returns whether anything was bought,
-- and whether a new tier was reached.
function Buying.climb(session: Session, kind: string, id: string, step: Rules.Step, reach: Rules.Reach): (boolean, boolean)
	local before = Tiers.of(step.level, step.max)
	local count, price = Rules.climb(session.data, step, reach)
	if count == 0 then
		Buying.short(session, price)
		return false, false
	end
	local level = step.level + count
	local tier = Tiers.of(level, step.max)
	send(session.player, "bought", { key = kind, id = id, level = level, from = before, tier = tier })
	Room.refresh(session)
	session.dirty = true
	return true, tier > before
end

return Buying
