-- lune run tests/flight
-- PLAY's flight from the title into the character, walked from every tour view to people all over
-- their Arcade and the hall, against every wall the map builds: the camera is never inside one.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF = roblox.Vector3, roblox.CFrame
local check, load = Arcade.check, Arcade.load

local game = Arcade.start()
game.enter()

-- Roblox's Terrain is a BasePart too: an invisible block over the whole place, even with no
-- voxels. The mock's has no box, so give it Roblox's here.
local terrain = Mock.workspace.Terrain
terrain.Size, terrain.CFrame, terrain.Transparency = V.new(2044, 252, 2044), CF.new(), 0
local Sight = Mock.require(Arcade.client:FindFirstChild("Sight"))
local Tour, Layout, Rooms = load("Tour"), load("MapLayout"), load("Rooms")

local room = tonumber(string.match(game.plot.Name, "%d+")) or 1

-- the test's own measure, apart from Sight's: everything that would be seen
local solids = {}
for _, part in Mock.workspace:GetDescendants() do
	if part:IsA("BasePart") and not part:IsA("Terrain") and part.Transparency < 0.8 and not part:IsDescendantOf(game.character) then
		table.insert(solids, { frame = part.CFrame, half = part.Size / 2, reach = part.Size.Magnitude / 2, name = part.Name })
	end
end
check(#solids > 500, "the map is built")

-- the same solids filed by 8-stud square, so a point is only held against its neighbors
local CELL, squares = 8, {}
for _, solid in solids do
	local at, reach = solid.frame.Position, solid.reach + 1
	for x = math.floor((at.X - reach) / CELL), math.floor((at.X + reach) / CELL) do
		for z = math.floor((at.Z - reach) / CELL), math.floor((at.Z + reach) / CELL) do
			local key = x * 100000 + z
			squares[key] = squares[key] or {}
			table.insert(squares[key], solid)
		end
	end
end
local seen = Sight.solids()

local function inside(at: any): string?
	for _, solid in squares[math.floor(at.X / CELL) * 100000 + math.floor(at.Z / CELL)] or {} do
		if (at - solid.frame.Position).Magnitude <= solid.reach + 1 then
			local own = solid.frame:PointToObjectSpace(at)
			local half = solid.half
			if math.abs(own.X) < half.X + 0.3 and math.abs(own.Y) < half.Y + 0.3 and math.abs(own.Z) < half.Z + 0.3 then
				return solid.name
			end
		end
	end
	return nil
end

-- where someone can be standing when PLAY is pressed
local people = {}
local lot = Layout.rooms[room]
local origin = CF.new(lot.x, 0, lot.z) * CF.Angles(0, math.rad(lot.yaw), 0)
local half, back, front = Rooms.bounds(0)
local function stand(position: any)
	local free = not inside(position) and not inside(position + V.new(0, 1.5, 0))
	if free then
		for turn = 0, 3 do
			table.insert(people, CF.new(position) * CF.Angles(0, turn * math.pi / 2, 0))
		end
	end
end
for x = -half + 4, half - 4, 14 do
	for z = back + 4, front - 4, 14 do
		stand(origin:PointToWorldSpace(V.new(x, 3, z)))
	end
end
for x = -60, 60, 30 do
	stand(V.new(x, 3, 0))
end
check(#people > 40, "there are places to stand")

local views, flights, straight = 0, 0, 0
for _, spot in Tour.spots(room, 0) do
	for _, part in { 0, 0.5, 1 } do
		local view = spot.from:Lerp(spot.to, part)
		views += 1
		for i, at in people do
			-- every view to every seventh person, a different seventh each time
			if i % 7 ~= views % 7 then
				continue
			end
			local flight = Sight.plan(view, at, seen)
			flights += 1
			straight += if flight.dip then 0 else 1
			if not flight.dip then
				check(flight.from == view, "a straight flight starts where the tour is")
			end
			-- a look every half stud
			local steps = math.max(1, math.ceil(((flight.to.Position - flight.from.Position).Magnitude + flight.bow.Magnitude * 2) * 2))
			for step = 0, steps do
				local point = Sight.at(flight, step / steps).Position
				local hit = inside(point)
				check(not hit, `{spot.name} to {at.Position}: the camera is inside {hit} {step}/{steps} of the way`)
			end
		end
	end
end
check(flights > 100, "every view was walked")

-- where the server stands them, the two close views inside their Arcade fly the whole way
local arrived = game.rootPart.CFrame
for _, spot in Tour.spots(room, 0) do
	if spot.name == "SMASH PAD" or spot.name == "CLAW MACHINE" then
		for _, part in { 0, 0.5, 1 } do
			local flight = Sight.plan(spot.from:Lerp(spot.to, part), arrived)
			check(not flight.dip, `{spot.name} flies straight to where they arrive`)
		end
	end
end
-- someone standing before their claw machine: a straight flight from its view swings round them
-- rather than brushing past their head, and keeps out of the walls doing it
local claw
for _, item in Layout.items do
	if item.id == "claw" then
		local x, z = Rooms.position(item, 0)
		claw = origin * CF.new(x, 0, z) * CF.Angles(0, math.rad(item.yaw), 0)
	end
end
local bowed = 0
for d = 6, 30, 3 do
	for side = -9, 9, 3 do
		local position = claw:PointToWorldSpace(V.new(side, 3.5, d))
		if inside(position) or inside(position + V.new(0, 1.5, 0)) then
			continue
		end
		local at = CF.lookAt(position, claw:PointToWorldSpace(V.new(0, 3.5, 0)))
		for _, spot in Tour.spots(room, 0) do
			if spot.name ~= "CLAW MACHINE" then
				continue
			end
			for _, part in { 0, 0.25, 0.5, 0.75, 1 } do
				local flight = Sight.plan(spot.from:Lerp(spot.to, part), at, seen)
				if flight.dip then
					continue
				end
				bowed += if flight.bow.Magnitude > 0 then 1 else 0
				for step = 0, 100 do
					local point = Sight.at(flight, step / 100).Position
					check((point - position - V.new(0, 1.5, 0)).Magnitude > 6.5, `the flight keeps off their head ({d}, {side}, {part})`)
					check(not inside(point), `and out of the walls ({d}, {side}, {part})`)
				end
			end
		end
	end
end
check(bowed > 20, `flights that would brush them swing round ({bowed})`)

check(straight > 0 and straight < flights, `some fly straight and some dip ({straight} of {flights} straight)`)
print(`{straight} of {flights} flights go straight`)

Arcade.done("title flight")
