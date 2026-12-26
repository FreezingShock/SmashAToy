-- Studio's `light` command: tries on one of shared/LightLooks' looks, with any of its numbers changed, on this
-- screen only. The game never calls it: the server builds the paint and lamps of the look in use.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LightLooks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LightLooks"))
local Atmosphere = require(script.Parent.Atmosphere)
local GodRays = require(script.Parent.GodRays)

local LightTry = {}

local worn = LightLooks.current()

-- the building in another look's colors, its lamps' light with it, and the lamps as strong as that look has them
local function repaint(look: LightLooks.Look)
	local names = {}
	for name, color in worn.paint do
		names[color:ToHex()] = name
	end
	local ratio = look.lamps / worn.lamps
	for _, d: any in Workspace.Factories:GetDescendants() do
		if d:IsA("BasePart") then
			local name = names[d.Color:ToHex()]
			if name then
				d.Color = look.paint[name]
			end
		elseif d:IsA("Light") then
			local name = names[d.Color:ToHex()]
			if name then
				d.Color = look.paint[name]
			end
		elseif d.Name == "Roof" or d.Name == "Showcase" then
			for _, light: any in d:GetDescendants() do
				if light:IsA("Light") then
					light.Brightness *= ratio
				end
			end
		end
	end
end

function LightTry.on(what: any): string
	local info = if type(what) == "table" then table.clone(what) else { look = what }
	local name = info.look or LightLooks.Winter
	info.look = nil
	local look = LightLooks.from(assert(LightLooks.Looks[name], `no look "{name}"`), info)
	repaint(look)
	worn = look
	Atmosphere.wear(look)
	GodRays.wear(look.shafts)
	return `light: {name}`
end

return LightTry
