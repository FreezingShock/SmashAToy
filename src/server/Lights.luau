-- The arcade's lighting: a dusk sky through the skylight, soft purple fill so dark colours stay
-- readable on phones, and bloom so the neon glows. The lamps themselves are in Ceiling.
local Lights = {}

local function effect(lighting: Instance, className: string, name: string, props: { [string]: any })
	local old = lighting:FindFirstChild(name)
	local made: any = old or Instance.new(className)
	made.Name = name
	for key, value in props do
		made[key] = value
	end
	made.Parent = lighting
end

function Lights.apply(lighting: any)
	-- the Studio map preview passes a stand-in table, so the saved place is never changed
	if typeof(lighting) ~= "Instance" then
		return
	end
	local l = lighting :: Lighting
	l.Ambient = Color3.fromRGB(112, 102, 146)
	l.OutdoorAmbient = Color3.fromRGB(122, 116, 158)
	l.ClockTime = 18.2
	l.Brightness = 2
	-- enough of the sky in shiny surfaces to read as reflections
	l.EnvironmentSpecularScale = 0.6
	l.EnvironmentDiffuseScale = 0.3
	l.ColorShift_Top = Color3.fromRGB(255, 196, 232)
	effect(l, "BloomEffect", "ArcadeBloom", { Intensity = 0.45, Size = 22, Threshold = 1.3 })
	effect(l, "ColorCorrectionEffect", "ArcadeColor", { Saturation = 0.12, Contrast = 0.06, Brightness = 0.01 })
end

return Lights
