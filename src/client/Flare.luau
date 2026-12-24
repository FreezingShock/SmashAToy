-- A blink of real light where a blow lands, so that the toy and the floor round it are lit too.
-- One light, used again; none on phones, with Reduce flashing or with particles off.
--   Flare.at(position, color, strength)      strength 1 is an ordinary hit
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)

local Flare = {}

local LIFE = 0.24

local holder: Part? = nil
local light: PointLight? = nil
local began, bright = 0, 0
local running: RBXScriptConnection? = nil

local function update()
	local t = (os.clock() - began) / LIFE
	local lamp = light :: PointLight
	if t >= 1 then
		lamp.Enabled = false
		if running then
			running:Disconnect()
			running = nil
		end
		return
	end
	lamp.Brightness = bright * (1 - t) ^ 2
end

function Flare.at(position: Vector3, color: Color3, strength: number)
	if Particles.phone() or Settings.on("calm") or Settings.get("particles") <= 0 then
		return
	end
	if not holder or not holder.Parent then
		local part = Instance.new("Part")
		part.Name, part.Size, part.Transparency = "Flare", Vector3.one * 0.2, 1
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
		part.Parent = Workspace
		local lamp = Instance.new("PointLight")
		lamp.Shadows = false
		lamp.Parent = part
		holder, light = part, lamp
	end
	local lamp = light :: PointLight
	(holder :: Part).Position = position
	began, bright = os.clock(), 1.6 * strength
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Enabled = color, 10 + 6 * strength, bright, true
	running = running or RunService.Heartbeat:Connect(update)
end

return Flare
