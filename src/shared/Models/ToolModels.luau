-- What each tool looks like in the hand: one file per tool in Models/Tools. Each is a list of
--   { size, offset, color, material, shape?, rot = { x, y, z }?, name = ?, group = ? }
-- rot is in degrees. Pieces with the same `group` move together, about the joint of that name in
-- shared/Attacks/<tool>. Every piece without a group is part of the body.
local Gloves = require(script.Parent.Gloves)
local TierLook = require(script.Parent.TierLook)

local ToolModels = {}

for _, module in script.Parent:WaitForChild("Tools"):GetChildren() do
	ToolModels[module.Name] = require(module) :: any
end

-- a weapon as it looks at a tier: recolored and added to (TierLook), except the Fists, which have a
-- pair of gloves of their own for every tier
function ToolModels.dressed(id: string, tier: number): { any }
	return if id == "fists" then Gloves.pair(tier) else TierLook.dress(ToolModels[id], tier)
end

return ToolModels
