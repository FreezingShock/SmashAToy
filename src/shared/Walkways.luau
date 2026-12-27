--!strict
-- Quick pathfinding for the goal trail. The map is built from data, so where nobody can walk is known
-- without asking the engine: a grid of the hall and the rooms, flooded once outward from the goal.
-- After that a route from anywhere only walks downhill, so it can be asked for all the time.
-- Pure: tests/guide_trail.luau holds it against the real, built map.
local Catalog = require(script.Parent.Models.Catalog)
local DecorLayout = require(script.Parent.DecorLayout)
local Layout = require(script.Parent.MapLayout)
local Rooms = require(script.Parent.Rooms)

local Walkways = {}

local CELL = 3 -- studs
local ROOM = 3 -- kept between the trail and anything solid: an arrow is 2.2 to each side
local TIGHT = 1.8 -- as close as it goes where there is no wider way, like between two benches
local DECK = 2.5 -- studs
local SQUEEZE = 4 -- how many times farther a tight cell counts as
local WIDE_OPEN, NARROW, SHUT = 2, 1, 0 -- what a cell can be
local BESIDE = 1.2 -- a straight line also needs this much open floor to both sides
local REACH = 5 -- how close to a fixture's edge counts as being at it
local SIGHT = 28 -- cells ahead that are tried for a straight line
local DOOR = Layout.door.width / 2 - ROOM
local HALL = Layout.hall
local MIN_X, MAX_X = HALL.minX, HALL.maxX
local MAX_Z = HALL.concourseHalfWidth + 156 -- the deepest room there can be
local WIDE = math.ceil((MAX_X - MIN_X) / CELL)
local TALL = math.ceil(2 * MAX_Z / CELL)

type Box = { x: number, z: number, w: number, d: number, cos: number, sin: number }
export type Field = { next: { number }, cost: { number }, open: { number }, box: Box?, goal: Vector3, reach: number?, stop: Vector3?, snug: { [number]: Vector3 } } -- `snug`: cells walked somewhere else than through their middle; `stop`: where the trail ends, right in front of a prompt
export type Route = { points: { Vector3 }, left: { number }, length: number } -- `left`: studs to go at each point

local function box(x: number, z: number, w: number, d: number, yaw: number?): Box
	local turn = math.rad(yaw or 0)
	return { x = x, z = z, w = w, d = d, cos = math.cos(turn), sin = math.sin(turn) }
end

-- whether a point is well inside a box, like the toy on its pad: then any side of it will do.
-- A prompt sits at the edge of its fixture and only works from there.
local function deep(b: Box, x: number, z: number): boolean
	local dx, dz = x - b.x, z - b.z
	return math.min(b.w / 2 - math.abs(dx * b.cos - dz * b.sin), b.d / 2 - math.abs(dx * b.sin + dz * b.cos)) > 6
end

-- studs from a box's edge, 0 inside it
local function gap(b: Box, x: number, z: number): number
	local dx, dz = x - b.x, z - b.z
	local across = math.max(0, math.abs(dx * b.cos - dz * b.sin) - b.w / 2)
	local along = math.max(0, math.abs(dx * b.sin + dz * b.cos) - b.d / 2)
	return math.sqrt(across * across + along * along)
end

-- what a placed prop takes up at walking height
local function prop(place: DecorLayout.Place): Box?
	if place.y >= 5 then
		return nil
	end
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, part in Catalog.get(place.id).parts do
		local size, pos = part.size, part.pos
		if part.collide ~= false and pos[2] + size[2] / 2 > 0.8 and pos[2] - size[2] / 2 < 5 then
			-- a turned part reaches farther than its own width: the Big Smash's steps are four crossed slabs
			local turn = math.rad(if part.rot then part.rot[2] else 0)
			local c, s = math.abs(math.cos(turn)), math.abs(math.sin(turn))
			local w, d = (size[1] * c + size[3] * s) / 2, (size[1] * s + size[3] * c) / 2
			x0, x1 = math.min(x0, pos[1] - w), math.max(x1, pos[1] + w)
			z0, z1 = math.min(z0, pos[3] - d), math.max(z1, pos[3] + d)
		end
	end
	if x0 > x1 then
		return nil
	end
	local middle = CFrame.new(place.x, 0, place.z) * CFrame.Angles(0, math.rad(place.yaw), 0) * Vector3.new((x0 + x1) / 2, 0, (z0 + z1) / 2)
	return box(middle.X, middle.Z, x1 - x0, z1 - z0, place.yaw)
end

