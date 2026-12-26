-- Lighting of its own for a place only this player is in: the claw's prize chamber, and the rebirth
-- area. While it is on, the arcade's sun, haze, bloom and color grade are off on this screen. `off`
-- puts back exactly what was there. Client only, so nobody else sees it.
local Lighting = game:GetService("Lighting")

local Atmosphere = require(script.Parent.Atmosphere)
local Settings = require(script.Parent.Settings)

local RevealLight = {}

type Scene = { light: { [string]: any }, bloom: { [string]: any }, clear: boolean?, grade: { [string]: any }? }

RevealLight.Scenes = {
	-- a soft even light from everywhere, so toys keep their real colors; the chamber's lamps add the shape on top
	reveal = {
		light = {
			Ambient = Color3.fromRGB(122, 118, 136),
			OutdoorAmbient = Color3.fromRGB(122, 118, 136),
			Brightness = 0,
			ExposureCompensation = 0,
			EnvironmentDiffuseScale = 0,
			EnvironmentSpecularScale = 0,
		},
		-- only the neon is bright enough to pass this threshold, never the toy
		bloom = { Intensity = 0.2, Size = 14, Threshold = 2 },
	},
	-- Space: no sun and no sky to reflect, so what is black stays black. The fog takes what is far
	-- away. It is Lighting's own fog: an Atmosphere mixes daylight into its color, and the black turned
	-- grey in Studio. The bloom makes a sun of the galaxy's white middle, and little else.
	space = {
		light = {
			Ambient = Color3.fromRGB(62, 50, 104),
			OutdoorAmbient = Color3.fromRGB(62, 50, 104),
			Brightness = 0,
			ExposureCompensation = 0,
			EnvironmentDiffuseScale = 0,
			EnvironmentSpecularScale = 0,
			GlobalShadows = false,
			FogColor = Color3.fromRGB(3, 1, 9),
			FogStart = 70,
			FogEnd = 1000,
		},
		clear = true, -- the arcade's haze goes away meanwhile
		bloom = { Intensity = 0.55, Size = 32, Threshold = 1.35 },
		grade = { Contrast = 0.14, Saturation = 0.12, TintColor = Color3.fromRGB(238, 232, 255) },
	},
} :: { [string]: Scene }

local EFFECTS = { BloomEffect = true, ColorCorrectionEffect = true, SunRaysEffect = true }

local saved: { [string]: any }? = nil
local muted: { any } = {}
local made: { Instance } = {}
local glow: BloomEffect? = nil -- of a scene that is over
local glowed = 0

local function add(class: string, values: { [string]: any })
	local effect = Instance.new(class) :: any
	effect.Name = "Scene" .. class
	for key, value in values do
		effect[key] = value
	end
	effect.Parent = Lighting
	table.insert(made, effect)
end

function RevealLight.on(name: string?)
	RevealLight.off()
	Atmosphere.lend(true)
	local scene = RevealLight.Scenes[name or "reveal"]
	local l = Lighting :: any
	local before = {}
	for key, value in scene.light do
		before[key] = l[key]
		l[key] = value
	end
	saved = before
	for _, effect in Lighting:GetChildren() :: { any } do
		if EFFECTS[effect.ClassName] and effect.Enabled ~= false then
			effect.Enabled = false
			table.insert(muted, effect)
		end
	end
	Atmosphere.hold(scene.clear == true)
	if Settings.on("mood") then
		add("BloomEffect", scene.bloom)
		if scene.grade then
			add("ColorCorrectionEffect", scene.grade)
		end
	end
end

-- how much of the glow is left after `off(true)`: 1 is all of it, 0 ends it
function RevealLight.linger(amount: number)
	if glow then
		glow.Intensity = glowed * math.clamp(amount, 0, 1)
		if amount <= 0 then
			glow:Destroy()
			glow = nil
		end
	end
end

-- `keepGlow` leaves the scene's bloom on for `linger` to fade, so light that is in view does not jump
function RevealLight.off(keepGlow: boolean?)
	RevealLight.linger(0)
	local before = saved
	if not before then
		return
	end
	saved = nil
	for key, value in before do
		(Lighting :: any)[key] = value
	end
	for _, effect in muted do
		effect.Enabled = true
	end
	table.clear(muted)
	for _, effect in made do
		if keepGlow and effect:IsA("BloomEffect") then
			glow, glowed = effect, effect.Intensity
		else
			effect:Destroy()
		end
	end
	table.clear(made)
	Atmosphere.hold(false)
	Atmosphere.lend(false)
end

return RevealLight
