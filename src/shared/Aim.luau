--!strict
-- Where an attack should land: the spot on the toy where the weapon in hand breaks off the most,
-- counting whatever is left hanging and falls. Pure logic in voxel coordinates, so it is tested
-- outside Studio. The client picks the spot (client/AutoAim); the server still checks every hit.
local Cuts = require(script.Parent.Cuts)
local VoxelGrid = require(script.Parent.VoxelGrid)

local Aim = {}

export type Spot = { x: number, y: number, z: number }

local FINE = 700 -- voxels; past this the toy is judged in blocks, or a look would cost a frame

-- The grid to judge aims on, and how many voxels across each of its cells is. Big toys are read in
-- 2x2x2 blocks, which is about eight times less work and still shows the thick parts and the necks.
function Aim.coarse(grid: any): (any, number)
	if grid.count <= FINE then
		return grid, 1
	end
	local small: any = setmetatable({
		gx = (grid.gx + 1) // 2, gy = (grid.gy + 1) // 2, gz = (grid.gz + 1) // 2,
		cells = {}, count = 0, coreCount = 0, total = 0, coreTotal = 0,
	}, VoxelGrid)
	for _, v in grid.cells do
		local x, y, z = v.x // 2, v.y // 2, v.z // 2
		local key = small:key(x, y, z)
		local cell = small.cells[key]
		if not cell then
			small.cells[key] = { x = x, y = y, z = z, p = v.p, core = v.core }
			small.count += 1
		elseif v.core then
			cell.core = true -- the core holds things up, so a block with any of it does too
		end
	end
	for _, cell in small.cells do
		if cell.core then
			small.coreCount += 1
		end
	end
	return small, 2
end

-- the same "random" every time, so a spot's score does not change between looks
local function steady(n: number): number
	return (n + 1) // 2
end

-- up to `count` spots spread over the outside the player can see, none higher than `maxY`
function Aim.candidates(grid: any, fromX: number, fromZ: number, maxY: number, count: number): { Spot }
	local from = { x = 0, y = 0, z = 0, fromX = fromX, fromZ = fromZ }
	local skin = {}
	for _, v in Cuts.surface(grid, from) do
		if v.y + 0.5 <= maxY then
			table.insert(skin, v)
		end
	end
	if #skin == 0 then
		skin = Cuts.surface(grid, nil)
	end
	-- nearest the player first, so every spot taken is on the near side of its patch
	local function far(v: any): number
		return (v.x + 0.5 - fromX) ^ 2 + (v.z + 0.5 - fromZ) ^ 2
	end
	table.sort(skin, function(a: any, b: any)
		if a.y ~= b.y then
			return a.y < b.y
		end
		local da, db = far(a), far(b)
		if da == db then
			return grid:key(a.x, a.y, a.z) < grid:key(b.x, b.y, b.z)
		end
		return da < db
	end)
	local out = {}
	local n = math.min(count, #skin)
	for i = 1, n do
		local v = skin[math.floor((i - 0.5) * #skin / n) + 1]
		table.insert(out, { x = v.x + 0.5, y = v.y + 0.5, z = v.z + 0.5 })
	end
	return out
end

-- Higher is better. What comes off counts first; between equals, a tight bite out of the thick
-- of the toy beats one strung out over thin ends, then the spot nearer the player.
function Aim.score(grid: any, cut: string?, shape: { number }, n: number, spot: Spot, fromX: number, fromZ: number): number
	local where = { x = spot.x, y = spot.y, z = spot.z, fromX = fromX, fromZ = fromZ }
	local keys = Cuts.pick(grid, cut, where, n, shape, steady)
	local gone = grid.count - grid.coreCount - grid:ordinaryAfter(keys)
	local spread = 0
	for _, key in keys do
		local v = grid.cells[key]
		spread += math.sqrt((v.x + 0.5 - spot.x) ^ 2 + (v.y + 0.5 - spot.y) ^ 2 + (v.z + 0.5 - spot.z) ^ 2)
	end
	spread /= math.max(1, #keys)
	local away = math.sqrt((spot.x - fromX) ^ 2 + (spot.z - fromZ) ^ 2)
	return gone - spread * 0.5 - away * 0.02
end

return Aim
