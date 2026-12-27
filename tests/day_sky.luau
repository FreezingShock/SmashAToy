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
for hour, wanted in { [12.5] = { 1, 0 }, [0] = { 0, 1 }, [17.5] = { 0, 0 } } do
	local day, _, night = DaySky.sunlit(hour), DaySky.moon(hour)
	check(day == wanted[1] and night == wanted[2], `at {hour} the sun shows {wanted[1]} and the moon {wanted[2]}`)
end

-- The sun and moon on the faces: seen from the middle they are round and where they should be, an edge between
-- two faces included. Points on the rim of the picture are followed back to the eye.
local function rim(face: string, spot: any, turn: number): Vector3
	local way = DaySky.Faces[face]
	local a, t = math.rad(turn), math.rad(spot.turn)
	local along, across = math.cos(a) * spot.long / 2, math.sin(a) * spot.wide / 2
	local x = spot.x + along * math.cos(t) - across * math.sin(t)
	local y = spot.y + along * math.sin(t) + across * math.cos(t)
	return (way.out + way.out:Cross(way.top) * x * 2 - way.top * y * 2).Unit
end
local out, met = 0, 0
for i = 0, 24 * 12 - 1 do
	local toward = -DaySky.sun(i / 12) -- a path over every face and edge
	local faces = 0
	for face, way in DaySky.Faces do
		local spot = DaySky.onFace(face, toward, 2.4) -- the moon itself, without its glow
		if spot then
			faces += 1
			if math.max(math.abs(spot.x), math.abs(spot.y)) <= 0.5 then
				met += 1
				for turn = 0, 330, 30 do
					out = math.max(out, math.abs(math.deg(math.acos(math.min(1, rim(face, spot, turn):Dot(toward)))) - 1.2))
				end
			end
		end
	end
	check(faces >= 1, "the moon is always on a face")
end
local last: any, jump = nil, 0
for i = 0, 24 * 60 do
	local toward, much = DaySky.moon(i / 60)
	if much > 0 then
		local spot = DaySky.onFace("py", toward, DaySky.MoonDegrees)
		check(math.max(math.abs(spot.x), math.abs(spot.y)) + spot.long / 2 < 0.5, "the moon and its glow stay on the top face, off its edges")
		if last then
			jump = math.max(jump, (toward - last).Magnitude)
		end
		last = toward
	else
		last = nil
	end
end
check(jump < 0.01, `the moon moves smoothly, midnight too: {jump}`)
check(met >= 24 * 12 and out < 0.06, `the moon is round everywhere: {out} degrees off`)
check(DaySky.onFace("ny", V.new(0, 1, 0), 11) == nil, "and never on the face behind")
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
		if time.bright then
			id += 1
			Ids[`{time.name}_bright_{face}`] = id
			owner["rbxassetid://" .. id] = time.name
		end
	end
end
check(DaySky.ready(), "with every id the sky is ready")
check(select(2, DaySky.pictures("noon")) == DaySky.Gain and select(2, DaySky.pictures("night")) == 1, "the day is lit more strongly, the night is not")
check(DaySky.behind("noon").SkyboxLf == DaySky.picture("noon_px"), "the real Sky takes the plain pictures")
local strong = Ids.noon_bright_px
Ids.noon_bright_px = 0
local plain, gain = DaySky.pictures("noon")
check(plain.px == DaySky.picture("noon_px") and gain == 1, "without all the strong pictures it takes the plain ones, plainly lit")
Ids.noon_bright_px = strong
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
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
Mock.Instance.new("PlayerGui", player)
player.Parent = players
rawget(players, "_props").LocalPlayer = player
DayNight.init()
local folder = world:FindFirstChild("DaySky")

-- each face looks at the camera, its picture's top the way sky.json says
for face, way in DaySky.Faces do
	local part = folder:FindFirstChild("Back_" .. face)
	local frame = part.CFrame
	check(frame.LookVector:Dot(way.out) < -0.999 and frame.UpVector:Dot(way.top) > 0.999, `{face} hangs the right way round`)
	check(part.Anchored and not part.CanCollide and not part.CanTouch and not part.CanQuery and not part.CastShadow, "the sky touches nothing")
	local near = folder:FindFirstChild("Front_" .. face)
	-- how much wider than its cube is there, on the side that is seen
	local function over(one: any): number
		return one.Size.X - (one.Position.Magnitude * 2 - one.Size.Z)
	end
	check(over(part) > 1 and math.abs(over(near)) < 0.001, `back faces overlap, the front ones, which carry the moon, only touch: {over(near)}`)
	check(part.Position.Y > -500 or face ~= "ny", "the floor of the sky is above the height where parts are deleted")
