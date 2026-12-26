-- What sales pay.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)

local Server = script.Parent
local Checkout = require(Server.Checkout)
local Friends = require(Server.Friends)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)

type Session = Sessions.Session

local send, toast = Sessions.send, Sessions.toast
local toys = ToyList.byId

local Sales = {}

function Sales.toyBonus(session: Session): number
	return Rules.toyBonus(session.data, Economy, toys)
end

-- the toy bonus with rebirths, passes, boosts and friends on the server on top: what every sale is paid with
function Sales.saleBonus(session: Session): number
	return (1 + Sales.toyBonus(session)) * Rules.salesLift(session.data) * Checkout.perk(session, "sell") * (1 + Friends.bonus(session.player)) - 1
end

-- Selling, at the counter, the hall cart or in a conversation. `at` is where the parts go, and `full`
-- how full the bag was: the client's sale animation (client/SaleShow) needs both.
function Sales.sell(session: Session, at: Vector3?)
	if session.closing then
		return
	end
	local full = math.clamp(session.data.bagVoxels / math.max(1, Rules.stat(session.data, Economy, "bag")), 0, 1)
	local before = session.data.sold
	local earned = Rules.sell(session.data, Economy, Sales.saleBonus(session))
	if earned > 0 then
		send(session.player, "sold", { coins = earned, total = session.data.coins, at = at, full = full, first = not before and Checkout.sells(session, "first_smash") })
	else
		toast(session.player, "Smash a toy and collect the parts.", "warn", { kind = "bagEmpty", bag = Rules.equippedBag(session.data) })
	end
	session.dirty = true
end

local WALK_IN = 9 -- studs from the counter's prompt, as far as the prompt itself reaches

-- A new player's first sale needs no button: walking up to their counter is enough (Nate).
function Sales.walkUp(session: Session, root: BasePart?)
	local point = session.plot.prompts.sell.Parent :: BasePart?
	if session.data.sold or session.data.bagValue < 1 or not root or not point then
		return
	end
	if (root.Position - point.Position).Magnitude <= WALK_IN then
		Sales.sell(session, point.Position)
	end
end

return Sales
