-- Buying the Arcade piece by piece: a player steps on a button (shared/Builds) and it is built. The things
-- themselves always stand here; each client hides the ones a room does not have yet and builds them out of
-- their button (client/Builds), told by the room's attribute "Built".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Builds = require(Shared.Builds)
local Workers = require(Shared.Workers)
local Cannon = require(Shared.Cannon)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)

local Server = script.Parent
local CannonGame = require(Server.CannonGame)
local Checkout = require(Server.Checkout)
local ClawUpgrade = require(Server.ClawUpgrade)
local Room = require(Server.Room)
local Sessions = require(Server.Sessions)

type Session = Sessions.Session

local BuildPads = {}

local HIGH = 7 -- studs above the floor at which a body no longer stands on a button

function BuildPads.vip(session: Session): boolean
	return Checkout.perk(session, "arch") > 1
end

function BuildPads.buy(session: Session, id: string): boolean
	local data, vip = session.data, BuildPads.vip(session)
	if not Builds.ready(data, id, vip) then
		return false
	end
	local places = Workers.places(data)
	if id == "cannon" then
		local step = Cannon.upgradePath(data, Economy)[1]
		if not step or not Cannon.upgradeTo(data, Economy, step.index) then
			return false
		end
		data.built.cannon = true
		CannonGame.stock(session)
	elseif not Rules.build(data, id, vip) then
		return false
	end
	-- only a new station takes someone on, and one for the place it adds: the rest stay as the player left them
	for _, worker in Workers.fillStations(data, Workers.places(data) - places) do
		Sessions.toast(session.player, `{worker.name} started work at your new station!`, "good", { kind = "crewJoined" })
	end
	Room.refresh(session) -- also tells the clients
	session.dirty = true
	return true
end

-- a click or a tap on the button's billboard: the same purchase as a step on it, from anywhere in reach of the
-- screen, so only the same states stop it
function BuildPads.click(session: Session, id: any)
	if type(id) == "string" and not session.below and not session.game and not session.closing and not ClawUpgrade.busy(session) then
		BuildPads.buy(session, id)
	end
end

-- from the server's tick: whoever stands on a button they can pay for has bought it
function BuildPads.step(session: Session, root: BasePart?)
	if not root or session.below or session.game or session.closing or ClawUpgrade.busy(session) then
		return
	end
	local at = session.plot.origin:PointToObjectSpace(root.Position)
	if at.Y > HIGH or math.abs(at.X) > 60 or math.abs(at.Z) > 60 then
		return
	end
	for _, thing in Builds.offers(session.data) do
		if (Vector3.new(thing.at[1], 0, thing.at[2]) - Vector3.new(at.X, 0, at.Z)).Magnitude <= Builds.Reach then
			BuildPads.buy(session, thing.id)
			return
		end
	end
end

-- What a message is about, when that has to stand first. A screen never sends these before it does.
local NEEDS: { [string]: string } = {
	play = "claw", clawUp = "claw", buyDice = "claw", buyDie = "claw", dropPlay = "drop", dropUp = "drop", cannonPlay = "cannon", cannonUp = "cannon",
	ride = "chute", buyKeeper = "keepers", putKeeper = "keepers", rebirthAsk = "rebirth", rebirth = "rebirth", dive = "rebirth",
}

function BuildPads.allows(session: Session, kind: string, payload: any): boolean
	local id = NEEDS[kind]
	if kind == "buy" then
		local key = if type(payload) == "table" then payload.id else payload
		id = if type(key) == "string" then Builds.Gear[key] else nil
	end
	if not id or Builds.has(session.data, id) then
		return true
	end
	Sessions.toast(session.player, `Build the {(Builds.get(id) :: any).name} first.`, "warn", { kind = "locked" })
	return false
end

return BuildPads
