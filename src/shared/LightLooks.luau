-- Pure: every number of the game's lighting, as whole looks. A look is all of it at once: the sun and
-- fill (Lighting), haze (Atmosphere), color grade, bloom, lens blur and sun glare, and what light falls on: the
-- building's paint and its lamps. server/Lights and the builders lay down the light, paint and lamps for everyone;
-- client/Atmosphere and GodRays the rest, on each screen, as the "mood" setting allows.
-- In a Studio play test `Kit.run({ { "light", "lantern" } })` on the client tries one on (client/LightTry).
local SkyIds = require(script.Parent.SkyIds) :: { [string]: number }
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
	shafts: Shafts, -- the drawn light under the skylights (client/GodRays)
	sky: string?, -- one of our own skies (art/sky) over the glass; none is Roblox's clouds
	lamps: number, -- how strong the ceiling lamps and spotlights are
	paint: { [string]: Color3 }, -- the building's own colors. No light shows on black, so a look brings its paint
}
export type Shafts = { color: Color3, strength: number?, wide: number?, moon: boolean? } -- `moon`: moonlight, at night

-- What walls, floors and ceilings are painted the rest of the year. The builders name these colors; `paint`
-- swaps them for the look's. Never two alike in one look: LightTry tells them apart by color.
local PAINT = {
	slab = rgb(34, 29, 66), -- the ceiling
	beam = rgb(74, 55, 128), -- its beams, trusses and coffers
	frame = rgb(24, 24, 38),
	lampWarm = rgb(255, 238, 214),
	lampCool = rgb(214, 224, 255),
	brick = rgb(72, 50, 112),
	panel = rgb(94, 66, 146), -- padded panels high on the walls
	field = rgb(40, 35, 64):Lerp(rgb(72, 50, 112), 0.5), -- the wall behind them
	metal = rgb(40, 35, 64), -- skirting, rails and pilasters
	cap = rgb(128, 118, 170),
	carpet = rgb(46, 34, 92),
	tiles = rgb(96, 86, 138), -- the hall's floor
	roomTiles = rgb(104, 94, 136), -- an Arcade's
	wall = rgb(46, 40, 88),
}
LightLooks.Paint = PAINT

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
	shafts = { color = rgb(255, 212, 146) },
	lamps = 0.4, -- Roblox adds overlapping lamps together, and rooms have many: keep this well under 1
	paint = PAINT,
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

-- Winter's first light (2026-12-24): the usual one turned blue. The switch back: `LightLooks.Winter`.
local before = LightLooks.from(usual, {
	light = { Ambient = rgb(78, 96, 132), OutdoorAmbient = rgb(96, 116, 150) },
	hall = { tint = rgb(232, 244, 255), haze = rgb(120, 160, 210), density = 0.22, saturation = 0.18, contrast = 0.1 },
})

-- What the winter looks share: a building light enough to show its shape, no lens blur, and an Arcade that keeps a
-- touch of its own color.
local winter = LightLooks.from(before, {
	light = { EnvironmentSpecularScale = 0.7, EnvironmentDiffuseScale = 0.25 }, -- ice, baubles and trim catch the sky
	accent = 0.04,
	depth = false,
})

