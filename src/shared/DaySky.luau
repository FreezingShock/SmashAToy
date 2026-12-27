-- Pure: the day and night sky. Sixteen pictures of Nate's Orvale sky, one for each time of day, each fading
-- into the next. Everyone reads the same clock, so all players see the same sky. client/DayNight draws it.
local DaySkyIds = require(script.Parent.DaySkyIds) :: { [string]: number }

local DaySky = {}

DaySky.enabled = true -- false brings back the one still sky of the look (shared/LightLooks)
DaySky.Length = 1440 -- real seconds in a full day
-- How far the winter light leans with the time of day: 0 leaves it exactly as it is, 1 is the full small shift.
-- Nate likes the winter light (2026-12-26), so the numbers in Light below stay small.
DaySky.Shift = 1

export type Time = {
	name: string, -- of its pictures: art/sky/day/<name>_<face>.jpg
	hour: number,
	halfway: boolean?, -- phones and slow devices leave these out
	bright: boolean?, -- has a second set of pictures, <name>_bright_<face>, shown at `Gain`
	sun: Vector3, -- toward the sun
}
export type Light = { shade: Color3, sun: number, shafts: number, tint: Color3 }

-- Roblox's tone curve ends white at about 220 of 255, which left the day pale beside Orvale's. Lit twice as strongly it
-- reaches about 240. The pictures are made for this number (art/source/sky_day.py)
DaySky.Gain = 2

-- in order of the hour
DaySky.Times = {
	{ name = "midnight", hour = 0, sun = Vector3.new(0, -0.7109, -0.7033) },
	{ name = "midnight_to_dawn", hour = 3.125, halfway = true, sun = Vector3.new(0.7299, -0.4884, -0.4783) },
	{ name = "dawn", hour = 6.25, sun = Vector3.new(0.9987, 0.0024, 0.051) },
	{ name = "dawn_to_morning", hour = 7.375, halfway = true, sun = Vector3.new(0.9617, 0.0849, 0.2606) },
	{ name = "morning", bright = true, hour = 8.5, sun = Vector3.new(0.8473, 0.2578, 0.4644) },
	{ name = "morning_to_noon", bright = true, hour = 10.5, halfway = true, sun = Vector3.new(0.4027, 0.5986, 0.6925) },
	{ name = "noon", bright = true, hour = 12.5, sun = Vector3.new(-0.1316, 0.6889, 0.7128) },
	{ name = "noon_to_afternoon", bright = true, hour = 14, halfway = true, sun = Vector3.new(-0.5352, 0.5223, 0.6639) },
	{ name = "afternoon", bright = true, hour = 15.5, sun = Vector3.new(-0.8458, 0.2531, 0.4696) },
	{ name = "afternoon_to_dusk", hour = 16.5, halfway = true, sun = Vector3.new(-0.9519, 0.0962, 0.2908) },
	{ name = "dusk", hour = 17.5, sun = Vector3.new(-0.9943, 0.009, 0.106) },
	{ name = "dusk_to_evening", hour = 18.25, halfway = true, sun = Vector3.new(-0.9977, -0.0608, -0.0315) },
	{ name = "evening", hour = 19, sun = Vector3.new(-0.9657, -0.1989, -0.1669) },
	{ name = "evening_to_night", hour = 20.5, halfway = true, sun = Vector3.new(-0.7931, -0.4488, -0.4117) },
	{ name = "night", hour = 22, sun = Vector3.new(-0.4998, -0.6328, -0.5914) },
	{ name = "night_to_midnight", hour = 23, halfway = true, sun = Vector3.new(-0.2587, -0.7045, -0.6608) },
} :: { Time }

-- the short list, straight from one main time to the next
DaySky.Fewer = {} :: { Time }
for _, time in DaySky.Times do
	if not time.halfway then
		table.insert(DaySky.Fewer, time)
	end
end

