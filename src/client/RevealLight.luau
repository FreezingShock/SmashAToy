-- The reveal's own lighting. The prize chamber is lit by its lamps alone: while a toy is on show the
-- arcade's sun, bloom and colour grade are off on this screen, so toys keep their real colours however
-- bright the arcade is set. Put back when the reveal closes. Client only, so nobody else sees it.
local Lighting = game:GetService("Lighting")

local Settings = require(script.Parent.Settings)

local RevealLight = {}

-- a soft even light from everywhere; the chamber's lamps add the shape on top
local SCENE = {
	Ambient = Color3.fromRGB(122, 118, 136),
	OutdoorAmbient = Color3.fromRGB(122, 118, 136),
	Brightness = 0,
	ExposureCompensation = 0,
	EnvironmentDiffuseScale = 0,
	EnvironmentSpecularScale = 0,
}
local EFFECTS = { BloomEffect = true, ColorCorrectionEffect = true, SunRaysEffect = true }

local saved: { [string]: any }? = nil
local muted: { any } = {}
local bloom: any = nil

function RevealLight.on()
	if saved then
		return
	end
	local l = Lighting :: any
	local before = {}
	for key, value in SCENE do
		before[key] = l[key]
		l[key] = value
	end
	saved = before
	for _, effect in Lighting:GetChildren() :: { any } do
		if EFFECTS[effect.ClassName] and effect.Enabled ~= false and effect ~= bloom then
			effect.Enabled = false
			table.insert(muted, effect)
		end
	end
	if not bloom then
		-- only the neon is bright enough to pass this threshold, never the toy
		bloom = Instance.new("BloomEffect")
		bloom.Name = "RevealBloom"
		bloom.Intensity, bloom.Size, bloom.Threshold = 0.2, 14, 2
		bloom.Parent = Lighting
	end
	bloom.Enabled = Settings.on("mood")
end

function RevealLight.off()
	local before = saved
	if not before then
		return
	end
	saved = nil
	for key in SCENE do
		(Lighting :: any)[key] = before[key]
	end
	for _, effect in muted do
		effect.Enabled = true
	end
	table.clear(muted)
	bloom.Enabled = false
end

return RevealLight