LightLooks.Looks = {
	usual = usual,
	before = before,
	-- A clear blue morning: ice blue walls, snow white beams, pale sun. No haze, or the sky over the glass turns white
	clear = LightLooks.from(winter, {
		light = {
			Ambient = rgb(100, 118, 150),
			OutdoorAmbient = rgb(124, 148, 190),
			Brightness = 2.3,
			ClockTime = 9.9,
			ExposureCompensation = -0.1,
			ShadowSoftness = 0.15,
			ColorShift_Top = rgb(12, 9, 0),
			ColorShift_Bottom = rgb(0, 12, 36),
		},
		hall = { tint = rgb(246, 251, 255), haze = rgb(168, 206, 248), density = 0.12, saturation = 0.14, contrast = 0.1 },
		air = { Haze = 0, Glare = 0, Offset = 0.25, Decay = rgb(110, 150, 214), StartDistance = 50 },
		bloom = { Intensity = 0.22, Size = 18, Threshold = 2.8 },
		shafts = { color = rgb(214, 234, 255), strength = 0.5, wide = 0.4 },
		paint = {
			slab = rgb(120, 160, 208), beam = rgb(226, 238, 250), frame = rgb(70, 96, 140),
			lampWarm = rgb(255, 244, 226), lampCool = rgb(222, 238, 255),
			brick = rgb(96, 134, 190), panel = rgb(142, 178, 222), field = rgb(92, 126, 180),
			metal = rgb(62, 88, 136), cap = rgb(216, 230, 246), carpet = rgb(58, 92, 150),
			tiles = rgb(128, 162, 204), roomTiles = rgb(138, 172, 212), wall = rgb(72, 104, 158),
		},
	}),
	-- Nate leans towards this one (2026-12-26). Its walls and roof are still near black: the takes below mend that
	dusk = LightLooks.from(before, {
		light = {
			Ambient = rgb(84, 98, 146),
			OutdoorAmbient = rgb(92, 110, 166),
			Brightness = 1.2,
			ExposureCompensation = 0,
			EnvironmentSpecularScale = 0.7,
			EnvironmentDiffuseScale = 0.25,
			ShadowSoftness = 0.35,
			ColorShift_Top = rgb(0, 6, 24),
			ColorShift_Bottom = rgb(8, 0, 30),
		},
		hall = { tint = rgb(240, 246, 255), haze = rgb(104, 132, 204), density = 0.26, saturation = 0.16, contrast = 0.06 },
		accent = 0.04,
		air = { Haze = 1.8, Glare = 0, Decay = rgb(70, 70, 150), StartDistance = 30 },
		bloom = { Intensity = 0.5, Size = 40, Threshold = 1.9 },
		depth = false,
		rays = { Intensity = 0.04, Spread = 0.6 },
	}),
	-- Dusk, take one: the last blue daylight. In use: in Studio the only take better than `before` at a glance, on a
	-- phone too (2026-12-26). The other two left the floors dim; they stay until Nate has seen them
	bluehour = LightLooks.from(winter, {
		light = {
			Ambient = rgb(94, 108, 152),
			OutdoorAmbient = rgb(106, 124, 176),
			Brightness = 1.2,
			ExposureCompensation = 0,
			ShadowSoftness = 0.3,
			ColorShift_Top = rgb(0, 6, 24),
			ColorShift_Bottom = rgb(8, 0, 30),
		},
		-- hardly any contrast: it takes the same step off every dark color, and that was half of the black roof
		hall = { tint = rgb(240, 246, 255), haze = rgb(96, 130, 210), density = 0.18, saturation = 0.12, contrast = 0.02 },
		air = { Haze = 0.3, Glare = 0, Offset = 0.2, Decay = rgb(70, 80, 160), StartDistance = 40 },
		bloom = { Intensity = 0.45, Size = 32, Threshold = 2 },
		sky = "dusk",
		shafts = { color = rgb(176, 206, 255), strength = 0.6, wide = 0.5 },
		lamps = 0.6,
		paint = {
			slab = rgb(126, 144, 204), beam = rgb(176, 196, 240), frame = rgb(44, 54, 96),
			lampWarm = rgb(255, 208, 146), lampCool = rgb(255, 222, 172),
			brick = rgb(96, 116, 182), panel = rgb(122, 146, 208), field = rgb(104, 124, 186),
			metal = rgb(82, 98, 156), cap = rgb(168, 190, 236), carpet = rgb(52, 66, 124),
			tiles = rgb(84, 108, 172), roomTiles = rgb(90, 114, 178), wall = rgb(86, 104, 164),
		},
	}),
	-- Take two, night. Roblox dims any sky picture at night, so ours is almost black here: stars and moonlight through the glass, and amber lamps, fairy lights and neon for the rest
	moonlight = LightLooks.from(winter, {
		light = {
			Ambient = rgb(60, 70, 122),
			OutdoorAmbient = rgb(70, 84, 146),
			Brightness = 1.3,
			ClockTime = 22,
			ExposureCompensation = 0,
			ShadowSoftness = 0.3,
			ColorShift_Bottom = rgb(6, 0, 28),
		},
		hall = { tint = rgb(238, 242, 255), haze = rgb(58, 74, 148), density = 0.18, saturation = 0.18, contrast = 0.06 },
		air = { Haze = 0, Glare = 0, Offset = 0.25, Decay = rgb(40, 44, 110), StartDistance = 40 },
		bloom = { Intensity = 0.55, Size = 36, Threshold = 1.6 },
		sky = "night",
		shafts = { color = rgb(150, 182, 255), strength = 0.6, wide = 0.6, moon = true },
		lamps = 1,
		paint = {
			slab = rgb(40, 52, 112), beam = rgb(82, 104, 182), frame = rgb(22, 26, 52),
			lampWarm = rgb(255, 186, 98), lampCool = rgb(255, 206, 140),
			brick = rgb(58, 68, 134), panel = rgb(76, 86, 162), field = rgb(50, 58, 116),
			metal = rgb(42, 48, 94), cap = rgb(122, 142, 208), carpet = rgb(34, 40, 92),
			tiles = rgb(64, 78, 140), roomTiles = rgb(68, 84, 148), wall = rgb(44, 50, 102),
		},
	}),
	-- Take three: the arcade's own violet, a step lighter, under strong amber lamps. Cool shade against warm light
	lantern = LightLooks.from(winter, {
		light = {
			Ambient = rgb(84, 72, 130),
			OutdoorAmbient = rgb(98, 84, 152),
			Brightness = 0.9,
			ClockTime = 21,
			ExposureCompensation = 0,
			ShadowSoftness = 0.4,
			ColorShift_Bottom = rgb(14, 0, 30),
		},
		hall = { tint = rgb(248, 241, 255), haze = rgb(112, 84, 168), density = 0.18, saturation = 0.16, contrast = 0.06 },
		air = { Haze = 0, Glare = 0, Offset = 0.25, Decay = rgb(70, 44, 116), StartDistance = 40 },
		bloom = { Intensity = 0.5, Size = 36, Threshold = 1.8 },
		sky = "night",
		shafts = { color = rgb(200, 178, 255), strength = 0.55, wide = 0.5, moon = true },
		lamps = 1.1,
		paint = {
			slab = rgb(76, 60, 132), beam = rgb(136, 108, 204), frame = rgb(40, 32, 66),
			lampWarm = rgb(255, 176, 88), lampCool = rgb(255, 198, 122),
			brick = rgb(100, 72, 150), panel = rgb(126, 94, 186), field = rgb(82, 62, 132),
			metal = rgb(66, 54, 108), cap = rgb(172, 152, 220), carpet = rgb(64, 46, 116),
			tiles = rgb(112, 96, 164), roomTiles = rgb(118, 102, 170), wall = rgb(70, 56, 122),
		},
	}),
} :: { [string]: Look }

