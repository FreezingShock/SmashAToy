-- What only the screen knows, for the funnels (server/Funnels).
local Server = script.Parent.Parent
local Funnels = require(Server.Funnels)
local Sessions = require(Server.Sessions)

type Session = Sessions.Session

local handlers: { [string]: (Session, any) -> () } = {}

handlers.titlePlay = function(session)
	Funnels.played(session)
end

handlers.shopSeen = function(session, what)
	Funnels.shop(session, what)
end

return { handlers = handlers }
