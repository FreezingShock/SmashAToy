-- lune run tests/decor: every prop of DecorLayout stands where players can live with it.
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local CF, V = roblox.CFrame, roblox.Vector3
local _, _, shared = Mock.loadProject(".")
local function load(name: string): any
	return Mock.require(shared:FindFirstChild(name))
end
local Layout, DecorLayout, Rooms = load("MapLayout"), load("DecorLayout"), load("Rooms")
local Winter = load("Winter")
local Catalog = Mock.require(shared.Models:FindFirstChild("Catalog"))

local checks, failures = 0, {}
local function check(ok: any, what: string)
	checks += 1
	if not ok and not failures[what] then
		failures[what] = true
		table.insert(failures, what)
	end
end

type Box = { x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, solid: boolean, id: string, place: number }

-- the world boxes of one placed prop, one per part
local function boxes(place: any, origin: any, n: number): { Box }
	local entry = Catalog.get(place.id)
	check(entry and entry.kind == "prop", `{place.id} is a catalogued prop`)
	local at = origin * CF.new(place.x, place.y, place.z) * CF.Angles(0, math.rad(place.yaw), 0)
	local out = {}
	for _, part in entry.parts do
		local rot = part.rot or { 0, 0, 0 }
		local cf = at * CF.new(part.pos[1], part.pos[2], part.pos[3]) * CF.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		local half = V.new(part.size[1], part.size[2], part.size[3]) / 2
		local c = { cf:GetComponents() }
		local e = {
			math.abs(c[4]) * half.X + math.abs(c[5]) * half.Y + math.abs(c[6]) * half.Z,
			math.abs(c[7]) * half.X + math.abs(c[8]) * half.Y + math.abs(c[9]) * half.Z,
			math.abs(c[10]) * half.X + math.abs(c[11]) * half.Y + math.abs(c[12]) * half.Z,
		}
		table.insert(out, { x0 = c[1] - e[1], x1 = c[1] + e[1], y0 = c[2] - e[2], y1 = c[2] + e[2], z0 = c[3] - e[3], z1 = c[3] + e[3],
			solid = part.collide ~= false, id = place.id, place = n })
	end
	return out
end

-- overlap on the floor plan, with a little give so touching is fine
local function over(a: any, x0: number, x1: number, z0: number, z1: number): boolean
	return a.x0 < x1 - 0.05 and a.x1 > x0 + 0.05 and a.z0 < z1 - 0.05 and a.z1 > z0 + 0.05
end

local function footprint(spec: any): (number, number, number, number)
	local turn = math.rad(spec.yaw or 0)
	local c, s = math.abs(math.cos(turn)), math.abs(math.sin(turn))
	local w, d = spec.w * c + spec.d * s, spec.w * s + spec.d * c
	return spec.x - w / 2, spec.x + w / 2, spec.z - d / 2, spec.z + d / 2
end

-- solid pieces of different props never share space
local function apart(all: { Box }, where: string)
	for i, a in all do
		if a.solid then
			for j = i + 1, #all do
				local b = all[j]
				if b.solid and b.place ~= a.place and over(a, b.x0, b.x1, b.z0, b.z1) and a.y0 < b.y1 - 0.05 and a.y1 > b.y0 + 0.05 then
					check(false, `{where}: {a.id} at ({math.round((a.x0 + a.x1) / 2)}, {math.round((a.z0 + a.z1) / 2)}) runs into {b.id}`)
				end
			end
		end
	end
end

