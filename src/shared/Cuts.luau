--!strict
--!native
-- Which voxels a hit removes. Each cut is a different way of breaking a toy. Pure logic
-- (no Roblox types), so it can be tested outside Studio. Points are in voxel coordinates.

local Cuts = {}

export type Aim = {
	x: number, -- where the hit lands
	y: number,
	z: number,
	fromX: number, -- where the player stands
	fromZ: number,
}

local NEIGHBORS = { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }

-- the `n` non-core voxels with the lowest score, best first; ties go to the lower key. Only the best
-- `n` are held, in a heap with the worst on top, so a big toy costs no table per voxel and no full sort.
local function lowest(grid: any, n: number, score: (any) -> number): { number }
	local keys: { number }, scores: { number } = {}, {}
	local held = 0
	local function worse(a: number, b: number): boolean
		return scores[a] > scores[b] or (scores[a] == scores[b] and keys[a] > keys[b])
	end
	local function swap(a: number, b: number)
		keys[a], keys[b] = keys[b], keys[a]
		scores[a], scores[b] = scores[b], scores[a]
	end
	local function sink(at: number, size: number)
		while true do
			local child = at * 2
			if child > size then
				return
			end
			if child < size and worse(child + 1, child) then
				child += 1
			end
			if not worse(child, at) then
				return
			end
			swap(child, at)
			at = child
		end
	end
	for key, v in grid.cells do
		if v.core then
			continue
		end
		local s = score(v)
		if held < n then
			held += 1
			keys[held], scores[held] = key, s
			local at = held
			while at > 1 and worse(at, at // 2) do
				swap(at, at // 2)
				at //= 2
			end
		elseif held > 0 and (s < scores[1] or (s == scores[1] and key < keys[1])) then
			keys[1], scores[1] = key, s
			sink(1, held)
		end
	end
	-- the worst goes to the end each time, which leaves the best first
	for size = held, 2, -1 do
		swap(1, size)
		sink(1, size - 1)
	end
	return keys
end

-- non-core voxels with an open face, in a fixed order; `facing` keeps those the player can see
local function surface(grid: any, aim: Aim?): { any }
	local found = {}
	local cells, gx, gy, gz = grid.cells, grid.gx, grid.gy, grid.gz
	for _, key in grid:allKeys() do
		local v = cells[key]
		if v.core then
			continue
		end
		for _, n in NEIGHBORS do
			local x, y, z = v.x + n[1], v.y + n[2], v.z + n[3]
			local inside = x >= 0 and y >= 0 and z >= 0 and x < gx and y < gy and z < gz
			if inside and cells[x + gx * (z + gz * y) + 1] then
				continue
			end
			if aim and n[1] * (aim.fromX - grid.gx / 2) + n[3] * (aim.fromZ - grid.gz / 2) <= 0 and n[2] ~= 1 then
				continue
			end
			table.insert(found, v)
			break
		end
	end
	return found
end

local function squared(v: any, x: number, y: number, z: number): number
	local dx, dy, dz = v.x + 0.5 - x, v.y + 0.5 - y, v.z + 0.5 - z
	return dx * dx + dy * dy + dz * dz
end

-- bites around several points at once, so the voxels are shared between them
local function bites(grid: any, n: number, seeds: { any }): { number }
	return lowest(grid, n, function(v)
		local best = math.huge
		for _, seed in seeds do
			best = math.min(best, squared(v, seed[1], seed[2], seed[3]))
		end
		return best
	end)
end

local function scattered(grid: any, aim: Aim?, count: number, random: (number) -> number): { any }
	local skin = surface(grid, aim)
	local seeds = {}
	for _ = 1, math.min(count, #skin) do
		local v = table.remove(skin, random(#skin)) :: any
		table.insert(seeds, { v.x + 0.5, v.y + 0.5, v.z + 0.5 })
	end
	return seeds
end

-- distance from a line starting at the hit and running into the toy: (squared off-line, along)
local function lineInto(grid: any, aim: Aim): (any) -> (number, number)
	local dx, dz = grid.gx / 2 - aim.x, grid.gz / 2 - aim.z
	if dx * dx + dz * dz < 0.25 then
		dx, dz = aim.x - aim.fromX, aim.z - aim.fromZ
	end
	local length = math.sqrt(dx * dx + dz * dz)
	if length < 1e-6 then
		dx, dz, length = 0, 1, 1
	end
	dx, dz = dx / length, dz / length
	return function(v)
		local rx, rz = v.x + 0.5 - aim.x, v.z + 0.5 - aim.z
		local along = rx * dx + rz * dz
		local off = squared(v, aim.x, aim.y, aim.z) - along * along
		if along < -1 then
			off += (along + 1) * (along + 1)
		end
		return off, along
	end
end

local Patterns: { [string]: (any, Aim, number, { number }, (number) -> number) -> { number } } = {}

-- a ball, slice or column around the hit, depending on the tool's shape
Patterns.ball = function(grid, aim, n, shape)
	local wx, wy, wz = 1, 1, 1
	if shape then
		wx, wy, wz = shape[1], shape[2], shape[3]
	end
	return lowest(grid, n, function(v)
		local dx, dy, dz = v.x + 0.5 - aim.x, v.y + 0.5 - aim.y, v.z + 0.5 - aim.z
		return wx * dx * dx + wy * dy * dy + wz * dz * dz
	end)
end

-- the hit and its mirror image on the other side of the toy
Patterns.pair = function(grid, aim, n)
	return bites(grid, n, { { aim.x, aim.y, aim.z }, { grid.gx - aim.x, aim.y, grid.gz - aim.z } })
end

-- four knuckle craters side by side across the face that was punched
Patterns.knuckles = function(grid, aim, n)
	local dx, dz = aim.x - aim.fromX, aim.z - aim.fromZ
	local length = math.max(1e-6, math.sqrt(dx * dx + dz * dz))
	local ax, az = -dz / length, dx / length -- across the punch
	local seeds = {}
	for i = -1.5, 1.5 do
		table.insert(seeds, { aim.x + ax * i * 1.6, aim.y + (if math.abs(i) < 1 then 0.4 else 0), aim.z + az * i * 1.6 })
	end
	return bites(grid, n, seeds)
end

-- a narrow hole bored straight through
Patterns.tunnel = function(grid, aim, n)
	local measure = lineInto(grid, aim)
	return lowest(grid, n, function(v)
		local off, along = measure(v)
		return off * 10 + along * 0.2
	end)
end

-- small holes all over the side facing the player
Patterns.scatter = function(grid, aim, n, _, random)
	return bites(grid, n, scattered(grid, aim, 7, random))
end

-- small mouthfuls anywhere on the outside
Patterns.nibble = function(grid, _, n, _, random)
	return bites(grid, n, scattered(grid, nil, 3, random))
end

-- flattens from the top down, mostly under the hit
Patterns.crush = function(grid, aim, n)
	return lowest(grid, n, function(v)
		local dx, dz = v.x + 0.5 - aim.x, v.z + 0.5 - aim.z
		return (grid.gy - v.y) * 4 + (dx * dx + dz * dz) * 0.15
	end)
end

-- one level slice; whatever it cuts off then falls on its own
Patterns.layer = function(grid, aim, n)
	local level = math.clamp(math.floor(aim.y), 1, grid.gy - 1)
	return lowest(grid, n, function(v)
		local dx, dz = v.x + 0.5 - aim.x, v.z + 0.5 - aim.z
		return math.abs(v.y - level) * 100000 + dx * dx + dz * dz
	end)
end

-- drills in from the hit, then blows out from inside
Patterns.burrow = function(grid, aim, n)
	local x, y, z = (aim.x + grid.gx / 2) / 2, aim.y, (aim.z + grid.gz / 2) / 2
	local measure = lineInto(grid, aim)
	local depth = math.sqrt((x - aim.x) ^ 2 + (z - aim.z) ^ 2)
	return lowest(grid, n, function(v)
		local off, along = measure(v)
		local inner = squared(v, x, y, z)
		return if along <= depth then math.min(inner, off * 6) else inner
	end)
end

Cuts.Patterns = Patterns
Cuts.surface = surface -- outside voxels, for choosing where to aim (Aim.luau)

function Cuts.pick(
	grid: any,
	cut: string?,
	aim: Aim,
	n: number,
	shape: { number },
	random: (number) -> number
): { number }
	local pattern = Patterns[cut or "ball"] or Patterns.ball
	return pattern(grid, aim, n, shape, random)
end

return Cuts
