-- The Robux shop, joined to saves and the room. Purchases themselves are in Checkout.luau.

local InstantSell = require(game:GetService("ReplicatedStorage").Shared.InstantSell)

local Server = script.Parent.Parent
local Checkout = require(Server.Checkout)
local Gear = require(Server.Gear)
local Room = require(Server.Room)
local Sessions = require(Server.Sessions)

type Session = Sessions.Session

local sessions, send, toast = Sessions.all, Sessions.send, Sessions.toast

local Robux = {}

local handlers: { [string]: (Session, any) -> () } = {}

-- a price in the Robux shop
handlers.buyRobux = function(session, id)
	if not session.game then
		Checkout.request(session, id)
	end
end

-- A pass has had its one turn on the whole screen. ROLL ANYWHERE comes as the small card from now on, Sell
-- Instantly never again.
handlers.sawDeal = function(session, id)
	if id == "roll_anywhere" or id == InstantSell.Pass then
		session.data.offered[id] = true
	end
end

-- everything in the cart, one of Roblox's windows after another
handlers.buyCart = function(session, ids)
	if not session.game then
		Checkout.cart(session, ids)
	else
		send(session.player, "cart", { at = "over" })
	end
end

-- who in this server an item can be given to
handlers.friends = function(session, id)
	Checkout.friends(session, id)
end

handlers.buyGift = function(session, wanted)
	if not session.game then
		Checkout.gift(session, wanted)
	end
end

function Robux.init()
	Checkout.init({
		sessions = sessions,
		send = send,
		toast = toast,
		save = function(session)
			-- receipts share the data table, so a write holding the newest one holds the goods too
			local newest = session.data.receipts[#session.data.receipts]
			return session.save.commit(function(saved)
				return newest == nil or table.find(saved.receipts or {}, newest) ~= nil
			end)
		end,
		refresh = function(session)
			Gear.giveTools(session)
			Room.paintSign(session)
		end,
	})
end

Robux.handlers = handlers

return Robux
