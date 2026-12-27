-- Studio test switches that change how the game behaves, such as skipping the title screen. The server
-- (server/Dev.luau) turns them on from the "Dev" attribute on ServerStorage, only in Studio and only on
-- a throwaway save. Outside Studio every switch is off, whatever the attribute says.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DevFlags = {}

DevFlags.Attribute = "DevFlags" -- on ReplicatedStorage, set by the server
--   menu       no title screen on joining
--   cutscenes  no claw reveal, claw upgrade animation or teleport cover
--   movein     a room somebody moves into does not build itself in
DevFlags.Names = { "menu", "cutscenes", "movein" }

-- true when `name` is to be skipped
function DevFlags.skip(name: string): boolean
	if not RunService:IsStudio() then
		return false
	end
	local set = ReplicatedStorage:GetAttribute(DevFlags.Attribute)
	return type(set) == "string" and string.find(` {set} `, ` {name} `, 1, true) ~= nil
end

DevFlags.Plus = "PlusTest" -- on ReplicatedStorage, set in Edit before Play (StudioKit.arm)

-- true to play as a Roblox Plus member, with made-up prices 10% down. The real ones only come with a real membership.
function DevFlags.plus(): boolean
	return RunService:IsStudio() and ReplicatedStorage:GetAttribute(DevFlags.Plus) == true
end

return DevFlags
