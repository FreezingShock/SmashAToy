-- Pure: where winter lies in the hall. The snow on the floor, and the icicles, fairy lights, snowflakes and
-- ledge snow on what the hall already has. World studs. server/WinterShell makes the parts.
--
-- Everything follows something real: snow banks against walls, planters and plinths and thins out to bare floor
-- where people walk; icicles hang from beams, frames and roofs; lights run from pilaster to pilaster and from truss to truss.
local Shared = script.Parent
local DecorLayout = require(Shared.DecorLayout)
local Layout = require(Shared.MapLayout)
local Kit = require(Shared.WinterKit)
local Catalog = require(Shared.Models.Catalog)

local WinterHall = {}

local V, at = Vector3.new, CFrame.new
local HEIGHT = Layout.wall.height
local MAX_X = Layout.hall.maxX
local WALL = Layout.hall.concourseHalfWidth - Layout.wall.thickness -- the long walls' faces
local BELT = Layout.beltLoop
local TRUSSES = { -198, -154, -110, -66, -22, 22, 66, 110, 154, 198 } -- Ceiling.hall
local TRUSS_Y = HEIGHT - 2 -- the underside of a truss
local ENTRANCE = 21.5 -- Entrance has the wall this far either side of a door

-- set pieces and spots with snow of their own or none: a middle, half sizes, and whether it is round.
-- `bank` is how high snow is swept up against its outside.
type Keep = { x: number, z: number, w: number, d: number, round: boolean?, bank: number? }
local TREE, SMASH = { x = 46, z = 0 }, { x = 92, z = 0 }

local function keeps(): { Keep }
	local list: { Keep } = {
		{ x = 0, z = 0, w = 30, d = 24 }, -- the swept middle: the spawn pad, its runners and the two gates
		{ x = -34, z = 0, w = 5, d = 5.4 }, { x = -42, z = 0, w = 5.2, d = 26 }, -- the path on to the shops,
		{ x = -63.5, z = 23, w = 17.7, d = 3 }, { x = -63.5, z = -23, w = 17.7, d = 3 }, -- and in at both shop doors
		{ x = TREE.x, z = TREE.z, w = 11.4, d = 11.4, bank = 1.4 },
		{ x = SMASH.x, z = SMASH.z, w = 11.6, d = 11.6, round = true, bank = 0.9 },
		{ x = 132, z = 0, w = 16.5, d = 11.5, round = true, bank = 1.4 }, -- the pond
		{ x = -18.4, z = 17.6, w = 5.4, d = 5.4 }, { x = -14.6, z = 13.8, w = 4.8, d = 4.8 }, { x = -20.5, z = 9, w = 2.4, d = 2.4 }, -- Rusty's cart, its sell area, Pip
		{ x = 172, z = 9, w = 2.4, d = 2.4 }, { x = -164, z = 3, w = 2.4, d = 2.4 }, -- Nova, Gus
		{ x = -MAX_X, z = 0, w = 9, d = 9 }, -- the way in from the doors
	}
	local half = BELT.width / 2 + 0.9
	for _, z in { BELT.z0, BELT.z1 } do
		table.insert(list, { x = 0, z = z, w = BELT.x1 + half, d = half })
	end
	for _, x in { BELT.x0, BELT.x1 } do
		table.insert(list, { x = x, z = 0, w = half, d = BELT.z1 + half })
	end
	for _, spec: any in Layout.hallItems do
		if spec.kind == "shop" then
			table.insert(list, { x = spec.x, z = spec.z, w = spec.w / 2, d = spec.d / 2 })
			-- the shop's open front, and the walk to it from the spawn's side
			table.insert(list, { x = spec.x, z = math.sign(spec.z) * 22, w = 6, d = 3 })
		elseif spec.kind == "statue" then
			table.insert(list, { x = spec.x, z = spec.z, w = spec.w / 2, d = spec.d / 2, bank = 1.9 })
		end
	end
	for _, room in Layout.rooms do
		local side = math.sign(room.z)
		table.insert(list, { x = room.x, z = side * 43, w = 8.5, d = 9.5 }) -- the runner at the door, with its arrow
		table.insert(list, { x = room.x, z = side * Layout.statuePedestals.z, w = if room.x == 0 then 8.6 else 5.9, d = 5.9, bank = 1.4 }) -- the pedestal, and the middle two's pines
	end
	for _, place in DecorLayout.hall() do
		if string.find(place.id, "^arrows") then
			table.insert(list, { x = place.x, z = place.z, w = 4.4, d = 4.4, round = true })
		end
	end
	return list