-- Where each face hangs and which way its picture's top points, seen from inside
DaySky.Faces = {
	px = { out = Vector3.new(1, 0, 0), top = Vector3.new(0, 1, 0) },
	nx = { out = Vector3.new(-1, 0, 0), top = Vector3.new(0, 1, 0) },
	py = { out = Vector3.new(0, 1, 0), top = Vector3.new(0, 0, -1) },
	ny = { out = Vector3.new(0, -1, 0), top = Vector3.new(0, 0, 1) },
	pz = { out = Vector3.new(0, 0, 1), top = Vector3.new(0, 1, 0) },
	nz = { out = Vector3.new(0, 0, -1), top = Vector3.new(0, 1, 0) },
}

DaySky.MoonDegrees = 24 -- the width of the moon's picture, its glow included

export type Spot = { x: number, y: number, long: number, wide: number, turn: number }

-- Where a round picture `degrees` wide, seen `toward` there, goes on a face: its middle from the face's middle, right
-- and down, in shares of the face, its length and width, and its turn. A flat face stretches what is off its middle,
-- outward most, so the picture is stretched the other way about and looks round. nil when it does not touch the face.
function DaySky.onFace(face: string, toward: Vector3, degrees: number): Spot?
	local way = DaySky.Faces[face]
	local ahead = toward:Dot(way.out)
	if ahead < 0.3 then
		return nil
	end
	local x, y = toward:Dot(way.out:Cross(way.top)) / ahead / 2, -toward:Dot(way.top) / ahead / 2
	local size = math.tan(math.rad(degrees / 2))
	local long, wide = size / ahead ^ 2, size / ahead
	if math.max(math.abs(x), math.abs(y)) > 0.5 + long / 2 then
		return nil
	end
	return { x = x, y = y, long = long, wide = wide, turn = math.deg(math.atan2(y, x)) }
end

