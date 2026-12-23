-- What sales pay.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Prestige = require(Shared.Prestige)
local Rules = require(Shared.Rules)

local Server = script.Parent
local Checkout = require(Server.Checkout)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)

type Session = Sessions.Session

local send, toast = Sessions.send, Sessions.toast
local toys = ToyList.byId

local Sales = {}

function Sales.toyBonus(session: Session): number
	return Rules.toyBonus(session.data, Economy, toys)
end

-- the toy bonus with rebirths, passes and boosts on top: what every sale is paid with
function Sales.saleBonus(session: Session): number
	return (1 + Sales.toyBonus(session)) * Prestige.sales(session.data) * Checkout.perk(session, "sell") - 1
end

-- selling, at the counter, the hall cart or in a conversation
function Sales.sell(session: Session)
	if session.closing then
		return
	end
	local earned = Rules.sell(session.data, Economy, Sales.saleBonus(session))
	if earned > 0 then
		send(session.player, "sold", { coins = earned, total = session.data.coins })
	else
		toast(session.player, "Smash a toy and collect the parts.", "warn", { kind = "bagEmpty", bag = Rules.equippedBag(session.data) })
	end
	session.dirty = true
end

return Sales
