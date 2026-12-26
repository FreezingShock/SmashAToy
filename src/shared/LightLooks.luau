-- Pure: every number of the game's lighting, as whole looks. A look is all of it at once: the sun and
-- fill (Lighting), haze (Atmosphere), color grade, bloom, lens blur and sun glare. server/Lights lays the
-- first part down for everyone; client/Atmosphere the rest, on each screen, as the "mood" setting allows.
-- In a Studio play test `Kit.run({ { "light", "golden" } })` on the client tries one on (DevClient).
local Winter = require(script.Parent.Winter)

local LightLooks = {}

local rgb = Color3.fromRGB

-- how an area is tinted. Tints stay close to white, so toys, rarity colors and text keep their own colors
export type Mood = { tint: Color3, haze: Color3, density: number, saturation: number, contrast: number, brightness: number }
export type Look = {
	light: { [string]: any }, -- Lighting's own properties
	hall: Mood,
	accent: number?, -- how far an Arcade's own color tints the hall's mood; without it Arcades keep the usual moods
	air: { [string]: any }, -- Atmosphere, the same in every area
	bloom: { [string]: any },
	depth: { [string]: any }?, -- lens blur; none means no blur, which is also one pass less to draw
	rays: { [string]: any }?, -- glare round the sun, where the glass roof shows it
}

local SUN = { Brightness = 2, ClockTime = 14 } -- high enough to shine down through the skylights: the sun rays follow it

-- The rest of the year. Nate chose this bright sun over a dimmer, bluer one (2026-12-22).
local usual: Look = {
	light = {
		-- low, cool fill: the lamps and neon do the lighting, so surfaces keep their shape
		Ambient = rgb(70, 60, 104),
		OutdoorAmbient = rgb(80, 72, 116),
		Brightness = SUN.Brightness,
		ClockTime = SUN.ClockTime,
		GeographicLatitude = 0,
		ExposureCompensation = -0.15,
		-- enough reflection for the metal trim and tiles to catch the light
		EnvironmentSpecularScale = 0.45,
		EnvironmentDiffuseScale = 0.1,
		ShadowSoftness = 0.2,
		ColorShift_Top = rgb(0, 0, 0),
		ColorShift_Bottom = rgb(0, 0, 0),
	},
	hall = { tint = rgb(240, 238, 255), haze = rgb(112, 92, 170), density = 0.2, saturation = 0.16, contrast = 0.12, brightness = 0 },
	air = { Offset = 0, Glare = 0, Haze = 1, Decay = rgb(58, 40, 100), StartDistance = 0 },
	-- wide, so neon seems to light the air round it
	bloom = { Intensity = 0.35, Size = 24, Threshold = 2 },
	depth = { FarIntensity = 0.1, NearIntensity = 0.75, FocusDistance = 0.05, InFocusRadius = 30 },
}

-- a look made from another: only what differs is written down
function LightLooks.from(base: Look, change: any): Look
	local out: any = {}
	for part, values in base :: any do
		out[part] = if type(values) == "table" then table.clone(values) else values
	end
	for part, values in change do
		if type(values) ~= "table" then
			out[part] = if values == false then nil else values
		else
			local into = out[part] or {}
			for key, value in values do
				into[key] = value
			end
			out[part] = into
		end
	end
	return out
end

-- Winter's first light (2026-12-24): the usual one turned blue. Kept to compare with until Nate has picked.
local before = LightLooks.from(usual, {
	light = { Ambient = rgb(78, 96, 132), OutdoorAmbient = rgb(96, 116, 150) },
	hall = { tint = rgb(232, 244, 255), haze = rgb(120, 160, 210), density = 0.22, saturation = 0.18, contrast = 0.1 },
})

-- What the winter looks share. Snow looks like snow when its lit side is white, its shadows are blue and neither
-- is flat grey, so: a stronger sun, blue thrown up from below, more light from the sky, less contrast (which
-- crushed the walls and the roof to black), and a neon glow that leaves white snow alone.
local crisp = LightLooks.from(before, {
	light = {
		Ambient = rgb(98, 112, 140),
		OutdoorAmbient = rgb(122, 140, 172),
		Brightness = 2.5,
		ExposureCompensation = 0,
		EnvironmentSpecularScale = 0.7, -- ice, baubles and metal trim catch the sky
		EnvironmentDiffuseScale = 0.25,
		ShadowSoftness = 0.35,
		ColorShift_Top = rgb(22, 14, 0),
		ColorShift_Bottom = rgb(0, 10, 30),
	},
	hall = { tint = rgb(250, 252, 255), haze = rgb(178, 208, 242), density = 0.2, saturation = 0.1, contrast = 0.05, brightness = 0 },
	accent = 0.04,
	-- the air is clear round you and pales with distance, as on a cold day
	air = { Haze = 1.4, Glare = 0.1, Decay = rgb(96, 122, 176), StartDistance = 30 },
	bloom = { Intensity = 0.3, Size = 30, Threshold = 2.3 },
	depth = false,
	rays = { Intensity = 0.04, Spread = 0.6 },
})

LightLooks.Looks = {
	usual = usual,
	before = before,
	-- a clear winter noon
	crisp = crisp,
	-- low sun: gold on the snow, blue in the shadows
	golden = LightLooks.from(crisp, {
		light = {
			Ambient = rgb(86, 98, 140),
			OutdoorAmbient = rgb(106, 122, 168),
			Brightness = 2.8,
			ClockTime = 14.9,
			ShadowSoftness = 0.45,
			ColorShift_Top = rgb(70, 38, 0),
			ColorShift_Bottom = rgb(0, 10, 40),
		},
		hall = { tint = rgb(255, 249, 242), haze = rgb(226, 200, 204), density = 0.22, saturation = 0.12, contrast = 0.07 },
		air = { Haze = 1.7, Glare = 0.25, Decay = rgb(92, 100, 168) },
		bloom = { Intensity = 0.36, Size = 34, Threshold = 2.2 },
		rays = { Intensity = 0.07, Spread = 0.8 },
	}),
	-- blue dusk: the fairy lights, lamps and neon do the lighting. Still lighter in its shadows than `before`
	dusk = LightLooks.from(crisp, {
		light = {
			Ambient = rgb(84, 98, 146),
			OutdoorAmbient = rgb(92, 110, 166),
			Brightness = 1.2,
			ColorShift_Top = rgb(0, 6, 24),
			ColorShift_Bottom = rgb(8, 0, 30),
		},
		hall = { tint = rgb(240, 246, 255), haze = rgb(104, 132, 204), density = 0.26, saturation = 0.16, contrast = 0.06 },
		air = { Haze = 1.8, Glare = 0, Decay = rgb(70, 70, 150) },
		bloom = { Intensity = 0.5, Size = 40, Threshold = 1.9 },
	}),
} :: { [string]: Look }

LightLooks.Usual = "usual"
LightLooks.Winter = "crisp"

function LightLooks.current(): Look
	return LightLooks.Looks[if Winter.enabled then LightLooks.Winter else LightLooks.Usual]
end

return LightLooks
