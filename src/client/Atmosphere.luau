-- The arcade's mood, on this player's screen only: haze, a colour grade that shifts from area
-- to area, lens effects, floating dust, the coloured accent lights and the light shafts. The "mood" setting turns
-- it all off for slower phones. The numbers are in shared/LightLooks; server/Lights sets the base lighting.
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapLayout"))
local ArcadeColors = require(ReplicatedStorage.Shared.ArcadeColors)
local DaySky = require(ReplicatedStorage.Shared.DaySky)
local LightLooks = require(ReplicatedStorage.Shared.LightLooks)
local Winter = require(ReplicatedStorage.Shared.Winter)
local Settings = require(script.Parent.Settings)

local Atmosphere = {}

type Mood = LightLooks.Mood

local WHITE = Color3.new(1, 1, 1)
local SHOP: Mood = { tint = Color3.fromRGB(255, 244, 230), haze = Color3.fromRGB(170, 120, 110), density = 0.16, saturation = 0.1, contrast = 0.05, brightness = 0 }

local look = LightLooks.current()
local rooms: { Mood } = {}

local function roomMood(accent: Color3): Mood
	local hall = look.hall
	if look.accent then
		return {
			tint = hall.tint:Lerp(accent, look.accent),
			haze = hall.haze:Lerp(accent, 0.2),
			density = hall.density * 0.8,
			saturation = hall.saturation,
			contrast = hall.contrast,
			brightness = hall.brightness,
		}
	end
	return {
		tint = WHITE:Lerp(accent, 0.07),
		haze = accent:Lerp(Color3.fromRGB(60, 45, 110), 0.65),
		density = 0.16,
		saturation = 0.12,
		contrast = 0.1,
		brightness = 0,
	}
end

-- the mood of the area around a point
local function moodAt(position: Vector3): Mood
	if math.abs(position.Z) > Layout.hall.concourseHalfWidth then
		local best, near = 1, math.huge
		for i, room in Layout.rooms do
			local d = math.abs(room.x - position.X) + math.abs(room.z - position.Z)
			if d < near then
				best, near = i, d
			end
		end
		return rooms[best]
	end
	for _, spec in Layout.hallItems do
		if (spec.kind == "shop" or spec.kind == "display") and math.abs(position.X - spec.x) <= spec.w / 2 and math.abs(position.Z - spec.z) <= spec.d / 2 then
			return SHOP
		end
	end
	return look.hall
end

local haze: any, grade: any, depth: any, rays: any, dust: any, emitter: any
local shown: Mood? = nil -- the mood on screen, once it has faded in all the way
local hour: DaySky.Light? = nil -- how the time of day bends the light (client/DayNight)
local daily: { [string]: string }? = nil -- the time of day's sky, while one is up
local sunny = 0 -- how much of the sun the day's sky shows
local lent = false -- a scene of its own holds the lighting (client/RevealLight)
local held = false -- a place with a fog of its own is on screen

local function lights(on: boolean)
	for _, light in CollectionService:GetTagged("MoodLight") do
		(light :: any).Enabled = on
	end
end

-- Shadow-casting lamps are the costly ones; they follow the "World shadows" setting
local function shadows()
	for _, light in CollectionService:GetTagged("ShadowLight") do
		(light :: any).Shadows = Settings.on("shadows")
	end
end

local function apply()
	local on = Settings.on("mood")
	local bloom = Lighting:FindFirstChild("ArcadeBloom") :: any
	if bloom then
		bloom.Enabled = on
	end
	grade.Enabled = on
	depth.Enabled = on and look.depth ~= nil
	rays.Enabled = on and (look.rays ~= nil or sunny > 0)
	haze.Parent = if on and not held then Lighting else nil
	emitter.Rate = if on then (if Winter.enabled then 4 else 14) * Settings.get("particles") else 0 -- snow falls in winter
	lights(on)
end

local function fill(into: any, values: { [string]: any }?)
	for key, value in values or {} do
		if key == "StartDistance" then
			-- new to Roblox: an app that does not have it yet starts its haze at the camera instead
			pcall(function()
				into[key] = value
			end)
		else
			into[key] = value
		end
	end