-- The clock ---------------------------------------------------------------------
-- `DayZero` and `DaySpeed` on Workspace, set by the server (Dev's `sky`), move it for everyone in a test.

-- the hour, 0 to 24, at a moment of the server's clock
function DaySky.hour(now: number, zero: number?, speed: number?): number
	return (now - (zero or 0)) / DaySky.Length * 24 * (speed or 1) % 24
end

-- the `zero` that makes it `hour` at `now`
function DaySky.zero(now: number, hour: number, speed: number): number
	-- standing still, the clock reads (now - zero) * 0, so DayHour holds the hour instead
	return if speed == 0 then now else now - hour / 24 * DaySky.Length / speed
end

function DaySky.read(workspace: any): (number, number)
	local held = workspace:GetAttribute("DayHour")
	if held then
		return held % 24, 0
	end
	local speed = workspace:GetAttribute("DaySpeed") or 1
	return DaySky.hour(workspace:GetServerTimeNow(), workspace:GetAttribute("DayZero"), speed), speed
end

-- the picture now, the one it fades into, and how far that fade is, 0 to 1
function DaySky.at(hour: number, times: { Time }?): (Time, Time, number)
	local list = times or DaySky.Times
	local i = #list
	for n, time in list do
		if time.hour > hour then
			break
		end
		i = n
	end
	local now, following = list[i], list[i % #list + 1]
	return now, following, (hour - now.hour) % 24 / ((following.hour - now.hour) % 24)
end

-- toward the sun. The moon is always straight across from it
function DaySky.sun(hour: number): Vector3
	local now, following, part = DaySky.at(hour)
	return now.sun:Lerp(following.sun, part).Unit
end

local function between(low: number, high: number, x: number): number
	local t = math.clamp((x - low) / (high - low), 0, 1)
	return t * t * (3 - 2 * t)
end

-- How clearly the sun shows, 0 to 1. It stands high (client/DayNight), so it is gone before the pictures turn to dusk
function DaySky.sunlit(hour: number): number
	return between(0.06, 0.25, DaySky.sun(hour).Y)
end

-- Toward the moon, and how clearly it shows. It crosses the top of the sky, where the skylights are, and stays clear of
-- the edges between two faces: whatever sits on one shows a hairline (Studio, 2026-12-26)
function DaySky.moon(hour: number): (Vector3, number)
	local night = math.clamp((hour - 18) % 24 / 12, 0, 1) -- from six to six
	return Vector3.new(0.6 - 1.2 * night, 1, 0.3).Unit, between(0, 0.12, night) * (1 - between(0.88, 1, night))
end

-- Light -------------------------------------------------------------------------
-- What the look's fill light, sun, sun shafts and color grade are multiplied by
local rgb = Color3.new
local DAY: Light = { shade = rgb(1.06, 1.03, 0.98), sun = 1.15, shafts = 1.15, tint = rgb(1, 0.99, 0.97) }
local LOW: Light = { shade = rgb(1.02, 0.93, 0.97), sun = 0.9, shafts = 0.8, tint = rgb(1, 0.95, 0.94) }
local NIGHT: Light = { shade = rgb(0.86, 0.9, 1), sun = 0.75, shafts = 0.55, tint = rgb(0.96, 0.975, 1) }
local LIGHTS = { { 0, NIGHT }, { 4.5, NIGHT }, { 6.75, LOW }, { 9, DAY }, { 15, DAY }, { 17.25, LOW }, { 19.5, NIGHT }, { 24, NIGHT } } :: { { any } }

function DaySky.light(hour: number, shift: number?): Light
	local before, after = LIGHTS[1], LIGHTS[2]
	for i = 1, #LIGHTS - 1 do
		if hour >= LIGHTS[i][1] then
			before, after = LIGHTS[i], LIGHTS[i + 1]
		end
	end
	local t = between(before[1], after[1], hour)
	local a: Light, b: Light = before[2], after[2]
	local much = shift or DaySky.Shift
	local white = Color3.new(1, 1, 1)
	return {
		shade = white:Lerp(a.shade:Lerp(b.shade, t), much),
		sun = 1 + (a.sun + (b.sun - a.sun) * t - 1) * much,
		shafts = 1 + (a.shafts + (b.shafts - a.shafts) * t - 1) * much,
		tint = white:Lerp(a.tint:Lerp(b.tint, t), much),
	}
end

-- Pictures ----------------------------------------------------------------------
function DaySky.picture(name: string): string?
	local id = DaySkyIds[name] or 0
	return if id == 0 then nil else "rbxassetid://" .. id
end

local bright: { [string]: boolean } = {}
for _, time in DaySky.Times do
	bright[time.name] = time.bright == true
end

local function six(name: string): { [string]: string }?
	local out = {}
	for face in DaySky.Faces do
		local id = DaySky.picture(`{name}_{face}`)
		if not id then
			return nil
		end
		out[face] = id
	end
	return out
end

-- the six pictures of a time by face and how brightly to show them, or nil while one has no id yet
function DaySky.pictures(name: string): ({ [string]: string }?, number)
	local strong = if bright[name] then six(name .. "_bright") else nil
	return strong or six(name), if strong then DaySky.Gain else 1
end

-- Which face of a Roblox Sky looks the same way as each face here (seen in Studio, 2026-12-26). Roblox draws the top
-- one a quarter turn round, so it has a turned picture of its own, <time>_up
local SKY = { px = "Lf", nx = "Rt", py = "Up", ny = "Dn", pz = "Bk", nz = "Ft" }

-- a time's pictures as a Sky's properties, for the real sky behind the cubes
function DaySky.behind(name: string): { [string]: string }?
	local pictures = six(name) -- the plain ones: a Sky cannot be lit more strongly
	if not pictures then
		return nil
	end
	local out = {}
	for face, image in pictures do
		out["Skybox" .. SKY[face]] = if face == "py" then DaySky.picture(name .. "_up") or image else image
	end
	return out
end

-- whether every picture is uploaded. Until then the still sky stays
function DaySky.ready(): boolean
	if not DaySky.enabled then
		return false
	end
	for _, time in DaySky.Times do
		if not DaySky.pictures(time.name) then
			return false
		end
	end
	return true
end

return DaySky