local hallBoxes: { Box }? = nil
local function hall(): { Box }
	if hallBoxes then
		return hallBoxes
	end
	local out: { Box } = {}
	for _, place in DecorLayout.hall() do
		local b = prop(place)
		if b then
			table.insert(out, b)
		end
	end
	for _, spec in DecorLayout.hallItems() do
		if spec.kind == "shop" then
			-- open at the front, with an aisle between the stands up to the counter
			local out_ = if spec.yaw == 0 then 1 else -1
			local side = spec.w / 2 - 5
			for _, s in { -1, 1 } do
				table.insert(out, box(spec.x + s * (5 + side / 2), spec.z, side, spec.d))
			end
			table.insert(out, box(spec.x, spec.z - out_ * (spec.d / 2 - 4), spec.w, 8))
		elseif spec.kind ~= "centerpiece" then
			table.insert(out, box(spec.x, spec.z, spec.w, spec.d, spec.yaw))
		end
	end
	-- the people who stand in the hall, and the parts cart (server/Npcs, tests/decor)
	for _, person in { { -19, 18, 9, 9 }, { -20.5, 9, 3, 3 }, { 172, 9, 3, 3 }, { -164, 3, 3, 3 } } do
		table.insert(out, box(person[1], person[2], person[3], person[4]))
	end
	for _, room in Layout.rooms do
		local pedestal = Layout.statuePedestals
		table.insert(out, box(room.x, math.sign(room.z) * pedestal.z, pedestal.size, pedestal.size))
	end
	-- the pillars of every Arcade's front
	for _, room in Layout.rooms do
		local s = math.sign(room.z)
		for _, side in { -1, 1 } do
			table.insert(out, box(room.x + side * 10, s * 49.5, 3, 5))
			table.insert(out, box(room.x + side * 19.45, s * 49.5, 2.2, 5)) -- the Golden Arch's columns
		end
	end
	hallBoxes = out
	return out
end

local function roomBoxes(index: number, level: number): { Box }
	local room = Layout.rooms[index]
	local s = if room.yaw == 180 then -1 else 1
	local out: { Box } = {}
	local function add(b: Box)
		b.x, b.z = room.x + s * b.x, room.z + s * b.z -- a room only ever faces one way or the other
		table.insert(out, b)
	end
	for _, spec in Layout.items do
		local x, z = Rooms.position(spec, level)
		if spec.id == "claw" then
			-- its control deck stands out in front of the footprint in the layout
			local turn = math.rad(spec.yaw)
			add(box(x + math.sin(turn) * DECK / 2, z + math.cos(turn) * DECK / 2, spec.w, spec.d + DECK, spec.yaw))
			continue
		end
		add(box(x, z, if spec.id == "trophies" then Rooms.shelfWidth(spec, level) else spec.w, spec.d, spec.yaw))
	end
	-- the posts of the Golden Arch, just inside the door (server/World)
	for _, x in { -8.8, 8.8 } do
		add(box(x, Layout.roomSize / 2 - 1.4, 1.8, 2.8))
	end
	for _, place in DecorLayout.room(level) do
		local b = prop(place)
		if b then
			add(b)
		end
	end
	local _, back = Rooms.bounds(level)
	local padX, padZ = Rooms.padPosition(level)
	local line = Layout.queueLine
	add(box(padX, padZ, Layout.smashBay.padSize, Layout.smashBay.padSize))
	add(box(padX + line.screenX, padZ + line.screenZ, 1, 1))
	local stand = Layout.rebirthStand
	add(box(padX + stand.x, padZ + stand.z, stand.w, stand.d, stand.yaw))
	for _, station in Layout.stations do
		add(box(station.x, station.z + back + Layout.roomSize / 2, 13, 10))
	end
	return out
end

local function cellAt(x: number, z: number): (number, number)
	return math.clamp(math.floor((x - MIN_X) / CELL), 0, WIDE - 1), math.clamp(math.floor((z + MAX_Z) / CELL), 0, TALL - 1)
end

