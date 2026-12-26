-- Loose parts near the player going into the bag.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bags = require(Shared.Bags)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Prestige = require(Shared.Prestige)
local Rules = require(Shared.Rules)

local Server = script.Parent
local CharmFinds = require(Server.CharmFinds)
local Checkout = require(Server.Checkout)
local Loose = require(Server.Loose)
local Sessions = require(Server.Sessions)
local Tickets = require(Server.Tickets)

type Session = Sessions.Session

local toast = Sessions.toast

local Pickup = {}

-- true if a part was left lying because the bag is full
-- `from`, when given, is how far off a part is still called in (a new player's first toy)
function Pickup.step(session: Session, root: BasePart?, from: number?): boolean
	local full = false
	-- a full bag calls nothing in, or it would complain from across the room
	local old = if session.data.bagVoxels < Rules.stat(session.data, Economy, "bag") - 1e-3 then Prestige.perk(session.data, "autoCollect") else 0
	local picked = Loose.step(session.player, root and root.Position, function(voxels, value, piece)
		local taken, takenValue = Rules.collect(session.data, Economy, voxels, value)
		if taken == 0 then
			full = true
		end
		-- counted once, when the last of it is in: a nearly full bag takes a Core in parts
		if piece and piece.core and piece.rarity and taken >= voxels - 1e-6 then
			Tickets.core(session, piece.rarity, piece.id)
			CharmFinds.core(session, piece)
		end
		return taken, takenValue
	end, from or Bags.get(Rules.equippedBag(session.data)).reach * Checkout.perk(session, "reach") * Rules.stat(session.data, Economy, "magnet"),
		if old > 0 then old else nil)
	if picked > 0 then
		session.dirty = true
	end
	return full
end

-- seconds after a toy breaks until its parts come: the finishing shot is over and most have landed. A better
-- Parts Magnet calls them sooner.
function Pickup.wait(data: Rules.Data): number
	return math.max(1.6, 3.2 - (Rules.stat(data, Economy, "magnet") - 1) * 1.2)
end
local LATE = 1.2 -- and once more, for what was still in the air
local ROOM = 80 -- studs: anywhere in their own Arcade

-- A smashed toy's parts all fly into the bag by themselves, so whoever smashed it goes on to sell them
-- instead of hunting the floor. What does not fit stays where it lies.
function Pickup.all(session: Session)
	session.coming = (session.coming or 0) + 1
	session.dirty = true
	local function fetch()
		local character = session.player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if session.player.Parent and root then
			Pickup.step(session, root :: BasePart, ROOM)
		end
	end
	task.delay(Pickup.wait(session.data), function()
		fetch()
		task.delay(LATE, function()
			fetch()
			session.coming = (session.coming or 1) - 1
			session.dirty = true
		end)
	end)
end

-- loose parts still on the floor go into the bag, so leaving or a rebirth never costs money
function Pickup.bank(player: Player, data: Rules.Data)
	local voxels, value, cores = Loose.drain(player)
	Rules.bank(data, Economy, voxels, value)
	-- a Core left lying still counts, ticket and charm chance and all
	for _, core in cores do
		local rarity = core.rarity :: string
		Rules.addCore(data, rarity)
		Rules.rollTicket(data, Economy, Config.Rarity[rarity].tier, math.random())
		CharmFinds.roll(data, core)
	end
end

-- says so, but not over and over
function Pickup.full(session: Session)
	if os.clock() - session.hinted > 4 then
		session.hinted = os.clock()
		toast(session.player, "Sell your parts at the counter.", "warn", { kind = "bagFull", bag = Rules.equippedBag(session.data) })
	end
end

return Pickup
