-- A slow wave of light along the neon tagged "NeonChase" (server/Surfaces and Ceiling), ordered
-- by each tube's "Phase". It holds still when "Reduce flashing" is on or the atmosphere is off.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Settings = require(script.Parent.Settings)

local NeonFlow = {}

local STEP = 1 / 15 -- often enough for a slow wave
local DIM = 0.55 -- how far a tube fades between crests
local BLACK = Color3.new(0, 0, 0)

local base: { [BasePart]: Color3 } = {}

local function add(part: Instance)
	if part:IsA("BasePart") then
		base[part] = part.Color
	end
end

local function remove(part: Instance)
	base[part :: BasePart] = nil
end

-- the color of a tube at its brightest, and a new one for it (client/ArcadeShow)
function NeonFlow.color(part: BasePart): Color3
	return base[part] or part.Color
end
function NeonFlow.recolor(part: BasePart, color: Color3)
	if base[part] then
		base[part] = color
	end
end

function NeonFlow.init()
	CollectionService:GetInstanceAddedSignal("NeonChase"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("NeonChase"):Connect(remove)
	for _, part in CollectionService:GetTagged("NeonChase") do
		add(part)
	end

	local clock, wait, moving = 0, 0, false
	RunService.Heartbeat:Connect(function(dt: number)
		clock += dt
		wait += dt
		if wait < STEP then
			return
		end
		wait = 0
		local on = Settings.on("mood") and not Settings.on("calm")
		if not on and not moving then
			return
		end
		moving = on
		local camera = Workspace.CurrentCamera.CFrame
		local eye, look = camera.Position, camera.LookVector
		for part, color in base do
			-- a tube wholly behind the camera keeps its color; turning the wave off still puts all back
			if on and (part.Position - eye):Dot(look) < -part.Size.Magnitude / 2 then
				continue
			end
			local crest = if on then 0.5 + 0.5 * math.cos(clock * 2.4 - (part:GetAttribute("Phase") or 0) * 0.9) else 1
			part.Color = color:Lerp(BLACK, DIM * (1 - crest))
		end
	end)
end

return NeonFlow