end

-- the props standing on the floor, as circles for snow to gather round
local function standing(): { { x: number, z: number, r: number, seat: boolean } }
	local list = {}
	local wide: { [string]: number } = {}
	for _, place in DecorLayout.hall() do
		if place.y > 1 or string.find(place.id, "spawn_step") or string.find(place.id, "^rug") or string.find(place.id, "^mosaic") or string.find(place.id, "^arrows") then
			continue
		end
		if not wide[place.id] then
			local entry: any = Catalog.get(place.id)
			local reach = 0.5
			for _, part in if entry then entry.parts else {} do
				if part.pos[2] - part.size[2] / 2 < 1 then
					reach = math.max(reach, math.min(math.abs(part.pos[1]) + part.size[1] / 2, math.abs(part.pos[3]) + part.size[3] / 2))
				end
			end
			wide[place.id] = reach
		end
		table.insert(list, { x = place.x, z = place.z, r = wide[place.id], seat = string.find(place.id, "bench") ~= nil })
	end
	return list
end

-- how far a point is outside a kept spot; under 0 inside it
local function outside(keep: Keep, x: number, z: number): number
	local dx, dz = math.abs(x - keep.x), math.abs(z - keep.z)
	if keep.round then
		return (math.sqrt((dx / keep.w) ^ 2 + (dz / keep.d) ^ 2) - 1) * math.min(keep.w, keep.d)
	end
	return math.max(dx - keep.w, dz - keep.d)
end

WinterHall.Cell = 1.996 -- a hair under 2, so the outer edge stops inside the skirting, not in the wall's own plane
WinterHall.Levels = { 0.4, 0.8, 1.3, 1.8, 2.4, 3, 3.6 }

type Headroom = (x: number, z: number) -> number

-- the building itself: snow banks up against it and covers the foot of its walls and pillars
local BUILDING = { "^Floor", "^Concourse", "^Border", "^Wall", "^Brick", "^Pilaster", "^Column", "^Skirt", "^Corner", "^Rail", "^ToeGlow", "^EntryPillar", "^EntryDoors", "^PillarGlow", "^InlayHeart", "^BrassLine", "^Mosaic" }
function WinterHall.isBuilding(name: string): boolean
	for _, pattern in BUILDING do
		if string.find(name, pattern) then
			return true
		end
	end
	return false
end

-- The height of the snow at every point of the hall's floor, 0 where it is bare. `free` says how high it may lie
-- there (WinterKit.headroom of all that really stands in the hall), so it reaches into nothing.
function WinterHall.ground(free: Headroom?): Headroom
	local kept, props = keeps(), standing()
	local wanted: Headroom
	local function ground(x: number, z: number): number
		local h = wanted(x, z)
		local most = if free and h > 0 then free(x, z) else math.huge
		if most == math.huge then
			return h
		end
		local top = 0 -- a whole layer, because the field rounds up
		for _, level in WinterHall.Levels do
			top = if level <= most then level else top
		end
		return math.min(h, top)
	end
	wanted = function(x: number, z: number): number
		local near, bank = math.huge, 0
		for _, keep in kept do
			local out = outside(keep, x, z)
			if out < 1 then -- half a voxel, so none pokes in
				return 0
			end
			near = math.min(near, out)
			if keep.bank and out < 4 then
				bank = math.max(bank, keep.bank * (1 - (out - 1) / 3.4) * (0.8 + 0.35 * math.noise(x / 5, z / 5, 9.1)))
			end
		end
		-- the glowing lines along the walkways stay clear
		local side = math.abs(z)
		if side > 23.4 and side < 26 and math.abs(x) < BELT.x1 then
			return 0
		end
		local drifted = math.noise(x / 17, z / 13, 3.7) + 0.45 * math.noise(x / 6, z / 6, 1.3)
		local h = 0
		if drifted > -0.46 then
			h = if drifted > -0.08 and near > 2.4 then 0.8 else 0.4
		end
		h = math.max(h, bank)

		-- against the walls, deeper in the corners, swept lower in front of a door
		local swell = 0.85 + 0.55 * math.noise(x / 9, z / 9, 5.5) + 0.2 * math.noise(x / 3.1, z / 3.1, 8.2)
		local door = math.huge
		for _, room in Layout.rooms do
			door = math.min(door, math.abs(x - room.x))
		end
		local wall = WALL - side
		if door > ENTRANCE + 1 then
			h = math.max(h, 4.1 * swell * (1 - wall / 8.5))
		end
		local finish = MAX_X - math.abs(x)
		if side > 15 or x > 0 then
			h = math.max(h, 4 * swell * (1 - finish / 9))
		end
		if wall < 11 and finish < 12 then
			h = math.max(h, 4.3 * swell * (1 - (wall + finish) / 20))
		end

		for _, prop in props do
			local out = math.sqrt((x - prop.x) ^ 2 + (z - prop.z) ^ 2) - prop.r
			if prop.seat then
				if out < 1.5 then
					h = math.min(h, 0.9) -- a bench can still be sat on
				end
			elseif out < 1.2 then
				h = math.min(h, 0.8) -- not up over a planter's rim
			elseif out < 3 then
				h = math.max(h, (1.7 - math.max(0, out) * 0.42) * (0.85 + 0.5 * math.noise(x / 4, z / 4, 2.2)))
			end
		end
		return h
	end
	return ground
