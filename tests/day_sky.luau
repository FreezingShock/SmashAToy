-- lune run tests/day_sky: the clock is the same for everyone and wraps at midnight; the sky never jumps, never
-- shows a picture that has not come, and only changes a cube nobody can see; the light leans a little and comes back.
local roblox = require("@lune/roblox")
local Mock = require("./mock")
local V, CF = roblox.Vector3, roblox.CFrame

local server, client, shared = Mock.loadProject(".")
local checks, failures = 0, {}
local function check(ok: any, what: string)
	checks += 1
	if not ok and not table.find(failures, what) then
		table.insert(failures, what)
	end
end
local DaySky = Mock.require(shared:FindFirstChild("DaySky"))
local Ids = Mock.require(shared:FindFirstChild("DaySkyIds"))
local LightLooks = Mock.require(shared:FindFirstChild("LightLooks"))

-- the clock and the list
check(#DaySky.Times == 16 and #DaySky.Fewer == 8, "16 times, 8 on a phone")
for _, list in { DaySky.Times, DaySky.Fewer } do
	for i, time in list do
		check(i == 1 or time.hour > list[i - 1].hour, "in order of the hour")
		local now, following, part = DaySky.at(time.hour, list)
		check(now == time and following == list[i % #list + 1] and part == 0, `{time.name} starts its own fade`)
	end
	local now, following, part = DaySky.at(23.999, list)
	check(now == list[#list] and following == list[1] and part > 0.99, "the last picture fades into midnight")
end
check(math.abs(DaySky.hour(1000 + DaySky.Length / 2, 1000) - 12) < 1e-6, "half a day is noon")
check(math.abs(DaySky.hour(5000, DaySky.zero(5000, 19, 60), 60) - 19) < 1e-6, "a test can start the clock at an hour")
local step, lightStep = 0, 0
local before, lightBefore = DaySky.sun(0), DaySky.light(0)
for i = 1, 24 * 60 do
	local hour = i / 60 % 24
	local sun, light = DaySky.sun(hour), DaySky.light(hour)
	step = math.max(step, (sun - before).Magnitude)
	lightStep = math.max(lightStep, math.abs(light.sun - lightBefore.sun), math.abs(light.shade.R - lightBefore.shade.R))
	before, lightBefore = sun, light
end
check(step < 0.02, `the sun moves smoothly all day, midnight too: {step}`)
check(lightStep < 0.01, `so does the light: {lightStep}`)
check(select(1, DaySky.bodies(DaySky.sun(12.5))) == 1 and select(3, DaySky.bodies(DaySky.sun(12.5))) == 0, "sun at noon, no moon")
check(select(3, DaySky.bodies(DaySky.sun(0))) == 1 and select(1, DaySky.bodies(DaySky.sun(0))) == 0, "moon at midnight, no sun")
local still = DaySky.light(0, 0)
check(still.sun == 1 and still.shafts == 1 and still.tint == roblox.Color3.new(1, 1, 1), "shift 0 leaves the winter light alone")

-- pictures, as if all were uploaded
local real = table.clone(Ids)
local id = 1000
local owner = {}
for _, time in DaySky.Times do
	for face in DaySky.Faces do
		id += 1
		Ids[`{time.name}_{face}`] = id
		owner["rbxassetid://" .. id] = time.name
	end
end
check(DaySky.ready(), "with every id the sky is ready")
Ids.noon_px = 0
check(not DaySky.ready(), "one missing picture keeps the still sky")
Ids.noon_px = 999
owner["rbxassetid://999"] = "noon"

local Lighting = Mock.game:GetService("Lighting")
Mock.require(server:FindFirstChild("Lights")).apply(Lighting)
Mock.require(client:FindFirstChild("Atmosphere")).init()
Mock.require(client:FindFirstChild("GodRays")).init()
local DayNight = Mock.require(client:FindFirstChild("DayNight"))
local Reveal = Mock.require(client:FindFirstChild("RevealLight"))
local world = Mock.workspace
local camera = world.CurrentCamera
camera.CFrame = CF.new(20, 10, 30)
DayNight.init()
local folder = world:FindFirstChild("DaySky")

-- each face looks at the camera, its picture's top the way sky.json says
for face, way in DaySky.Faces do
	local part = folder:FindFirstChild("Back_" .. face)
	local frame = part.CFrame
	check(frame.LookVector:Dot(way.out) < -0.999 and frame.UpVector:Dot(way.top) > 0.999, `{face} hangs the right way round`)
	check(part.Anchored and not part.CanCollide and not part.CanTouch and not part.CanQuery and not part.CastShadow, "the sky touches nothing")
	check(part.Position.Y > -500 or face ~= "ny", "the floor of the sky is above the height where parts are deleted")
end

local function labels(name: string): { any }
	local out = {}
	for face in DaySky.Faces do
		table.insert(out, folder:FindFirstChild(`{name}_{face}`):FindFirstChildWhichIsA("SurfaceGui").Picture)
	end
	return out
end
local backs, fronts = labels("Back"), labels("Front")
-- setting another picture unloads a label, as in Roblox
local images = {}
local function unload()
	for _, list in { backs, fronts } do
		for _, label in list do
			if images[label] ~= label.Image then
				images[label] = label.Image
				label.IsLoaded = false
			end
		end
	end
end
-- the mix of times on screen: { name = share }
local function seen(): { [string]: number }
	local out: any = {}
	local over = 1 - fronts[1].ImageTransparency
	for _, label in fronts do
		check(label.ImageTransparency == fronts[1].ImageTransparency, "all six faces fade together")
	end
	if over > 0.01 then
		check(owner[fronts[1].Image], "the front has a picture")
		out[owner[fronts[1].Image] or "?"] = over
	end
	local name = owner[backs[1].Image] or "?"
	out[name] = (out[name] or 0) + (1 - over)
	return out
end
local was: any = nil
local biggest = 0
local function frame(dt: number)
	unload()
	DayNight.update(dt)
	unload()
	Mock.step(dt)
	if backs[1].ImageTransparency > 0.5 then
		return -- not up yet
	end
	local over = 1 - fronts[1].ImageTransparency
	for i = 1, 6 do
		check(backs[i].IsLoaded or over > 0.99, "a back picture is only changed behind the front one")
		check(fronts[i].IsLoaded or over < 0.01, "a front picture is only changed while it is clear")
	end
	local now = seen()
	if was then
		for name, share in now do
			biggest = math.max(biggest, math.abs(share - (was[name] or 0)))
		end
	end
	was = now
end
local function run(seconds: number, dt: number)
	for _ = 1, seconds / dt do
		frame(dt)
	end
end
local function clock(hour: number, speed: number)
	world:SetAttribute("DayHour", if speed == 0 then hour else nil)
	world:SetAttribute("DaySpeed", if speed == 0 then nil else speed)
	world:SetAttribute("DayZero", if speed == 0 then nil else DaySky.zero(world:GetServerTimeNow(), hour, speed))
end

-- a late joiner in the middle of a fade
clock(9.5, 0)
run(4, 1 / 30)
local first = seen()
check(math.abs((first.morning_to_noon or 0) - 0.5) < 0.02, "someone who joins half way through a fade sees it half way at once")

-- a jump of the test clock, and a whole fast day over midnight
was, biggest = nil, 0
clock(20, 0)
run(30, 1 / 30)
local late = seen()
local now, following, part = DaySky.at(20)
check(math.abs((late[following.name] or 0) - part) < 0.02 and math.abs((late[now.name] or 0) - (1 - part)) < 0.02, "after a jump it arrives at the right sky")
check(biggest < 0.03, `even a jump fades: {biggest}`)
biggest = 0
clock(20, 12)
local wrong = 0
for _ = 1, 121 * 30 do
	frame(1 / 30)
	local a, b, f = DaySky.at((DaySky.read(world)))
	local mix = seen()
	wrong = math.max(wrong, math.abs((mix[b.name] or 0) - f), math.abs((mix[a.name] or 0) - (1 - f)))
end
check(biggest < 0.05, `a day in two minutes has no jump: {biggest}`)
check(wrong < 0.5, `and keeps up with the clock: {wrong} behind`)

-- a picture that will not come holds the sky
clock(12.5, 0)
run(40, 1 / 30)
Mock.pictures.broken[DaySky.picture("noon_to_afternoon_px")] = true
Mock.pictures.broken[DaySky.picture("afternoon_px")] = true
clock(15.6, 0)
run(5, 1 / 30)
local held = seen()
check(not held.afternoon, "a picture that has not come is not shown")
Mock.pictures.broken = {}
run(60, 1 / 30)
check((seen().afternoon or 0) > 0.85, "and it is asked for again")

-- light
local look = LightLooks.current().light
check(math.abs(Lighting.Brightness - look.Brightness * DaySky.light(15.6).sun) < 0.02, "daylight leans the winter light a little")
check(Lighting.ClockTime == look.ClockTime, "the light's direction stays Nate's")
clock(0, 0)
Reveal.on("reveal")
run(1, 1 / 30)
check(Lighting.Brightness == 0, "a scene with its own light keeps it")
Reveal.off()
check(math.abs(Lighting.Brightness - look.Brightness * DaySky.light(0).sun) < 0.02, "and night is back right after it")

-- the real sky behind, for glass and metal
clock(12.5, 0)
run(40, 1 / 30)
check(Lighting.ArcadeSky.SkyboxUp == DaySky.picture("noon_py") and Lighting.ArcadeSky.CelestialBodiesShown == false, "the real sky shows the same time")
DayNight.try({ back = "night", front = "dusk", alpha = 0.5 })
run(4, 1 / 30)
check(math.abs((seen().dusk or 0) - 0.5) < 0.01, "Studio can hold two times half and half")
DayNight.try(false)
check(backs[1].ImageTransparency > 0.99 and fronts[1].ImageTransparency > 0.99 and backs[1].Image == "", "and ending that takes the cubes down")
Ids.noon_px = 0
run(1, 1 / 30)
check(backs[1].Image == "" and Lighting.ArcadeSky.SkyboxUp ~= DaySky.picture("noon_py"), "without all the ids the usual sky is back")
Ids.noon_px = 999
was = nil
run(6, 1 / 30)
check((seen().noon or 0) > 0.98, "and the day comes up again")

-- where another sky belongs
camera.CFrame = CF.new(0, -160, 0)
frame(1 / 30)
check(not folder.Back_px:FindFirstChildWhichIsA("SurfaceGui").Enabled, "gone in the prize chamber")
camera.CFrame = CF.new(20, 10, 30)
frame(1 / 30)
check(folder.Back_px:FindFirstChildWhichIsA("SurfaceGui").Enabled, "and back")
camera.CFrame = CF.new(-200, 12, -100)
frame(1 / 30)
check((folder.Back_px.Position - V.new(-200 + 485, 12, -100)).Magnitude < 0.01, "the sky goes with the camera")
for name, value in real do
	Ids[name] = value
end

for _, what in failures do
	print("FAILED", what)
end
print(`{checks - #failures} of {checks} checks passed`)
if #failures > 0 then
	require("@lune/process").exit(1)
end
