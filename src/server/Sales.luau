-- What sales pay.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local InstantSell = require(Shared.InstantSell)
local Rules = require(Shared.Rules)

local Server = script.Parent
local Checkout = require(Server.Checkout)
local Friends = require(Server.Friends)
local Sessions = require(Server.Sessions)
local Spectate = require(Server.Spectate)
local ToyList = require(Server.ToyList)

type Session = Sessions.Session

local send, toast = Sessions.send, Sessions.toast
local toys = ToyList.byId

local JUST = 4 -- seconds after an instant sale in which an empty bag needs no telling

local Sales = {}

function Sales.toyBonus(session: Session): number
	return Rules.toyBonus(session.data, Economy, toys)
end

-- the toy bonus with rebirths, passes, boosts and friends on the server on top: what every sale is paid with
function Sales.saleBonus(session: Session): number
	return (1 + Sales.toyBonus(session)) * Rules.salesLift(session.data) * Checkout.perk(session, "sell") * (1 + Friends.bonus(session.player)) - 1
end

-- Selling, at the counter, the hall cart or in a conversation. `at` is where the parts go, and `full`
-- how full the bag was: the client's sale animation (client/SaleShow) needs both. `instant` is a sale nobody pressed
-- for (server/InstantSell), with how many free ones are left after it. Returns the coins it paid.
function Sales.sell(session: Session, at: Vector3?, instant: { left: number? }?): number
	if session.closing then
		return 0
	end
	local full = math.clamp(session.data.bagVoxels / math.max(1, Rules.stat(session.data, Economy, "bag")), 0, 1)
	local before = session.data.sold
	local earned = Rules.sell(session.data, Economy, Sales.saleBonus(session))
	if earned > 0 then
		send(session.player, "sold", { coins = earned, total = session.data.coins, at = at, full = full, first = not before and Checkout.sells(session, "first_smash"),
			left = if instant then instant.left else nil })
		local _, root = Sessions.character(session.player)
		if root then
			Spectate.moment(session, "sold", root.Position, { coins = earned })
		end
		session.soldAt = at -- what lands in the bag now waits for the next visit
		if instant then
			session.instantAt = os.clock()
		elseif session.data.instantSells >= InstantSell.Free then
			session.data.soldByHand = true
		end
	elseif session.instantAt and os.clock() - session.instantAt < JUST then
		return 0 -- pressed E out of habit: walking up has sold it already
	else
		toast(session.player, "Smash a toy first", "warn", { kind = "bagEmpty", bag = Rules.equippedBag(session.data) })
	end
	session.dirty = true
	return earned
end

return Sales