end

function WinterHall.floor(free: Headroom?): { any }
	local out = {}
	local height, cell = WinterHall.ground(free), WinterHall.Cell
	local nx, nz = math.floor(2 * MAX_X / cell), math.floor(2 * WALL / cell)
	-- in strips, so only what is near a player has to stream in
	local strip = 53
	for from = 0, nx - 1, strip do
		local wide = math.min(strip, nx - from)
		local middle = -MAX_X + (from + wide / 2) * cell
		Kit.field(out, at(middle, 0, 0), wide, nz, cell, function(ix, iz)
			return height(-MAX_X + (from + ix - 0.5) * cell, (iz - 0.5 - nz / 2) * cell)
		end, { levels = WinterHall.Levels })
	end
	return out
end

-- frozen puddles: smooth ice showing where the wind has cleared the snow
function WinterHall.ice(free: Headroom?): { any }
	local out = {}
	local ground, cell = WinterHall.ground(free), WinterHall.Cell
	local nz = math.floor(2 * WALL / cell)
	-- the snow of the whole block a point is in
	local function height(x: number, z: number): number
		return ground(-MAX_X + (math.floor((x + MAX_X) / cell) + 0.5) * cell, (math.floor(z / cell + nz / 2) + 0.5 - nz / 2) * cell)
	end
	for i, spot in { { -34, 9, 5, 3 }, { 26, -17, 4, 3 }, { 72, 15, 5, 3 }, { -112, 8, 6, 4 }, { -140, -5, 5, 3 }, { 110, -17, 5, 3 }, { 160, 14, 4, 3 }, { -52, 41, 5, 2 }, { 66, -41, 6, 2 }, { 160, 41, 5, 2 }, { -86, -41, 5, 2 }, { 27, 41, 4, 2 }, { -170, 41, 4, 2 } } do
		local nx, nz = spot[3] * 2, spot[4] * 2
		for k, r in Kit.cover(nx, nz, function(x, z)
			local px, pz = (x - 0.5) / nx * 2 - 1, (z - 0.5) / nz * 2 - 1
			local ax, az = spot[1] + px * spot[3], spot[2] + pz * spot[4]
			local bare = px * px + pz * pz < 1.05
			for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do -- its corners too
				bare = bare and height(ax + c[1] * 0.55, az + c[2] * 0.55) == 0
			end
			return bare
		end) do
			table.insert(out, {
				size = V(r[3] - r[1] + 1, 0.12, r[4] - r[2] + 1), at = at(spot[1] + (r[1] + r[3] - 1) / 2 - nx / 2, 0.04, spot[2] + (r[2] + r[4] - 1) / 2 - nz / 2),
				color = if (i + k) % 3 == 0 then Color3.fromRGB(190, 230, 255) else Color3.fromRGB(166, 214, 250), material = "Ice", shine = 0.12, kind = "ice",
			})
		end
	end
	return out
end