end

local function labels(name: string): { any }
	local out = {}
	for face in DaySky.Faces do
		table.insert(out, folder:FindFirstChild(`{name}_{face}`).Paper.Picture)
	end
	return out
end
local backs, fronts = labels("Back"), labels("Front")
-- the same pictures, a pixel each on the screen, which say when one is there
local function seeds(name: string): { any }
	local list = {}
	for face in DaySky.Faces do
		table.insert(list, player.PlayerGui.DaySkyPictures:FindFirstChild(`{name}_{face}`))
	end
	return list
end
local backSeeds, frontSeeds = seeds("Back"), seeds("Front")
-- setting another picture unloads a label, as in Roblox
local images = {}
local function unload()
	for _, list in { backSeeds, frontSeeds } do
		for _, label in list do
			if images[label] ~= label.Image then
				images[label] = label.Image
				label.IsLoaded = false
			end
		end
	end
	-- the faces themselves never say so here: in Roblox one that has not been on screen never does (Studio, 2026-12-26)
	for i = 1, 6 do
		check(backSeeds[i].Image == backs[i].Image and frontSeeds[i].Image == fronts[i].Image, "each face has its pixel")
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
		check(backSeeds[i].IsLoaded or over > 0.99, "a back picture is only changed behind the front one")
		check(frontSeeds[i].IsLoaded or over < 0.01, "a front picture is only changed while it is clear")
	end
	for _, name in { "Back", "Front" } do
		local gui = folder:FindFirstChild(name .. "_px").Paper
		local time = owner[gui.Picture.Image]
		check(not time or gui.Brightness == select(2, DaySky.pictures(time)), "each picture is lit as strongly as it was made for")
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
Mock.pictures.broken[DaySky.picture("noon_to_afternoon_bright_px")] = true
Mock.pictures.broken[DaySky.picture("afternoon_bright_px")] = true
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
local disc = folder.Front_py.Sun
local toSun = Lighting:GetSunDirection()
-- a Front face is seen from its front, so its right is the part's left
local paper, spot = folder.Front_py, disc.Picture.Position
local out3 = (paper.Position - camera.CFrame.Position) - paper.CFrame.RightVector * (spot.X.Scale - 0.5) * paper.Size.X - paper.CFrame.UpVector * (spot.Y.Scale - 0.5) * paper.Size.Y
check(disc.Enabled and out3.Unit:Dot(toSun) > 0.99999, "at noon Roblox's sun stands where the light comes from")
check(Lighting.ArcadeRays.Enabled and Lighting.ArcadeSky.SunAngularSize == 11 and not folder.Front_py.Moon.Enabled, "with its rays, and no moon")
check(Lighting.ArcadeSky.SkyboxUp == DaySky.picture("noon_up") and Lighting.ArcadeSky.StarCount == 0, "the real sky shows the same time")
DayNight.try({ back = "night", front = "dusk", alpha = 0.5 })
run(4, 1 / 30)
check(math.abs((seen().dusk or 0) - 0.5) < 0.01, "Studio can hold two times half and half")
DayNight.try(false)
check(backs[1].ImageTransparency > 0.99 and fronts[1].ImageTransparency > 0.99 and backs[1].Image == "", "and ending that takes the cubes down")
Ids.noon_px = 0
run(1, 1 / 30)
check(backs[1].Image == "" and Lighting.ArcadeSky.SkyboxUp ~= DaySky.picture("noon_up"), "without all the ids the usual sky is back")
Ids.noon_px = 999
was = nil
run(6, 1 / 30)
check((seen().noon or 0) > 0.98, "and the day comes up again")

clock(0, 0)
run(40, 1 / 30)
check(not disc.Enabled and not Lighting.ArcadeRays.Enabled and folder.Front_py.Moon.Enabled, "at midnight the moon is up, and no sun or rays")
clock(12.5, 0)
run(40, 1 / 30)

-- where another sky belongs
camera.CFrame = CF.new(0, -160, 0)
frame(1 / 30)
check(not folder.Back_px.Paper.Enabled, "gone in the prize chamber")
camera.CFrame = CF.new(20, 10, 30)
frame(1 / 30)
check(folder.Back_px.Paper.Enabled, "and back")
camera.CFrame = CF.new(-200, 12, -100)
frame(1 / 30)
check((folder.Back_px.Position - V.new(-200 + 485, 12, -100)).Magnitude < 0.01, "the sky goes with the camera")
for name in Ids do
	Ids[name] = nil
end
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
