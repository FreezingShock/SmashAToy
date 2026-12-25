-- One switch for each memory saving, so a Studio run can read the same game with it on and off. Before
-- Play, in Edit: `game.ReplicatedStorage:SetAttribute("MemBook", false)`; nil puts the default back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MemorySwitches = {}

MemorySwitches.Default = {
	MemBook = true, -- the BOOK's 3D previews are made when it is open and dropped when it shuts
	MemPictures = false, -- the SHOP's deal sheets load when one is drawn; not yet looked at in Studio
}

function MemorySwitches.on(name: string): boolean
	local set = ReplicatedStorage:GetAttribute(name)
	if set == nil then
		return MemorySwitches.Default[name] == true
	end
	return set == true
end

-- Studio only, to weigh one part: it is never loaded at all. `MemSkip` on ReplicatedStorage is a list of
-- "pictures", "sounds", "previews", "decor" and "winter", as in "pictures sounds".
function MemorySwitches.skip(part: string): boolean
	local list = ReplicatedStorage:GetAttribute("MemSkip")
	return RunService:IsStudio() and type(list) == "string" and table.find(string.split(list, " "), part) ~= nil
end

return MemorySwitches