end

local function times(a: Color3, b: Color3): Color3
	return Color3.new(math.min(1, a.R * b.R), math.min(1, a.G * b.G), math.min(1, a.B * b.B))
end

-- a look tried on in Studio keeps its own light, whatever the hour
local function hourly(): DaySky.Light?
	return if look == LightLooks.current() then hour else nil
end

local function tinted(tint: Color3): Color3
	local now = hourly()
	return if now then times(tint, now.tint) else tint
end

local function show(mood: Mood)
	grade.TintColor, grade.Saturation, grade.Contrast, grade.Brightness = tinted(mood.tint), mood.saturation, mood.contrast, mood.brightness
	haze.Color, haze.Density = mood.haze, mood.density
end

local function lay()
	for i in Layout.rooms do
		rooms[i] = roomMood(ArcadeColors.of(i))
	end
	fill(haze, look.air)
	fill(depth, look.depth)
	fill(rays, look.rays)
	shown = nil
end

local function effect(class: string, name: string): any
	local made: any = Lighting:FindFirstChild(name) or Instance.new(class)
	made.Name = name
	made.Parent = Lighting
	return made
end

local SKY_TRIES, SKY_WAIT = 3, 10

-- The look's own sky goes up only when all six faces have arrived. A face that is refused or slow would be a black
-- hole over the glass roof, so until then, or for good, the clouds stay. `OwnSky` on Lighting tells Studio which it is
local function hangSky()
	local wanted = look
	task.spawn(function()
		local sky = Lighting:WaitForChild("ArcadeSky", 60)
		if not sky or look ~= wanted or daily then
			return
		end
		fill(sky, LightLooks.sky())
		Lighting:SetAttribute("OwnSky", false)
		local faces = LightLooks.faces(wanted)
		if not faces then
			return
		end
		-- Asked for as a Sky: a sky's picture asked for by its bare id answers Failure though it draws (Studio, 2026-12-26)
		local ask = Instance.new("Sky")
		fill(ask, faces)
		for try = 1, SKY_TRIES do
			local missing = {}
			for _, id in faces do
				missing[string.match(id, "%d+")] = true
			end
			pcall(function()
				ContentProvider:PreloadAsync({ ask }, function(id: string, status: Enum.AssetFetchStatus)
					if status == Enum.AssetFetchStatus.Success then
						missing[string.match(id, "%d+") or ""] = nil
					end
				end)
			end)
			if look ~= wanted or daily then
				return
			end
			if next(missing) == nil then
				fill(sky, LightLooks.sky(faces))
				Lighting:SetAttribute("OwnSky", true)
				return
			end
			if try < SKY_TRIES then
				task.wait(SKY_WAIT * try)
			end
		end
	end)
end

-- the glare round the sun and, for glass, the real sun behind the cubes, as far as the sun is out
local GLARE = { Intensity = 0.04, Spread = 0.6 }
local function sunlit()
	if not look.rays then
		rays.Intensity, rays.Spread = GLARE.Intensity * sunny, GLARE.Spread
		rays.Enabled = sunny > 0 and Settings.on("mood")
	end
	local sky = Lighting:FindFirstChild("ArcadeSky") :: any
	if sky and daily then
		sky.CelestialBodiesShown, sky.StarCount, sky.SunAngularSize = sunny > 0, 0, LightLooks.Sun.degrees * sunny
	end
end

-- The day's sky (client/DayNight) puts its picture on the real sky too, which shows in glass and on metal. Call it
-- only while the cubes hide the change; nil hangs the look's own sky again
function Atmosphere.behind(faces: { [string]: string }?)
	daily = faces
	local sky = Lighting:FindFirstChild("ArcadeSky")
	if faces and sky then
		fill(sky, LightLooks.sky(faces))
		sunlit()
	elseif not faces then
		hangSky()
	end
end

-- Another look, on this screen only and base lighting included: for comparing them in Studio
function Atmosphere.wear(another: LightLooks.Look)
	look = another
	fill(Lighting, look.light)
	fill(Lighting:FindFirstChild("ArcadeBloom"), look.bloom)
	hangSky()
	lay()
	apply()
	if hour then
		Atmosphere.day(hour)
	end