local CLOUDS = "rbxassetid://6444884337"
-- Roblox's sun: its picture and width in degrees. client/DayNight draws it over the day's sky
LightLooks.Sun = { picture = "rbxassetid://6196665106", degrees = 11 }
local SKY = {
	SkyboxBk = CLOUDS, SkyboxDn = "rbxassetid://6444884785", SkyboxFt = CLOUDS, SkyboxLf = CLOUDS, SkyboxRt = CLOUDS,
	SkyboxUp = "rbxassetid://6412503613", CelestialBodiesShown = true, SunAngularSize = LightLooks.Sun.degrees, MoonAngularSize = 11, StarCount = 3000,
	SunTextureId = LightLooks.Sun.picture, MoonTextureId = "rbxassetid://6444320592",
}

-- The six pictures of a look's own sky by Sky property; nil without one, or while one is not uploaded yet
function LightLooks.faces(look: Look): { [string]: string }?
	if not look.sky then
		return nil
	end
	local faces = {}
	for _, face in { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" } do
		local id = SkyIds[`{look.sky}_{string.lower(face)}`] or 0
		if id == 0 then
			return nil
		end
		faces["Skybox" .. face] = "rbxassetid://" .. id
	end
	return faces
end

-- the Sky's properties: Roblox's clouds, or `faces` in their place
function LightLooks.sky(faces: { [string]: string }?): { [string]: any }
	local out: any = table.clone(SKY)
	for key, id in faces or {} do
		out[key] = id
	end
	out.CelestialBodiesShown = faces == nil -- a sky of our own has the stars in its picture
	return out
end

LightLooks.Usual = "usual"
LightLooks.Winter = "bluehour" -- "before" brings the first winter light back

function LightLooks.current(): Look
	return LightLooks.Looks[if Winter.enabled then LightLooks.Winter else LightLooks.Usual]
end

local names: { [string]: string } = {}
for name, color in PAINT do
	names[color:ToHex()] = name
end

-- The look's color for one of the building's; any other color comes back as it is.
-- Call it while building, not at the top of a file: a test may turn winter off first.
function LightLooks.paint(color: Color3): Color3
	local name = names[color:ToHex()]
	return if name then LightLooks.current().paint[name] else color
end

return LightLooks