local function middle(cell: number): (number, number)
	local index = cell - 1
	return MIN_X + (index % WIDE + 0.5) * CELL, (index // WIDE + 0.5) * CELL - MAX_Z
end

local function at(x: number, z: number): number
	local i, j = cellAt(x, z)
	return j * WIDE + i + 1
end

local function fill(open: { number }, x0: number, x1: number, z0: number, z1: number)
	local i0, j0 = cellAt(x0, z0)
	local i1, j1 = cellAt(x1, z1)
	for j = j0, j1 do
		for i = i0, i1 do
			local cell = j * WIDE + i + 1
			local x, z = middle(cell)
			if x >= x0 and x <= x1 and z >= z0 and z <= z1 then
				open[cell] = WIDE_OPEN
			end
		end
	end
end

local function carve(open: { number }, boxes: { Box })
	for _, b in boxes do
		local reach = (b.w + b.d) / 2 + ROOM
		local i0, j0 = cellAt(b.x - reach, b.z - reach)
		local i1, j1 = cellAt(b.x + reach, b.z + reach)
		for j = j0, j1 do
			for i = i0, i1 do
				local cell = j * WIDE + i + 1
				if open[cell] > SHUT then
					local x, z = middle(cell)
					local far = gap(b, x, z)
					if far < TIGHT then
						open[cell] = SHUT
					elseif far < ROOM then
						open[cell] = NARROW
					end
				end
			end
		end
	end
end

-- The corner behind the Toy Cannon's stand has one way out, between the stand and the first worker station: four
-- studs, too little for the grid, so its cells say where the middle of it is. Shut, a trail from there would cut
-- straight through the stand.
local function openCorner(open: { number }, snug: { [number]: Vector3 }, room: { x: number, z: number, yaw: number }, level: number)
	local s = if room.yaw == 180 then -1 else 1
	local _, back = Rooms.bounds(level)
	for _, spec in Layout.items do
		if spec.id == "cannon-stand" then
			local x, z = Rooms.position(spec, level)
			local front = Layout.stations[1].z + back + Layout.roomSize / 2 + 5
			local along = room.z + s * (z - spec.d / 2 + front) / 2
			for step = -1, 6 do
				local cell = at(room.x + s * (x + step), along)
				if open[cell] == SHUT then
					local across = middle(cell)
					open[cell], snug[cell] = NARROW, Vector3.new(across, 0, along)
				end
			end
		end
	end
end

-- the closest open cell, looking a few cells around; with `cost`, only one that leads to the goal
local function nearest(open: { number }, x: number, z: number, cost: { number }?): number?
	local i, j = cellAt(x, z)
	local best, least = nil, math.huge
	for dj = -7, 7 do
		for di = -7, 7 do
			local a, b = i + di, j + dj
			if a >= 0 and a < WIDE and b >= 0 and b < TALL and open[b * WIDE + a + 1] > SHUT and (not cost or cost[b * WIDE + a + 1] < math.huge) then
				local cx, cz = middle(b * WIDE + a + 1)
				local far = (cx - x) ^ 2 + (cz - z) ^ 2
				if far < least then
					best, least = b * WIDE + a + 1, far
				end
			end
		end
	end
	return best
end

local STEPS = {
	{ 1, 0, 5 }, { -1, 0, 5 }, { 0, 1, 5 }, { 0, -1, 5 },
	{ 1, 1, 7 }, { 1, -1, 7 }, { -1, 1, 7 }, { -1, -1, 7 },
}

-- Everything about one goal: the hall, the goal's room and whichever other room the player is in.
-- `rooms` holds room number = expansion level.
function Walkways.field(goal: Vector3, rooms: { [number]: number }): Field
	local open: { number } = table.create(WIDE * TALL, SHUT)
	local half = HALL.concourseHalfWidth
	fill(open, MIN_X + ROOM, MAX_X - ROOM, ROOM - half, half - ROOM)
	local solids = { hall() }
	for index, level in rooms do
		local room = Layout.rooms[index]
		local s = if room.yaw == 180 then -1 else 1
		local side, back, door = Rooms.bounds(level)
		local z0, z1 = room.z + s * (back + ROOM), room.z + s * (door - ROOM)
		fill(open, room.x - side + ROOM, room.x + side - ROOM, math.min(z0, z1), math.max(z0, z1))
		local wall = room.z + s * door
		fill(open, room.x - DOOR, room.x + DOOR, wall - 6, wall + 6)
		table.insert(solids, roomBoxes(index, level))
	end
	for _, boxes in solids do
		carve(open, boxes)
	end
	local snug = {}
	for index, level in rooms do
		openCorner(open, snug, Layout.rooms[index], level)
	end

	local field: Field = { next = table.create(WIDE * TALL, 0), cost = table.create(WIDE * TALL, math.huge), open = open, box = nil, goal = goal, reach = nil, stop = nil, snug = snug }
	-- a goal deep in a fixture is reached from any side of it, one at its edge only from in front
	local closest = 1.5
	for _, boxes in solids do
		for _, b in boxes do
			local far = gap(b, goal.X, goal.Z)
			if far < closest then
				closest, field.box = far, b
			end
		end
	end
	-- whole-number costs in buckets: as good as a sorted queue, and much quicker
	local buckets: { { number } } = {}
	local function offer(cell: number, cost: number, from: number)
		if cost < field.cost[cell] then
			field.cost[cell], field.next[cell] = cost, from
			local bucket = buckets[cost]
			if not bucket then
				bucket = {}
				buckets[cost] = bucket
			end
			table.insert(bucket, cell)
		end
	end
	local last = 0
	local b = field.box
	if b and not deep(b, goal.X, goal.Z) then
		b, field.box = nil, nil
		local front = nearest(open, goal.X, goal.Z)
		if front then
			local x, z = middle(front)
			-- from the last cell on, right up to the fixture: the last arrowheads are small, so whoever
			-- stops at the last big one still has to be inside a prompt's 9 studs
			local from, to = Vector3.new(x, 0, z), Vector3.new(goal.X, 0, goal.Z)
			local far = (to - from).Magnitude
			local stop = from
			for step = 0.25, far, 0.25 do
				local on = from:Lerp(to, step / far)
				local free = true
				for _, boxes in solids do
					for _, other in boxes do
						free = free and gap(other, on.X, on.Z) >= TIGHT
					end
				end
				if not free then
					break
				end
				stop = on
			end
			field.stop = stop
			-- being there means standing about where the trail ends
			field.reach = math.clamp((to - stop).Magnitude + 1.5, REACH, 6)
		end
	end
	if b then
		local reach = (b.w + b.d) / 2 + 9
		local i0, j0 = cellAt(b.x - reach, b.z - reach)
		local i1, j1 = cellAt(b.x + reach, b.z + reach)
		for j = j0, j1 do
			for i = i0, i1 do
				local cell = j * WIDE + i + 1
				local x, z = middle(cell)
				if open[cell] > SHUT and gap(b, x, z) < ROOM + CELL then
					local cost = math.floor(math.sqrt((x - goal.X) ^ 2 + (z - goal.Z) ^ 2) / CELL * 5)
					offer(cell, cost, 0)
					last = math.max(last, cost)
				end
			end
		end
	end
	if last == 0 then
		local cell = nearest(open, goal.X, goal.Z)
		if cell then
			offer(cell, 0, 0)
		end
	end
	local cost = 0
	while cost <= last do
		local bucket = buckets[cost]
		if bucket then
			for _, cell in bucket do
				if field.cost[cell] == cost then
					local i, j = (cell - 1) % WIDE, (cell - 1) // WIDE
					for _, step in STEPS do
						local a, c = i + step[1], j + step[2]
						if a >= 0 and a < WIDE and c >= 0 and c < TALL then
							local to = c * WIDE + a + 1
							-- a diagonal needs both cells beside it, so corners are not cut
							if open[to] > SHUT and (step[3] == 5 or open[j * WIDE + a + 1] > SHUT and open[c * WIDE + i + 1] > SHUT) then
								local more = cost + step[3] * (if open[to] == NARROW then SQUEEZE else 1)
								offer(to, more, cell)
								last = math.max(last, more)
							end
						end
					end
				end
			end
			buckets[cost] = nil :: any
		end
		cost += 1
	end
	return field
end

-- whether a straight line keeps its distance; out of a tight spot it may start and stay tight
local function clear(open: { number }, x0: number, z0: number, x1: number, z1: number): boolean
	local long = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
	local steps = math.ceil(long / 1.5)
	local side, ahead = (z1 - z0) / long * BESIDE, (x1 - x0) / long * BESIDE
	local least = math.max(NARROW, open[at(x0, z0)])
	for i = 1, steps - 1 do
		local t = i / steps
		local x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
		if open[at(x, z)] < least or open[at(x + side, z - ahead)] == SHUT or open[at(x - side, z + ahead)] == SHUT then
			return false
		end
	end
	return true
end

-- how high the floor is: the belt is the only step the trail ever crosses
function Walkways.floor(x: number, z: number): number
	local loop = Layout.beltLoop
	local half = loop.width / 2 + 1
	local inside = x > loop.x0 - half and x < loop.x1 + half and z > loop.z0 - half and z < loop.z1 + half
	local within = x > loop.x0 + half and x < loop.x1 - half and z > loop.z0 + half and z < loop.z1 - half
	return if inside and not within then 0.35 else 0.08
end

-- the SMASH ZONE sign over the pad (server/SmashPad), with its rim and bulbs, in the room's own axes
local SIGN = { low = 18.2, high = 22.5, back = -15.8, half = 12.2 }
local INSIDE = 32 -- the skylight over the pad

-- How high the big arrow has to hang at `at` to keep off that sign, as seen from `eye`: under it when there is
-- room above `least`, or else over it. `half` is half its height and `bob` how far it floats up.
-- nil: neither fits.
function Walkways.offSign(index: number, eye: Vector3, at: Vector3, half: number, bob: number, least: number): number?
	local room = Layout.rooms[index]
	local s = if room.yaw == 180 then -1 else 1
	local ex, ez, ax, az = s * (eye.X - room.x), s * (eye.Z - room.z), s * (at.X - room.x), s * (at.Z - room.z)
	if ez <= az or az <= SIGN.back then
		return at.Y -- the sign is not behind it
	end
	local k = (ez - SIGN.back) / (ez - az) -- how much bigger things are at the sign than at the arrow
	if math.abs(ex + (ax - ex) * k) > SIGN.half + half * k then
		return at.Y
	end
	local low, high = eye.Y + (SIGN.low - eye.Y) / k, eye.Y + (SIGN.high - eye.Y) / k
	if at.Y + half + bob <= low or at.Y - half >= high then
		return at.Y
	end
	local under, above = low - half - bob, high + half
	if under - half >= least then
		return under
	end
	return if above + half + bob <= INSIDE then above else nil
end

-- studs from a point to the goal: to its fixture's edge when it is one
function Walkways.away(field: Field, from: Vector3): number
	if field.box then
		return math.max(0, gap(field.box, from.X, from.Z) - REACH)
	end
	return math.max(0, Vector3.new(from.X - field.goal.X, 0, from.Z - field.goal.Z).Magnitude - (field.reach or REACH))
end

-- `points` (flat, y 0) with the studs still to go from each
local function measure(points: { Vector3 }): Route
	local left = table.create(#points, 0)
	for i = #points - 1, 1, -1 do
		left[i] = left[i + 1] + (points[i + 1] - points[i]).Magnitude
	end
	return { points = points, left = left, length = left[1] }
end

-- The way from a point to the goal, pulled straight and with its corners rounded. nil: no way there.
function Walkways.route(field: Field, from: Vector3): Route?
	local open = field.open
	local start = Vector3.new(from.X, 0, from.Z)
	local cell = at(from.X, from.Z)
	if field.cost[cell] == math.huge then
		-- standing on or against something: step off it first
		local off = nearest(open, from.X, from.Z, field.cost)
		if not off then
			return nil
		end
		cell = off
	end
	local cells = {}
	while cell ~= 0 do
		local x, z = middle(cell)
		table.insert(cells, field.snug[cell] or Vector3.new(x, 0, z))
		cell = field.next[cell]
	end
	if field.stop then
		table.insert(cells, field.stop)
	end
	-- from each corner, on to the last cell that can be seen
	local corners = { start }
	local here, i = start, 1
	while i <= #cells do
		local seen = i
		for k = i + 1, math.min(#cells, i + SIGHT) do
			if clear(open, here.X, here.Z, cells[k].X, cells[k].Z) then
				seen = k
			elseif k > seen + 2 then
				break
			end
		end
		here = cells[seen]
		if (here - corners[#corners]).Magnitude > 0.1 then
			table.insert(corners, here)
		end
		i = seen + 1
	end
	if #corners < 2 then
		table.insert(corners, start + Vector3.new(0.1, 0, 0))
	end
	local points = { corners[1] }
	for k = 2, #corners - 1 do
		local a, b, c = corners[k - 1], corners[k], corners[k + 1]
		local cut = math.min(3, (b - a).Magnitude * 0.45, (c - b).Magnitude * 0.45)
		local p, q = b + (a - b).Unit * cut, b + (c - b).Unit * cut
		for step = 0, 4 do
			local t = step / 4
			table.insert(points, p:Lerp(b, t):Lerp(b:Lerp(q, t), t))
		end
	end
	table.insert(points, corners[#corners])
	return measure(points)
end

-- the same route from where the player has got to since
function Walkways.follow(route: Route, from: Vector3)
	route.points[1] = Vector3.new(from.X, 0, from.Z)
	route.left[1] = route.left[2] + (route.points[2] - route.points[1]).Magnitude
	route.length = route.left[1]
end

-- the place `left` studs before the end, and the way it points there. `hint` is the segment to look
-- from, which only ever goes down as `left` grows; pass the last one back.
function Walkways.at(route: Route, left: number, hint: number?): (Vector3, Vector3, number)
	local i = math.clamp(hint or #route.points - 1, 1, #route.points - 1)
	while i > 1 and route.left[i] < left do
		i -= 1
	end
	local a, b = route.points[i], route.points[i + 1]
	local long = math.max(1e-3, (b - a).Magnitude)
	local way = (b - a) / long
	return b - way * math.clamp(left - route.left[i + 1], 0, long), way, i
end

return Walkways
