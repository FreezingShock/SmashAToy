--!strict
-- Pure: the free gift offered when a player opens Roblox's menu (client/Leaving). A game cannot see that
-- someone is about to leave, draw over that menu or close it, so the offer is made when the menu opens and
-- is there when it shuts. The server decides who gets one (server/Features/Stay): once a visit, not in the
-- first minutes, and only one gift in `Every`, which is saved, so leaving and joining again brings no more.
local Rules = require(script.Parent.Rules)

local Stay = {}

Stay.After = 180 -- seconds into a visit before it is offered: early menu presses are settings, not leaving
Stay.Every = 20 * 3600 -- seconds between two gifts
Stay.Worth = 0.25 -- of a toy still standing for smashing it to be a gift

export type Kind = "smash" | "toy"

-- whether this player may be offered a gift now
function Stay.due(data: Rules.Data, now: number, played: number): boolean
	-- `sold`: they know what smashing a toy and selling its parts is
	return data.sold and played >= Stay.After and now - data.stayGift >= Stay.Every
end

return Stay
