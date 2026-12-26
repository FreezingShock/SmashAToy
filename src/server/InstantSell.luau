-- Sell Instantly: walking up to your own counter, or to Rusty's cart in the hall, sells the bag by itself. Free for the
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
		session.unsure ~= nil and session.unsure[Look.Pass] == true, data.soldByHand)
end

-- Ten times a second. Once a visit: standing there does not sell again until they have stepped away.
function InstantSell.step(session: Session, root: BasePart?)
	if not root or session.closing then
		return
	end
	local at = root.Position
	local last = session.soldAt
	if last then
		if (at - last).Magnitude <= Look.Leave then
			return
		end
		session.soldAt = nil
	end
	-- a machine being played or a scene being filmed sells when it is meant to
	if session.game or session.filming or session.data.bagValue < 1 then
		return
	end
	local counter = session.plot.prompts.sell.Parent :: BasePart?
	local spot = if counter and (at - counter.Position).Magnitude <= Look.Reach then counter.Position
		elseif (at - Npcs.CartSpot).Magnitude <= Look.Reach then Npcs.CartSpot
		else nil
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
