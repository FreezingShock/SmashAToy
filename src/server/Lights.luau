-- The arcade's lighting: an afternoon sky through the skylight, soft purple fill so dark colours stay
-- readable on phones, and a little bloom so the neon glows. The lamps themselves are in Ceiling
-- and Showcase; they are all scaled by LAMPS, the one knob for "too bright" or "too dark".
local Winter = require(game:GetService("ReplicatedStorage").Shared.Winter)

local Lights = {}

-- Roblox adds overlapping lamps together, and rooms have many: keep this well under 1
Lights.LAMPS = 0.4

-- The sun, in two moods. Change Lights.Look to switch.
-- bright: Nate's choice. moody: darker and bluer, so the sun rays stand out more.
Lights.Looks = {
	bright = { Brightness = 2, ClockTime = 14 },
	moody = { Brightness = 0.25, ClockTime = 13.6 },
}
Lights.Look = "bright"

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

-- The only home of the Lighting service's numbers. Never put them in default.project.json too: Rojo
-- lays its own over these while a play test runs.
function Lights.apply(lighting: any)
	-- the Studio map preview passes a stand-in table, so the saved place is never changed
	if typeof(lighting) ~= "Instance" then
		return
	end
	local l = lighting :: Lighting
	-- low, cool fill: the lamps and neon do the lighting, so surfaces keep their shape
	-- in winter it turns from violet to an icy blue, a little brighter, as if snow threw it back
	l.Ambient = if Winter.enabled then Color3.fromRGB(78, 96, 132) else Color3.fromRGB(70, 60, 104)
	l.OutdoorAmbient = if Winter.enabled then Color3.fromRGB(96, 116, 150) else Color3.fromRGB(80, 72, 116)
	-- an afternoon sun, high enough to shine down through the skylights: the sun rays follow it.
	-- The roof casts no shadow, so its light lands on every floor
	local look = Lights.Looks[Lights.Look]
	l.ClockTime = look.ClockTime
	l.Brightness = look.Brightness
	l.GeographicLatitude = 0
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
