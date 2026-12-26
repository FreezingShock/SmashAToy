-- Sell Instantly: stepping into the green area at your own counter, or at Rusty's cart in the hall, sells the bag by
-- itself. The area is the same one the player's screen draws (client/SellArea). Free for the
-- first few sales, then with the pass (shared/InstantSell). E and SELL work as ever, and are never counted.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Look = require(ReplicatedStorage.Shared.InstantSell)

local Server = script.Parent
local Npcs = require(Server.Npcs)
local Sales = require(Server.Sales)
local Sessions = require(Server.Sessions)

type Session = Sessions.Session

local InstantSell = {}

function InstantSell.view(session: Session): Look.View
	local data = session.data
	return Look.view(data.instantSells, session.passes[Look.Pass] == true, session.passesRead == true,
		session.unsure ~= nil and session.unsure[Look.Pass] == true)
end

-- the stand whose area they are in, or within `spare` studs of
local function standAt(session: Session, at: Vector3, spare: number?): Vector3?
	local counter = session.plot.prompts.sell.Parent :: BasePart?
	local home, cart = Look.Areas.SellPoint, Look.Areas.CartPoint
	if counter and Look.inside(Look.place(counter.CFrame, home), home, at, spare) then
		return counter.Position
	end
	return if Look.inside(Look.place(Npcs.CartFrame, cart), cart, at, spare) then Npcs.CartSpot else nil
end

-- Ten times a second. Once a visit: standing there does not sell again until they have stepped away.
function InstantSell.step(session: Session, root: BasePart?)
	if not root or session.closing then
		return
	end
	local at = root.Position
	if session.soldAt then
		if standAt(session, at, Look.Leave) then
			return
		end
		session.soldAt = nil
	end
	-- a machine being played or a scene being filmed sells when it is meant to
	if session.game or session.filming or session.data.bagValue < 1 then
		return
	end
	local spot = standAt(session, at)
	if not spot then
		return
	end
	local view = InstantSell.view(session)
	if not view.on then
		return
	end
	-- the sale and its count change in one step, so no save ever holds one without the other
	local left = if view.left then view.left - 1 else nil
	if Sales.sell(session, spot, { left = left }) > 0 then
		if left then
			session.data.instantSells += 1
		end
	end
end

return InstantSell
