-- lune run tests/sunlight: the sun rays start at gaps in the leaves, land on open floor, stay cheap
-- on a phone, never touch play, and follow the settings.
local roblox = require("@lune/roblox")
local Mock = require("./mock")
local V, CF = roblox.Vector3, roblox.CFrame

local server, client, shared = Mock.loadProject(".")
local function load(name: string): any
	return Mock.require(shared:FindFirstChild(name))
end
local checks, failures = 0, {}
local function check(ok: any, what: string)
	checks += 1
	if not ok and not table.find(failures, what) then
		table.insert(failures, what)
	end
end

local Sunlight, Layout, Rooms = load("Sunlight"), load("MapLayout"), load("Rooms")

local SUNS = { overhead = V.new(0, 1, 0.1), afternoon = V.new(-0.55, 0.82, -0.25), morning = V.new(0.5, 0.85, 0.3) }

-- the numbers, for every opening, room size and look
local openings = Sunlight.hall()
for i in Layout.rooms do
	for level = 0, Rooms.MAX do
		table.insert(openings, Sunlight.room(i, level))
	end
end
for _, opening in openings do
	local leaves, gaps = Sunlight.canopy(opening)
	local again = Sunlight.canopy(opening)
	check(#leaves == #again and leaves[1].x == again[1].x, "leaves are the same everywhere")
	check(#leaves > 15 and #gaps > 8, `{opening.name} has leaves and gaps`)
	for name, toSun in SUNS do
		local direction, strength = Sunlight.direction(toSun)
		check(strength > 0.9, name .. " sun shines in")
		local along = Sunlight.window(opening, direction, Sunlight.Floor)
		if along then
			for _, spec in Layout.hallItems do
				if spec.kind == "shop" or spec.kind == "display" then
					check(along.x0 >= spec.x + spec.w / 2 or along.x1 <= spec.x - spec.w / 2 or along.z0 >= spec.z + spec.d / 2 or along.z1 <= spec.z - spec.d / 2, "no leaf light under a shop's roof")
				end
			end
		else
			check(not opening.room, `{opening.name} {name} has light on its floor`)
		end
		local rays, spots = Sunlight.light(opening, direction, 18, 30)
		check(#rays >= 3 and #rays <= 18 and #spots >= 1 and #spots <= 30, `{opening.name} {name} has light: {#rays} rays, {#spots} spots`)
		local air = Sunlight.haze(opening, direction, 4.6)
		check(#air >= 4 and #air <= 40 and #Sunlight.haze(opening, direction, 7) <= 20, `{opening.name} {name} lights the air: {#air} columns`)
		table.move(air, 1, #air, #rays + 1, rays)
		for _, ray in rays do
			local a, b = ray.from, ray.to
			check(a.X >= opening.x0 and a.X <= opening.x1 and a.Z >= opening.z0 and a.Z <= opening.z1, "a ray starts at the glass")
			check(b.Y > 0 and a.Y - b.Y >= 8, "a ray comes down")
			check((a - b).Unit:Dot(toSun.Unit) > 0.9999, "a ray points at the sun")
			if opening.lip then
				local at = a:Lerp(b, (a.Y - opening.lip) / (a.Y - b.Y))
				check(at.X <= opening.x1 and at.X >= opening.x0 and at.Z <= opening.z1 and at.Z >= opening.z0, "no ray cuts through the skylight's wall")
			end
		end
		for _, spot in spots do
			for _, spec in Layout.hallItems do
				if spec.kind == "shop" or spec.kind == "display" then
					check(math.abs(spot.at.X - spec.x) > spec.w / 2 or math.abs(spot.at.Z - spec.z) > spec.d / 2, "no light falls through a shop's roof")
				end
			end
		end
	end
end
local low, high, jump = 1, 0, 0
for t = 0, 60, 1 / 15 do
	local a = Sunlight.open(t, 10, 1, 1.2)
	low, high = math.min(low, a), math.max(high, a)
	jump = math.max(jump, math.abs(a - Sunlight.open(t + 1 / 15, 10, 1, 1.2)))
end
check(low >= 0.35 and high <= 1 and high - low > 0.2 and jump < 0.05, "the light sways slowly and never flashes")

-- in the game
Mock.run(server)
Mock.step(0.3)
local GodRays = Mock.require(client:FindFirstChild("GodRays"))
local Settings = Mock.require(client:FindFirstChild("Settings"))
GodRays.init()
local air = Mock.workspace:FindFirstChild("SunAir")
local camera = Mock.workspace.CurrentCamera
local function step(seconds: number)
	for _ = 1, math.ceil(seconds * 15) do
		GodRays.update(1 / 14)
	end
end
local function count(class: string): number
	local n = 0
	for _, d in air:GetDescendants() do
		n += if d:IsA(class) then 1 else 0
	end
	return n
end
camera.CFrame = CF.lookAt(V.new(0, 8, 10), V.new(20, 10, 0))
step(1)
check(count("Beam") > 10 and count("Beam") <= 260, `{count("Beam")} rays near the spawn`)
check(count("Attachment") == count("Beam") * 2, "two ends a ray")
for _, d in { air, table.unpack(air:GetDescendants()) } do
	if d:IsA("BasePart") then
		check(d.Transparency == 1 and not d.CanCollide and not d.CanQuery and not d.CanTouch and not d.CastShadow, d.Name .. " never gets in the way")
	elseif d:IsA("Attachment") then
		local at = d.Position
		check(math.abs(at.X) <= air.Size.X / 2 and math.abs(at.Y) <= air.Size.Y / 2 and math.abs(at.Z) <= air.Size.Z / 2, "the air holds every ray")
	end
end
local function sample(): { number }
	local out = {}
	for _, d in air:GetDescendants() do
		if d:IsA("Beam") then
			table.insert(out, if d.Enabled then d.Transparency.Keypoints[1].Value else 1)
		end
	end
	return out
end
local function same(a: { number }, b: { number }): boolean
	for i, value in a do
		if math.abs(value - b[i]) > 1e-6 then
			return false
		end
	end
	return #a == #b
end
local before = sample()
step(1)
check(not same(before, sample()), "the leaves sway")
Settings.set("calm", 1)
step(0.2)
before = sample()
step(1)
check(same(before, sample()), "reduce flashing holds the light still")
Settings.set("calm", 0)
air:SetAttribute("Look", "bold")
step(0.6)
check(air:GetAttribute("strength") == Sunlight.Looks.bold.strength and air:GetAttribute("patches") == Sunlight.Looks.bold.patches and count("Beam") > 0, "a look fills in its numbers")
local Lighting = Mock.game:GetService("Lighting")
local function slant()
	for _, d in air:GetDescendants() do
		if d:IsA("Beam") then
			return (d.Attachment0.Position - d.Attachment1.Position).Unit
		end
	end
	return nil
end
for _, hour in { 14.3, 10, 15.2 } do
	Lighting.ClockTime = hour
	step(1)
	check(slant() and slant():Dot(Lighting:GetSunDirection()) > 0.999, `the rays follow the sun at {hour}`)
end
Lighting.ClockTime = 22
step(1)
check(count("Beam") == 0, "no sun rays at night")
Lighting.ClockTime = 14.3
step(1)
Settings.set("mood", 0)
step(0.2)
check(count("Beam") == 0 and count("Attachment") == 0 and count("ImageLabel") == 0, "atmosphere off removes it all")
Settings.set("mood", 1)
local room = Layout.rooms[2]
camera.CFrame = CF.new(room.x, 8, room.z)
step(1)
check(air:FindFirstChild("Room2") and not air:FindFirstChild("Hall1"), "a room has its own rays and far ones are gone")
check(air.Room2:FindFirstChild("PadLight"), "light falls on the smash pad")
-- with the leaf picture uploaded: a few big pictures instead of thirty spots
Settings.set("mood", 0)
step(0.2)
load("ParticleIds").dapple.id = "rbxassetid://1"
Settings.set("mood", 1)
step(1)
check(count("ImageLabel") >= 4 and count("ImageLabel") <= 16, `leaf light is a few pictures: {count("ImageLabel")}`)

for _, what in failures do
	print("FAILED", what)
end
print(`{checks - #failures} of {checks} checks passed`)
if #failures > 0 then
	require("@lune/process").exit(1)
end
