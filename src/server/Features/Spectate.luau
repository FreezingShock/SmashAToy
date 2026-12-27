-- What a player's screen tells while others watch them play (server/Spectate).
local Server = script.Parent.Parent
local Sessions = require(Server.Sessions)
local Spectate = require(Server.Spectate)

return {
	handlers = {
		peek = function(session: Sessions.Session, payload: any)
			Spectate.peek(session, payload)
		end,
	},
}
