-- Whose toy this player is smashing: their own, or in another player's Arcade that player's, if they
-- let visitors help. The server decides (server/Coop.luau); aiming, the fight camera, the health bar
-- and the smash meter all ask here.
local Players = game:GetService("Players")

local Coop = {}

export type State = {
	team: number, -- players smashing this toy right now
	host: number?, name: string?, allowed: boolean?, pad: Vector3?, toy: any?, -- while visiting
	meter: any?,
}

local state: State = { team = 0 }

function Coop.set(new: State)
	state = new
end

-- while visiting an Arcade whose owner lets this player help
function Coop.visit(): State?
	return if state.host and state.allowed then state else nil
end

-- the UserId of the player whose toy gets hit
function Coop.owner(): number
	local visit = Coop.visit()
	return if visit then visit.host :: number else Players.LocalPlayer.UserId
end

function Coop.smashers(): number
	return state.team
end

return Coop
