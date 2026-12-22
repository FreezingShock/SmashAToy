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
	for name, look in Sunlight.Looks do
		local rays, spots = Sunlight.light(opening, look, 11, 30)
		check(#rays >= 4 and #rays <= 11 and #spots >= 3 and #spots <= 30, `{opening.name} {name} has light: {#rays} rays, {#spots} spots`)
		for _, ray in rays do
			local a, b = ray.from, ray.to
			check(a.X >= opening.x0 and a.X <= opening.x1 and a.Z >= opening.z0 and a.Z <= opening.z1, "a ray starts at the glass")
			check(b.Y > 0 and a.Y - b.Y >= 8, "a ray comes down")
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
check(count("Beam") > 10 and count("Beam") <= 44, `{count("Beam")} rays near the spawn`)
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
			table.insert(out, d.Brightness)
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
check(air:GetAttribute("strength") == Sunlight.Looks.bold.strength and air:GetAttribute("tilt") == Sunlight.Looks.bold.tilt and count("Beam") > 0, "a look fills in its numbers")
Settings.set("mood", 0)
step(0.2)
check(count("Beam") == 0 and count("Attachment") == 0 and count("ImageLabel") == 0, "atmosphere off removes it all")
Settings.set("mood", 1)
local room = Layout.rooms[2]
camera.CFrame = CF.new(room.x, 8, room.z)
step(1)
check(air:FindFirstChild("Room2") and not air:FindFirstChild("Hall1"), "a room has its own rays and far ones are gone")
check(air.Room2:FindFirstChild("PadLight"), "light falls on the smash pad")

for _, what in failures do
	print("FAILED", what)
end
print(`{checks - #failures} of {checks} checks passed`)
if #failures > 0 then
	require("@lune/process").exit(1)
end
