-- Finding charms: whether the Core of a toy the player won held one, as it goes into the bag.
-- The rules and the pictures are in shared/Charms.luau; the cabinet they stand in is CharmCabinet.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Charms = require(Shared.Charms)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)

local CharmCabinet = require(script.Parent.CharmCabinet)
local Loose = require(script.Parent.Loose)
local Sessions = require(script.Parent.Sessions)

type Session = Sessions.Session

local CharmFinds = {}

-- Looks into a Core and writes down the charm it held, if any, and pays for the find. Quiet: for a player who is leaving.
function CharmFinds.roll(data: Rules.Data, core: Loose.Piece): Charms.Charm?
	if not core.charm or not core.rarity then
		return nil
	end
	local charm = Charms.roll(data.charms, core.rarity, Economy.Charms.chance, math.random(), math.random())
	if charm then
		data.charms[charm.id] = true
		Rules.earn(data, Economy.Charms.find[charm.rarity])
	end
	return charm
end

-- the find itself: the charm rises where the Core lay, and takes its place in the cabinet
function CharmFinds.show(session: Session, charm: Charms.Charm, at: Vector3)
	Sessions.send(session.player, "charm", { id = charm.id, at = at, found = Charms.count(session.data.charms, charm.rarity), coins = Economy.Charms.find[charm.rarity] })
	CharmCabinet.show(session.plot.model, session.data.charms)
	session.dirty = true
end

-- a whole Core went into the bag
function CharmFinds.core(session: Session, core: Loose.Piece)
	local charm = CharmFinds.roll(session.data, core)
	if charm then
		CharmFinds.show(session, charm, core.position)
	end
end

return CharmFinds
