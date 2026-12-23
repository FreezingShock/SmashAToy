-- Going to your room, and loading the map for the title screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local Tour = require(Shared.Tour)

local Server = script.Parent.Parent
local Sessions = require(Server.Sessions)
local Teleport = require(Server.Teleport)

type Session = Sessions.Session

local sessions, send, character = Sessions.all, Sessions.send, Sessions.character

local Travel = {}

local handlers: { [string]: (Session, any) -> () } = {}

-- the title screen's camera is about to fly past a spot: send that part of the map
handlers.tour = function(session, index)
	local spot = type(index) == "number" and Tour.spots(session.plot.index, Rules.roomLevel(session.data, Economy))[index]
	if spot then
		pcall(function()
			session.player:RequestStreamAroundAsync(spot.focus, 5)
		end)
	end
end

-- the "My room" button, the guide card and characters who offer the way home
handlers.goRoom = function(session)
	Teleport.go(session.player, session.plot.spawnCFrame)
end

function Travel.init()
	Teleport.init({
		send = send,
		body = function(player)
			return (character(player))
		end,
		allowed = function(player)
			local session = sessions[player]
			return session ~= nil and not session.game and not session.below
		end,
	})
end

Travel.handlers = handlers

return Travel
