-- The settings menu and the sound picker's choices.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Settings = require(Shared.Settings)
local Sounds = require(Shared.Sounds)

local Server = script.Parent.Parent
local Sessions = require(Server.Sessions)

type Session = Sessions.Session

local Choices = {}

local handlers: { [string]: (Session, any) -> () } = {}

-- a screen has just started listening: the next state is a whole one (shared/StateDelta)
handlers.sync = function(session)
	table.clear(session.sent)
	session.dirty = true
end

handlers.setting = function(session, payload)
	if type(payload) == "table" and Settings.valid(payload.id, payload.value) then
		session.data.settings[payload.id] = payload.value
		session.dirty = true
	end
end

-- the sound picker's choices (client/SoundLab.luau). Studio only; kept among the settings, which hold
-- on to ids the menu does not know.
handlers.soundPicks = function(session, picks)
	if not RunService:IsStudio() or type(picks) ~= "table" then
		return
	end
	for id, version in picks do
		if Sounds.valid(id, version) then
			session.data.settings["snd_" .. id] = table.find(Sounds.Styles, version) or 0
			session.dirty = true
		end
	end
end

Choices.handlers = handlers

return Choices
