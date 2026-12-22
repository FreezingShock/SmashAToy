-- The player's choices, for any client script:
--   local Settings = require(script.Parent.Settings)
--   Settings.get("sound")   -- 0 to 1; multiply a sound's volume by it
--   Settings.get("shake"), Settings.get("particles")   -- 0 to 1
--   Settings.on("calm")     -- true when flashing should be toned down
--   Settings.changed(function(id) ... end)
-- The ids and choices are in src/shared/Settings.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Defs = require(Shared:WaitForChild("Settings"))

local Settings = {}
Settings.List = Defs.List

local values: { [string]: number } = {}
local chosen: { [string]: boolean } = {} -- changed here, so an older saved value must not undo it
local listeners: { (string) -> () } = {}
local loaded = false
local save: (string, number) -> () = function() end

local function apply(id: string, value: number)
	if Settings.get(id) == value then
		return
	end
	values[id] = value
	for _, listener in listeners do
		listener(id)
	end
end

function Settings.get(id: string): number
	return values[id] or Defs.default(id)
end

function Settings.on(id: string): boolean
	return Settings.get(id) > 0
end

function Settings.changed(listener: (string) -> ())
	table.insert(listeners, listener)
end

function Settings.set(id: string, value: number)
	if not Defs.valid(id, value) or Settings.get(id) == value then
		return
	end
	chosen[id] = true
	apply(id, value)
	save(id, value)
end

-- the choices saved with the player, from the first state the server sends
function Settings.load(saved: { [string]: number }?)
	if loaded or not saved then
		return
	end
	loaded = true
	for id, value in saved do
		if not chosen[id] and Defs.valid(id, value) then
			apply(id, value)
		end
	end
end

function Settings.init(sender: (string, number) -> ())
	save = sender
end

return Settings
