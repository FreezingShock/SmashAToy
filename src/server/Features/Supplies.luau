-- The Supply Counter: one message, buying one of its things (shared/Supplies).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Supplies = require(Shared.Supplies)

local Server = script.Parent.Parent
local Buying = require(Server.Buying)
local Sessions = require(Server.Sessions)

type Session = Sessions.Session

local toast = Sessions.toast

local SHORT = {
	closed = "Build its machine first.",
	soldOut = "Sold out. The shelf fills again soon.",
	full = "You have enough of those. Use some first.",
}

local Feature = {}

local handlers: { [string]: (Session, any) -> () } = {}

handlers.buySupply = function(session, id)
	local item = Supplies.get(id)
	if not item or Buying.playing(session) then
		return
	end
	local data = session.data
	local why, price = Supplies.buy(data, item.id, os.time(), session.restricted)
	if why == "coins" then
		local short = (price :: number) - Supplies.spendable(data, session.restricted)
		if price :: number > data.coins then
			Buying.short(session, price)
		else
			toast(session.player, `Only coins you earned by playing work here. You need {math.ceil(short)} more.`, "warn")
		end
	elseif why then
		toast(session.player, SHORT[why], "warn")
	else
		session.dirty = true
		toast(session.player, `+1 {item.name}`, "good")
	end
end

Feature.handlers = handlers

return Feature
