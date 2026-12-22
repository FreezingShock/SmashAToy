-- Loose parts near the player going into the bag.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bags = require(Shared.Bags)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)

local Server = script.Parent
local Checkout = require(Server.Checkout)
local Loose = require(Server.Loose)
local Sessions = require(Server.Sessions)
local Tickets = require(Server.Tickets)

type Session = Sessions.Session

local toast = Sessions.toast

local Pickup = {}

-- true if a part was left lying because the bag is full
function Pickup.step(session: Session, root: BasePart?): boolean
	local full = false
	local picked = Loose.step(session.player, root and root.Position, function(voxels, value, piece)
		local taken, takenValue = Rules.collect(session.data, Economy, voxels, value)
		if taken == 0 then
			full = true
		end
		-- counted once, when the last of it is in: a nearly full bag takes a Core in parts
		if piece and piece.core and piece.rarity and taken >= voxels - 1e-6 then
			Tickets.core(session, piece.rarity, piece.id)
		end
		return taken, takenValue
	end, Bags.List[Rules.equippedBag(session.data)].reach * Checkout.perk(session, "reach") * Rules.stat(session.data, Economy, "magnet"))
	if picked > 0 then
		session.dirty = true
	end
	return full
end

-- says so, but not over and over
function Pickup.full(session: Session)
	if os.clock() - session.hinted > 4 then
		session.hinted = os.clock()
		toast(session.player, "Sell your parts at the counter.", "warn", { kind = "bagFull", bag = Rules.equippedBag(session.data) })
	end
end

return Pickup