-- clear of the tall set pieces and the owners' statues
local function open(x: number, z: number, reach: number): boolean
	for _, tall in { TREE, SMASH } do
		if (x - tall.x) ^ 2 + (z - tall.z) ^ 2 < (12 + reach) ^ 2 then
			return false
		end
	end
	for _, room in Layout.rooms do
		if math.abs(x - room.x) < (if room.x == 0 then 9 else 6) + reach and math.abs(z - math.sign(room.z) * Layout.statuePedestals.z) < 6 + reach then
			return false
		end
	end
	return true
end

function WinterHall.ceiling(): { any }
	local out = {}
	local seed = 0
	local function icicles(a: Vector3, b: Vector3, long: number, gap: number, bunch: number)
		seed += 1
		Kit.icicles(out, a, b, { seed = seed, roof = true, long = long, gap = gap, bunch = bunch, plain = true })
	end
	local function lights(a: Vector3, b: Vector3, sag: number, gap: number)
		seed += 1
		Kit.lights(out, a, b, sag, { seed = seed, roof = true, gap = gap, size = 0.44, plain = true })
	end
	for i, x in TRUSSES do
		-- one edge of a truss on each half, the other edge on the next, so they are seen from both ends of the hall
		for _, s in { -1, 1 } do
			local side = if i % 2 == 0 then s else -s
			icicles(V(x + side * 0.38, TRUSS_Y, s * 11), V(x + side * 0.38, TRUSS_Y, s * 49.5), 3.2, 1.2, 0.65)
			-- big snowflakes over the walk and over the middle, in turn
			local z = if (i + (if s > 0 then 1 else 0)) % 2 == 0 then 38.5 else 18
			if x == -66 and z == 18 then
				z = 38.5 -- the shops' roofs are under the other one
			end
			if open(x, s * z, 3) then
				Kit.lantern(out, at(x + 1.1, 16.4, s * z) * CFrame.Angles(0, math.pi / 2, 0), { roof = true, size = 5, plain = true, hang = TRUSS_Y + 0.6 - 18.9 })
			end
		end
		local nextX = TRUSSES[i + 1]
		if nextX then
			local middle = (x + nextX) / 2
			for _, s in { -1, 1 } do
				lights(V(x, TRUSS_Y + 0.1, s * 37), V(nextX, TRUSS_Y + 0.1, s * 37), 2.6, 2.5) -- over the walk
				lights(V(x, TRUSS_Y + 0.1, s * 12.5), V(nextX, TRUSS_Y + 0.1, s * 12.5), if math.abs(middle - TREE.x) < 25 then 1.4 else 2.6, 2.5) -- along the skylight
				icicles(V(x + 3, HEIGHT - 0.4, s * 10.52), V(nextX - 3, HEIGHT - 0.4, s * 10.52), 2.4, 2.1, 0.8) -- the skylight's frame
				-- small ones at different heights between the trusses
				if math.abs(middle) == 44 or math.abs(middle) == 88 or math.abs(middle) == 176 then
					local spot = if (i + s) % 4 < 2 then { -9, 33 } else { 8, 42 }
					local y = 17.6 + i % 3 * 0.8
					if open(middle + spot[1], s * spot[2], 2) then
						Kit.lantern(out, at(middle + spot[1], y, s * spot[2]) * CFrame.Angles(0, math.rad(55), 0), { roof = true, size = 2.8, plain = true, hang = HEIGHT - y - 1.4 })
					end
				end
			end
		end
	end
	return out
end

