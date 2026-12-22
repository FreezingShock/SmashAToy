-- The arcade's lighting: a dusk sky through the skylight, soft purple fill so dark colours stay
-- readable on phones, and a little bloom so the neon glows. The lamps themselves are in Ceiling
-- and Showcase; they are all scaled by LAMPS, the one knob for "too bright" or "too dark".
local Lights = {}

-- Roblox adds overlapping lamps together, and rooms have many: keep this well under 1
Lights.LAMPS = 0.4

local BLOOM = "ArcadeBloom"

-- A new place brings its own bloom, colour grade and haze. Stacked on ours they wash the
-- screen out, so anything of those kinds that is not ours is switched off.
local function clearOthers(lighting: Instance)
	for _, child in lighting:GetChildren() do
		if (child:IsA("BloomEffect") and child.Name ~= BLOOM) or (child:IsA("ColorCorrectionEffect") and child.Name ~= "MoodColor") then
			(child :: any).Enabled = false
		elseif child:IsA("SunRaysEffect") then
			child.Enabled = false
		elseif child:IsA("Atmosphere") and child.Name ~= "ArcadeHaze" then
			child:Destroy()
		end
	end
end

function Lights.apply(lighting: any)
	-- the Studio map preview passes a stand-in table, so the saved place is never changed
	if typeof(lighting) ~= "Instance" then
		return
	end
	local l = lighting :: Lighting
	l.Ambient = Color3.fromRGB(78, 70, 108)
	l.OutdoorAmbient = Color3.fromRGB(86, 80, 118)
	l.ClockTime = 18.2
	-- the roof casts no shadow, so sunlight lands on every floor: keep it faint
	l.Brightness = 0.8
	l.ExposureCompensation = -0.15
	l.EnvironmentSpecularScale = 0.2
	l.EnvironmentDiffuseScale = 0.2

	clearOthers(l)
	local bloom: any = l:FindFirstChild(BLOOM) or Instance.new("BloomEffect")
	bloom.Name = BLOOM
	bloom.Intensity = 0.25
	bloom.Size = 16
	bloom.Threshold = 2
	bloom.Parent = l
end

return Lights