-- the hall -------------------------------------------------------------------
for _, season in { "plain", "winter" } do
	Winter.enabled = season == "winter"
	local all: { Box } = {}
	local places = DecorLayout.hall()
	-- the entrance sign and the leaderboard are read from the middle of the hall
	for _, place in places do
		if string.find(place.id, "^mobile") and math.abs(place.x) > 180 then
			check(math.abs(place.z) > 23, `{place.id} at {place.x}, {place.z} hangs in front of a sign`)
		end
	end
	local parts = 0
	for n, place in places do
		local list = boxes(place, CF.identity, n)
		parts += #list
		table.move(list, 1, #list, #all + 1, all)
	end
	-- the benches of MapLayout.hallItems are stood by server/Decor too
	for _, spec in DecorLayout.hallItems() do
		if spec.kind == "bench" then
			local list = boxes({ id = if Winter.enabled then "winter_bench_red" else "bench_arcade_gold", x = spec.x, y = 0, z = spec.z, yaw = spec.yaw }, CF.identity, #places + 1)
			table.move(list, 1, #list, #all + 1, all)
		end
	end

	local loop = Layout.beltLoop
	local r = loop.width / 2 + 0.5
	local spawn = 9 -- shared/SpawnPad.Radius
	-- people who stand in the hall, and the parts cart with its sell area (server/Npcs)
	local people = { { -23.5, -14.5, 13.5, 22.5 }, { -18.9, -10.7, 9.1, 17.3 }, { -22.5, -18.5, 7, 11 }, { 170, 174, 7, 11 }, { -166, -162, 1, 5 } }
	for _, b in all do
		local where = `({math.round((b.x0 + b.x1) / 2)}, {math.round((b.z0 + b.z1) / 2)})`
		check(b.x0 >= -212.5 and b.x1 <= 212.5 and b.z0 >= -52 and b.z1 <= 52, `{b.id} {where} stays inside the hall`)
		check(b.y1 <= Layout.wall.height, `{b.id} {where} stays under the roof`)
		if b.y0 >= 8 then
			continue -- overhead
		end
		local flat = b.y1 <= 0.3
		if not flat then
			for _, z in { loop.z0, loop.z1 } do
				check(not over(b, loop.x0 - r, loop.x1 + r, z - r, z + r), `{b.id} {where} is off the belt`)
			end
			for _, x in { loop.x0, loop.x1 } do
				check(not over(b, x - r, x + r, loop.z0 - r, loop.z1 + r), `{b.id} {where} is off the belt's ends`)
			end
			local dx, dz = math.max(b.x0, -b.x1, 0), math.max(b.z0, -b.z1, 0) -- the pad is round
			check(dx * dx + dz * dz > spawn * spawn, `{b.id} {where} is off the spawn pad`)
			for _, person in people do
				check(not over(b, person[1], person[2], person[3], person[4]), `{b.id} {where} leaves room for the cast`)
			end
		end
		for _, room in Layout.rooms do
			local s = if room.z < 0 then -1 else 1
			check(not over(b, room.x - 22, room.x + 22, math.min(s * 40, s * 52), math.max(s * 40, s * 52)), `{b.id} {where} keeps the Arcade door at x {room.x} clear`)
		end
		for _, room in Layout.rooms do
			local pedestal = Layout.statuePedestals
			local x0, x1, z0, z1 = footprint({ x = room.x, z = math.sign(room.z) * pedestal.z, w = if room.x == 0 then pedestal.wide else pedestal.size, d = pedestal.size })
			if not flat then
				check(not over(b, x0, x1, z0, z1), `{b.id} {where} is clear of the pedestal at x {room.x}`)
			end
		end
		for _, spec in DecorLayout.hallItems() do
			if spec.kind == "shop" or spec.kind == "display" or spec.kind == "statue" then
				local x0, x1, z0, z1 = footprint(spec)
				if not flat and b.y0 < spec.h then
					check(not over(b, x0, x1, z0, z1), `{b.id} {where} is clear of {spec.id}`)
				end
			end
		end
		if b.solid and not flat and b.y0 < 6 then
			for _, shop in DecorLayout.hallItems() do
				if shop.kind == "shop" then
					for t = 0.1, 0.9, 0.02 do
						check(not over(b, shop.x * t - 1, shop.x * t + 1, shop.z * t - 1, shop.z * t + 1), `{b.id} {where} leaves the walk from spawn to {shop.id}`)
					end
				end
			end
		end
	end
	apart(all, "hall")
	-- a budget a phone can carry
	check(parts < 7000, `the hall's props are {parts} parts, over the budget`)
	print(`{season} hall: {#places} props, {parts} parts`)
end
Winter.enabled = false

-- the rooms ------------------------------------------------------------------
for level = 0, Rooms.MAX do
	local all: { Box } = {}
	local places = DecorLayout.room(level)
	for n, place in places do
		local list = boxes(place, CF.identity, n)
		table.move(list, 1, #list, #all + 1, all)
	end
	local edge, back = Rooms.bounds(level)
	local front = Layout.roomSize / 2
	local things = {}
	for _, spec in Layout.items do
		local x, z = Rooms.position(spec, level)
		local copy = table.clone(spec)
		copy.x, copy.z = x, z
		if spec.id == "trophies" then
			copy.w = Rooms.shelfWidth(spec, level)
		end
		table.insert(things, copy)
	end
	for i, station in Layout.stations do
		local z = station.z - (-48 - back)
		table.insert(things, { id = `station {i}`, x = station.x, z = z, yaw = 0, w = 13, d = 10 })
	end
	local bayX, bayZ = Rooms.padPosition(level)
	local bay, line = Layout.smashBay, Layout.queueLine
	table.insert(things, { id = "the pad", x = bayX, z = bayZ, yaw = 0, w = bay.size, d = bay.size })
	table.insert(things, { id = "the TOY LINE sign", x = bayX + line.screenX, z = bayZ + line.screenZ, yaw = 0, w = 1, d = 1 })
	for _, b in all do
		check(b.x0 >= -edge - 0.05 and b.x1 <= edge + 0.05 and b.z0 >= back - 0.05 and b.z1 <= front + 0.05, `{b.id} stays inside the room (level {level})`)
		if b.y0 >= 8 or b.y1 <= 0.3 then
			continue
		end
		check(not over(b, -Layout.door.width / 2, Layout.door.width / 2, front - 6, front), `{b.id} keeps the door clear (level {level})`)
		for _, thing in things do
			local x0, x1, z0, z1 = footprint(thing)
			check(not over(b, x0, x1, z0, z1), `{b.id} at ({math.round((b.x0 + b.x1) / 2)}, {math.round((b.z0 + b.z1) / 2)}) is clear of {thing.id} (level {level})`)
		end
	end
	apart(all, `room level {level}`)
	if level == 0 then
		print(`room: {#places} props, {#all} parts`)
	end
end

-- the wall clock's hands tell the server's time -------------------------------
do
	local PartAnim = Mock.require(shared.Models:FindFirstChild("PartAnim"))
	local hands = {}
	for _, part in Catalog.get("wall_clock").parts do
		if part.anim and part.anim.kind == "hand" then
			hands[part.name] = part
		end
	end
	-- 03:30:15 UTC, some day: where on the face each hand's middle is
	local now = 20000 * 86400 + 3 * 3600 + 30 * 60 + 15
	for name, turn in { HourHand = (3 + 30 / 60 + 15 / 3600) / 12, MinuteHand = (30 + 15 / 60) / 60, SecondHand = 15 / 60 } do
		local part = hands[name]
		check(part, `the clock has a {name}`)
		local rest = CF.new(part.pos[1], part.pos[2], part.pos[3])
		local out = PartAnim.frame(PartAnim.fromSpec(part.anim), now + 0.4, rest).Position - V.new(0, 3, part.pos[3])
		local angle = math.atan2(out.X, out.Y) % (math.pi * 2)
		check(math.abs(angle - turn * math.pi * 2) < 0.01, `{name} points at the right time`)
	end
end

if #failures > 0 then
	for i = 1, math.min(#failures, 60) do
		print("FAIL " .. failures[i])
	end
	error(`{#failures} decor checks failed`)
end
print(`OK: {checks} checks passed`)