-- the long walls: each bay between two pilasters gets a string of lights over its panel, snow on the rail
-- and icicles under the cornice. The doors' own fronts are left to their Arcades.
function WinterHall.walls(): { any }
	local out = {}
	local seed = 500
	local posts = {}
	for _, room in Layout.rooms do
		if room.z < 0 then
			for _, from in { 23, 44, 64 } do
				for _, s in { -1, 1 } do
					table.insert(posts, room.x + s * from)
				end
			end
		end
	end
	-- one great snowflake in each wall bay that DecorLayout's winter hall leaves empty
	for s, places in { [-1] = { -165.5, -54, 33.5, 165.5 }, [1] = { -165.5, -78, 33.5, 165.5 } } do
		for _, x in places do
			Kit.lantern(out, at(x, 9.2, s * (WALL - 0.75)), { size = 6.6, plain = true })
		end
	end
	table.sort(posts)
	for _, s in { -1, 1 } do
		for i = 1, #posts - 1 do
			local a, b = posts[i], posts[i + 1]
			local wide = b - a
			seed += 1
			if wide > 30 then
				continue -- a door
			end
			local z = s * WALL
			-- from one pilaster's cap to the next
			if wide > 8 then
				Kit.lights(out, V(a, 19.45, z - s * 1.06), V(b, 19.45, z - s * 1.06), 1.7, { seed = seed, gap = 1.9, size = 0.4, plain = true })
				-- a ridge of snow on the rail, in uneven lengths
				local x = a + 1.3
				local dice = Random.new(seed)
				while x < b - 2.4 do
					local long = math.min(dice:NextNumber(2.2, 6), b - 1.3 - x)
					Kit.snowCap(out, at(x + long / 2, 14.1, z - s * 0.2), long, 0.4, { seed = seed + math.floor(x), thick = dice:NextNumber(0.4, 0.8), over = 0.2, mounds = 0, plain = true })
					x += long + dice:NextNumber(0.3, 1.4)
				end
				Kit.icicles(out, V(a + 1.4, HEIGHT - 2, z - s * 0.6), V(b - 1.4, HEIGHT - 2, z - s * 0.6), { seed = seed, long = 2, gap = 1.3, bunch = 0.7, plain = true })
			end
			Kit.snowCap(out, at(a, 20.1, z - s * 0.45), 2.4, 0.9, { seed = seed, thick = 0.6, over = 0.1, mounds = 0 })
		end
	end
	return out
end

-- the signs and the entry (the shops dress themselves: server/ShopWinter)
function WinterHall.signs(): { any }
	local out = {}
	local west, east = at(-MAX_X, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), at(MAX_X, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	local function icicles(frame: CFrame, wide: number, y: number, z: number, long: number, seed: number)
		Kit.icicles(out, (frame * at(-wide / 2, y, z)).Position, (frame * at(wide / 2, y, z)).Position, { seed = seed, long = long, gap = 0.9, bunch = 0.45 })
	end
	-- the leaderboard: 42 by 18 at y 13; the SMASH A TOY sign: 35 by 7 at y 20, up against the ceiling; ARCADE under it
	Kit.snowCap(out, east * at(0, 22, 0.6), 40, 1, { seed = 71, thick = 0.6, over = 0.2, mounds = 1 })
	icicles(east, 40, 4, 0.75, 1.5, 72)
	icicles(west, 33, 16.5, 2.2, 1.3, 73)
	Kit.snowCap(out, west * at(0, 15.3, 0.75), 14, 0.6, { seed = 74, thick = 0.4, over = 0.15, mounds = 1 })
	for i, x in { -16, 16 } do
		Kit.snowCap(out, west * at(x, 18, 1.5), 3, 3, { seed = 75 + i, thick = 0.4, over = 0.2, mounds = 0 })
	end
	-- Rusty's cart, turned to the spawn as server/Npcs places it: snow on its sign and on the ends of its counter
	local cart = CFrame.lookAt(V(-19, 0, 18), V(0, 0, 0))
	Kit.snowCap(out, cart * at(0, 11.62, 1), 7.2, 0.5, { seed = 90, thick = 0.5, over = 0.2, mounds = 1 })
	for _, s in { -1, 1 } do
		Kit.snowCap(out, cart * at(s * 2.95, 3.125, -2.2), 1.3, 2.5, { seed = 92 + s, thick = 0.4, over = 0.1, mounds = 0 })
	end
	icicles(cart, 6.8, 9.78, 1, 0.9, 94)
	-- the rare toy's plinth keeps its glow; snow lies on its corners
	for _, spec: any in Layout.hallItems do
		if spec.kind == "statue" then
			for i, corner in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				Kit.snowCap(out, at(spec.x + corner[1] * (spec.w / 2 - 0.9), 3.2, spec.z + corner[2] * (spec.d / 2 - 0.9)), 2, 2, { seed = 80 + i, thick = 0.4, over = 0.2, mounds = 1 })
			end
		end
	end
	return out
end

-- every group, by the name of the folder it goes in
WinterHall.Groups = { "floor", "ice", "ceiling", "walls", "signs" }

return WinterHall