end

function Atmosphere.init()
	haze = Instance.new("Atmosphere")
	haze.Name = "ArcadeHaze"
	grade = effect("ColorCorrectionEffect", "MoodColor")
	depth = effect("DepthOfFieldEffect", "DepthOfField")
	rays = effect("SunRaysEffect", "ArcadeRays")
	lay()
	hangSky()
	show(look.hall)

	-- an unseen box of slow glowing motes that travels with the player
	dust = Instance.new("Part")
	dust.Name = "DustMotes"
	dust.Anchored = true
	dust.CanCollide = false
	dust.CanQuery = false
	dust.CanTouch = false
	dust.CastShadow = false
	dust.Transparency = 1
	dust.Size = Vector3.new(56, 16, 56)
	emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 225, 250), Color3.fromRGB(170, 220, 255))
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new(0.14)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(5, 9)
	emitter.Speed = NumberRange.new(0.15, 0.5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = dust
	dust.Parent = Workspace

	-- lights that stream in or are rebuilt later follow the setting too
	CollectionService:GetInstanceAddedSignal("MoodLight"):Connect(function(light)
		(light :: any).Enabled = Settings.on("mood")
	end)
	CollectionService:GetInstanceAddedSignal("ShadowLight"):Connect(function(light)
		(light :: any).Shadows = Settings.on("shadows")
	end)
	Settings.changed(function(id)
		if id == "mood" or id == "particles" then
			apply()
		elseif id == "shadows" then
			shadows()
		end
	end)
	apply()
	shadows()
end

-- The haze leaves the screen while another place brings its own: two of them would fight.
function Atmosphere.hold(on: boolean)
	held = on
	if haze then
		haze.Parent = if Settings.on("mood") and not held then Lighting else nil
	end
end

-- The time of day, on this screen: the look's own fill light, sun and tint, multiplied. A small step each time
function Atmosphere.day(light: DaySky.Light)
	hour = light
	local now = hourly()
	if not now or lent then
		return
	end
	local l: any, own = Lighting, look.light
	l.Ambient, l.OutdoorAmbient = times(own.Ambient, now.shade), times(own.OutdoorAmbient, now.shade)
	l.Brightness = own.Brightness * now.sun
	if shown then
		grade.TintColor = tinted(shown.tint)
	end
end

-- How much of the sun is out in the day's sky, 0 to 1
function Atmosphere.sun(much: number)
	much = math.floor(much * 20 + 0.5) / 20
	if much == sunny then
		return
	end
	sunny = much
	if not lent then
		sunlit()
	end
end

-- A scene with lighting of its own begins or ends. It puts back what it found, so the hour is laid on again
function Atmosphere.lend(on: boolean)
	lent = on
	if not on and hour then
		Atmosphere.day(hour)
		sunlit()
	end
end

local FADE = 2.5 -- seconds until what is left of the change cannot be seen
local last = os.clock()
local fading: Mood? = nil
local faded = 0

function Atmosphere.update()
	local now = os.clock()
	local ease = 1 - math.exp(-3 * math.clamp(now - last, 0, 0.1))
	local before = last
	last = now

	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: any
	local position: Vector3 = if root then root.Position else Workspace.CurrentCamera.CFrame.Position
	local mood = moodAt(position)

	-- once a mood has faded in there is nothing to send until you walk somewhere else
	if mood ~= shown then
		grade.TintColor = grade.TintColor:Lerp(tinted(mood.tint), ease)
		grade.Saturation += (mood.saturation - grade.Saturation) * ease
		grade.Contrast += (mood.contrast - grade.Contrast) * ease
		grade.Brightness += (mood.brightness - grade.Brightness) * ease
		haze.Color = haze.Color:Lerp(mood.haze, ease)
		haze.Density += (mood.density - haze.Density) * ease
		if fading ~= mood then
			fading, faded = mood, 0
		end
		faded += now - before
		if faded > FADE then
			show(mood)
			shown = mood
		end
	end
	dust.CFrame = CFrame.new(position.X, 11, position.Z)
end

return Atmosphere
