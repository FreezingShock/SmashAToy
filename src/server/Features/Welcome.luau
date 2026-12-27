-- The WELCOME BACK card was shut, or the changelog opened. The rules are in Shared/Welcome, the pay in Away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Welcome = require(ReplicatedStorage.Shared.Welcome)

local Server = script.Parent.Parent
local Away = require(Server.Away)
local Sessions = require(Server.Sessions)

local handlers: { [string]: (Sessions.Session, any) -> () } = {}

handlers.welcomeDone = function(session)
	Away.settle(session)
end

handlers.seenNews = function(session)
	-- while the card waits, its news still counts as untold
	if not session.owed and session.data.seenVersion ~= Welcome.Version then
		session.data.seenVersion = Welcome.Version
		session.dirty = true
	end
end

return { handlers = handlers }
