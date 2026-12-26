-- The arcade's lighting: an afternoon sky through the skylight, soft fill so dark colours stay
-- readable on phones, and a little bloom so the neon glows. The numbers are in shared/LightLooks. The lamps
-- themselves are in Ceiling and Showcase; they are all scaled by LAMPS, the one knob for "too bright" or "too dark".
local LightLooks = require(game:GetService("ReplicatedStorage").Shared.LightLooks)

local Lights = {}

Lights.LAMPS = LightLooks.Looks.usual.lamps -- the look's, once `apply` has run

local BLOOM, SKY = "ArcadeBloom", "ArcadeSky"

-- A new place brings its own bloom, colour grade and haze. Stacked on ours they wash the
-- screen out, so anything of those kinds that is not ours is switched off.
local function clearOthers(lighting: Instance)
	for _, child in lighting:GetChildren() do
		if (child:IsA("BloomEffect") and child.Name ~= BLOOM) or (child:IsA("ColorCorrectionEffect") and child.Name ~= "MoodColor") then
			(child :: any).Enabled = false
		elseif child:IsA("SunRaysEffect") and child.Name ~= "ArcadeRays" then
			child.Enabled = false
		elseif child:IsA("Sky") and child.Name ~= SKY then
			child:Destroy() -- of two skies Roblox picks one by itself
		elseif child:IsA("Atmosphere") and child.Name ~= "ArcadeHaze" then
			child:Destroy()
		end
	end
end

-- LightLooks is the only home of the Lighting service's numbers. Never put them in default.project.json too:
-- Rojo lays its own over these while a play test runs.
function Lights.apply(lighting: any)
	-- the Studio map preview passes a stand-in table, so the saved place is never changed
	if typeof(lighting) ~= "Instance" then
		return
	end
	local look = LightLooks.current()
	Lights.LAMPS = look.lamps
	for key, value in look.light do
		lighting[key] = value
	end

	clearOthers(lighting)
	local sky: any = lighting:FindFirstChild(SKY) or Instance.new("Sky")
	sky.Name = SKY
	-- always Roblox's clouds here: client/Atmosphere hangs the look's own sky once its pictures are in
	for key, value in LightLooks.sky() do
		sky[key] = value
	end
	sky.Parent = lighting
	local bloom: any = lighting:FindFirstChild(BLOOM) or Instance.new("BloomEffect")
	bloom.Name = BLOOM
	for key, value in look.bloom do
		bloom[key] = value
	end
	bloom.Parent = lighting
end

return Lights
