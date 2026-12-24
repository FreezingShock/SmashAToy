-- What each tool looks like in the hand: one file per tool in Models/Tools. Each is a list of
--   { size, offset, color, material, shape?, rot = { x, y, z }?, name = ?, group = ? }
-- rot is in degrees. Pieces with the same `group` move together, about the joint of that name in
-- shared/Attacks/<tool>. Every piece without a group is part of the body. Two more, both optional:
--   clear = 0 to 1, how see-through it is        light = { range, brightness }, a lamp in the piece's color
-- A file may instead return a function(tier) that gives the list for a tier, 0 to 5: a weapon whose
-- stages are models of their own. What floats round it then has name = "Tier", so that a podium does
-- not count it in the size. A plain list is dressed by TierLook.
local Gloves = require(script.Parent.Gloves)
local TierLook = require(script.Parent.TierLook)

local ToolModels = {}
local stages: { [string]: (number) -> { any } } = {}
local made: { [string]: { any } } = {}

for _, module in script.Parent:WaitForChild("Tools"):GetChildren() do
	local model = require(module) :: any
	if type(model) == "function" then
		stages[module.Name] = model
		model = model(0)
	end
	ToolModels[module.Name] = model
end

-- a weapon as it looks at a tier: its own model for that stage, or the plain one recolored and added
-- to (TierLook). The Fists have a pair of gloves for every tier. Never change the list it returns.
function ToolModels.dressed(id: string, tier: number): { any }
	if tier <= 0 and id ~= "fists" then
		return ToolModels[id]
	end
	local stage = stages[id]
	if stage then
		local key = id .. tier
		made[key] = made[key] or stage(tier)
		return made[key]
	end
	return if id == "fists" then Gloves.pair(tier) else TierLook.dress(ToolModels[id], tier)
end

return ToolModels
