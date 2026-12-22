-- The arcade's lighting: an afternoon sky through the skylight, soft purple fill so dark colours stay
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
	-- low, cool fill: the lamps and neon do the lighting, so surfaces keep their shape
	l.Ambient = Color3.fromRGB(70, 60, 104)
	l.OutdoorAmbient = Color3.fromRGB(80, 72, 116)
	-- an afternoon sun, high enough to shine down through the skylights: the sun rays follow it
	l.ClockTime = 13.6
	l.GeographicLatitude = 0
	-- the roof casts no shadow, so sunlight lands on every floor: keep it faint
	l.Brightness = 0.25
	l.ExposureCompensation = -0.15
	-- enough reflection for the metal trim and tiles to catch the light
	l.EnvironmentSpecularScale = 0.45
	l.EnvironmentDiffuseScale = 0.1

	clearOthers(l)
	local bloom: any = l:FindFirstChild(BLOOM) or Instance.new("BloomEffect")
	bloom.Name = BLOOM
	bloom.Intensity = 0.35
	bloom.Size = 24 -- wide, so neon seems to light the air round it
	bloom.Threshold = 2
	bloom.Parent = l
end

return Lights
