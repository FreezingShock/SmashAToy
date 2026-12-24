-- ROLL ANYWHERE: whether this player may start a machine from where they stand. The server decides; a screen
-- that says otherwise changes nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Store = require(ReplicatedStorage.Shared.Store)

local Sessions = require(script.Parent.Sessions)

type Session = Sessions.Session

local HELD = 20 -- seconds the far room stays loaded after a game, for the reveal and the toy's trip

local Reach = {}

local function anywhere(session: Session): boolean
	return Store.perk("anywhere", session.passes, {}) > 1
end

-- Sessions.near, or the pass: what every machine asks before it starts
function Reach.near(player: Player, position: Vector3, distance: number): boolean
	if Sessions.near(player, position, distance) then
		return true
	end
	local session = Sessions.all[player]
	local _, root = Sessions.character(player)
	return root ~= nil and session ~= nil and anywhere(session)
end

local function release(session: Session)
	local point = session.focus
	if point then
		session.focus = nil
		pcall(function()
			(session.player :: any):RemoveReplicationFocus(point)
		end)
	end
end

-- Before a game at `point` starts: far from it, the room round the machine is streamed in as well. The machines
-- themselves are always loaded for their owner (server/Join).
function Reach.show(session: Session, point: BasePart, distance: number)
	if Sessions.near(session.player, point.Position, distance) or not anywhere(session) then
		return
	end
	if session.focus ~= point then
		release(session)
		session.focus = point
		pcall(function()
			(session.player :: any):AddReplicationFocus(point)
		end)
	end
	session.focusUntil = os.clock() + HELD
end

function Reach.step(session: Session)
	if not session.focus then
		return
	end
	if session.game or session.unseen then
		session.focusUntil = os.clock() + HELD
	elseif os.clock() > (session.focusUntil or 0) then
		release(session)
	end
end

return Reach
