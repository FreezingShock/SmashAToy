-- Builds the Tool a player holds from the shared model data.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ToolModels = require(ReplicatedStorage.Shared.Models.ToolModels)
local Build = require(script.Parent.Build)

local ToolView = {}

function ToolView.new(info: any): Tool
	local tool = Instance.new("Tool")
	tool.Name = info.name
	tool.ToolTip = info.about
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, if info.id == "hammer" then -1 else -0.2, 0)
	tool:SetAttribute("SmashTool", info.id)
	local handle: Part? = nil
	for i, spec in ToolModels[info.id] do
		local size, at, color = spec[1], spec[2], spec[3]
		local part = Build.part(tool, {
			Name = if i == 1 then "Handle" else "Piece",
			Size = Vector3.new(size[1], size[2], size[3]),
			Color = Color3.fromRGB(color[1], color[2], color[3]),
			Material = (Enum.Material :: any)[spec[4]],
			Shape = if spec[5] then (Enum.PartType :: any)[spec[5]] else nil,
			Anchored = false,
			CanCollide = false,
			CanQuery = false,
			Massless = true,
			CFrame = CFrame.new(at[1], at[2], at[3]) * CFrame.Angles(math.rad(spec[6] or 0), 0, 0),
		})
		if handle then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = part
			weld.Parent = part
		else
			handle = part
		end
	end
	return tool
end

return ToolView
