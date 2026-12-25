-- lune run tests/winter_shell     The hall with the season on: nothing flickers, arrows, belt and people stay clear,
-- few enough parts, the lights fade and the snow falls. `all` lists every flickering spot.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local V, CF = roblox.Vector3, roblox.CFrame
local check = Arcade.check

local function load(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name)) -- the game's own copies, so the switch reaches it
end
local Winter, Layout, Flush = load("Winter"), load("MapLayout"), load("Flush")
local WinterHall, DecorLayout = load("WinterHall"), load("DecorLayout")
Winter.enabled = true
local game = Arcade.start()
game.enter()
local hall = Mock.workspace.Factories.Hall
local made = hall:FindFirstChild("Winter")
check(made ~= nil, "winter lies over the hall")

-- how much of it there is
local MOST = { floor = 1700, ice = 60, ceiling = 3000, walls = 1200, signs = 250 }
local ours: { [any]: boolean } = {}
local total = 0
for _, group in made:GetChildren() do
	local n = 0
	for _, part in group:GetChildren() do
		n += 1
		ours[part] = true
		check(part.Anchored and not (part.CanCollide or part.CanQuery or part.CanTouch or part.CastShadow), `{group.Name}: only scenery`)
		local low = part.Position.Y - part.Size.Y / 2
		if group.Name == "ceiling" then
			check(part:HasTag("Roof"), "what hangs from the ceiling hides with it")
			check(low > 12.9, `nothing hangs below 13 studs, {low}`)
		end
		check(math.abs(part.Position.X) <= 212.6 and math.abs(part.Position.Z) <= 52, `{group.Name} stays inside the hall`)
	end
	total += n
	check(n > 0 and n <= MOST[group.Name], `{group.Name}: {n} parts, at most {MOST[group.Name]}`)
end
print("winter parts in the hall:", total)

-- nothing in one plane with anything
do
	local parts = {}
	for _, d in hall:GetDescendants() do
		if d.Parent.Name ~= "Body" and d.Parent.Name ~= "VoxelGlow" then
			table.insert(parts, d)
		end
	end
	local spots = Flush.find(parts, 0, ours)
	for i, spot in spots do
		if i <= (if process.args[1] == "all" then 500 else 12) then
			local a, b = spot.a.box.part, spot.b.box.part
			print(string.format("  %s.%s on %s.%s: %.2f at %.1f, %.2f, %.1f", a.Parent.Name, a.Name, b.Parent.Name, b.Name, spot.area, spot.at.X, spot.at.Y, spot.at.Z))
		end
	end
	check(#spots == 0, `{#spots} winter faces flicker`)
end

-- where players walk and read
local height = WinterHall.ground()
local function bare(what: string, x: number, z: number, w: number, d: number)
	for dx = -w, w, 1 do
		for dz = -d, d, 1 do
			check(height(x + dx, z + dz) == 0, `{what} is clear of snow at {x + dx}, {z + dz}`)
		end
	end
end
local belt = Layout.beltLoop
for _, z in { belt.z0, belt.z1 } do
	bare("the belt", (belt.x0 + belt.x1) / 2, z, belt.x1, belt.width / 2)
end
for _, room in Layout.rooms do
	bare("the runner at a door", room.x, math.sign(room.z) * 43, 7, 8)
end
for _, place in DecorLayout.hall() do
	if string.find(place.id, "^arrows") then
		bare("a floor arrow", place.x, place.z, 2, 2)
	end
end
bare("the middle of the hall", 0, 0, 29, 23)
local covered, all = 0, 0
for x = -210, 210, 3 do
	for z = -50, 50, 2.5 do
		all += 1
		covered += if height(x, z) > 0.1 then 1 else 0
	end
end
print("snow on", math.round(covered / all * 100), "% of the floor, belt and shops counted")
check(covered / all > 0.45, "the hall is snowy")

-- the client's side
local WinterFx = Mock.require(Arcade.client:FindFirstChild("WinterFx"))
local bulb
for _, part in made.ceiling:GetChildren() do
	bulb = bulb or (part.Name == "Winter_bulb" and part) or nil
end
Mock.workspace.CurrentCamera.CFrame = CF.lookAt(bulb.Position - V.new(0, 4, 20), bulb.Position)
local Settings = Mock.require(Arcade.client:FindFirstChild("Settings"))
local function shades(): number
	local seen, count = {}, 0
	for _ = 1, 40 do
		WinterFx.update(0.1) -- not Mock.step: the client would take the camera back to its own room
		local key = tostring(bulb.Color)
		if not seen[key] then
			seen[key] = true
			count += 1
		end
	end
	return count
end
Settings.set("calm", 0)
local moving = shades()
check(moving > 6, `a bulb fades smoothly, {moving} shades`)
Settings.set("calm", 1)
check(shades() == 1, "\"Reduce flashing\" holds the bulbs still")
check(Mock.workspace:FindFirstChild("Snowfall") ~= nil, "snow falls in the hall")

-- a snowflake the camera passes is out of the way, and comes back
local lens = Mock.workspace.CurrentCamera
for _, group in { "ceiling", "walls" } do
	local flake
	for _, part in made[group]:GetChildren() do
		flake = flake or (part.Name == "Winter_flake" and part) or nil
	end
	local function from(offset: any): number
		lens.CFrame = CF.new(flake.Position + offset)
		WinterFx.update(0.1)
		return flake.LocalTransparencyModifier or 0
	end
	check(from(V.new(0, -3, 20)) == 0, `{group}: a snowflake is whole from afar`)
	check(from(V.new(0, -1, 2)) == 1, `{group}: it is gone right before the camera`)
	local half = from(V.new(0, -1, 8))
	check(half > 0.2 and half < 0.8, `{group}: it fades in between, {half}`)
	check(from(V.new(0, -3, 20)) == 0, `{group}: and it comes back`)
end
Winter.enabled = false
Arcade.done("winter hall")
