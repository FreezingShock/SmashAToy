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

type Session = Sessions.Session

local send, toast = Sessions.send, Sessions.toast

local Pickup = {}

-- true if a part was left lying because the bag is full
function Pickup.step(session: Session, root: BasePart?, step: number): boolean
	local player = session.player
	local full = false
	local picked = Loose.step(player, step, root and root.Position, function(voxels, value)
		local taken, takenValue = Rules.collect(session.data, Economy, voxels, value)
		if taken == 0 then
			full = true
		end
		return taken, takenValue
	end, Bags.List[Rules.equippedBag(session.data)].reach * Checkout.perk(session, "reach") * Rules.stat(session.data, Economy, "magnet"))
	if #picked > 0 then
		send(player, "pickup", { count = #picked })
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
