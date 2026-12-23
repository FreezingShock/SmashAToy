--!strict
--!native
-- Pure voxel logic (no Roblox types), so it can be tested outside Studio.
-- Toy format v1: blocks = { {x, y, z, w, h, d, paletteIndex} }, min corner, y up, 1-based palette.

local VoxelGrid = {}
VoxelGrid.__index = VoxelGrid

export type Voxel = { x: number, y: number, z: number, p: number, core: boolean }
export type Box = { x: number, y: number, z: number, w: number, h: number, d: number, p: number, keys: { number } }
export type Toy = {
	id: string,
	name: string,
	rarity: string,
	grid: { number },
	palette: { { color: { number }, kind: string } },
	blocks: { { number } },
}

export type Grid = typeof(setmetatable(
	{} :: {
		gx: number,
		gy: number,
		gz: number,
		cells: { [number]: Voxel },
		count: number,
		coreCount: number,
		total: number,
		coreTotal: number,
	},
	VoxelGrid
))

local NEIGHBORS = { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }

function VoxelGrid.key(self: Grid, x: number, y: number, z: number): number
	return x + self.gx * (z + self.gz * y) + 1
end

function VoxelGrid.new(toy: Toy): Grid
	local self: Grid = setmetatable({
		gx = toy.grid[1],
		gy = toy.grid[2],
		gz = toy.grid[3],
		cells = {},
		count = 0,
		coreCount = 0,
		total = 0,
		coreTotal = 0,
	}, VoxelGrid)
	for _, b in toy.blocks do
		local x, y, z, w, h, d, p = b[1], b[2], b[3], b[4], b[5], b[6], b[7]
		local entry = toy.palette[p]
		assert(entry, "block uses a palette index that does not exist")
		local core = entry.kind == "Gem"
		for ix = x, x + w - 1 do
			for iy = y, y + h - 1 do
				for iz = z, z + d - 1 do
					assert(
						ix >= 0 and iy >= 0 and iz >= 0 and ix < self.gx and iy < self.gy and iz < self.gz,
						"block is outside the grid"
					)
					local key = VoxelGrid.key(self, ix, iy, iz)
					if not self.cells[key] then
						self.cells[key] = { x = ix, y = iy, z = iz, p = p, core = core }
						self.count += 1
						if core then
							self.coreCount += 1
						end
					end
				end
			end
		end
	end
	self.total = self.count
	self.coreTotal = self.coreCount
	return self
end

local function sortedKeys(cells: { [number]: Voxel }): { number }
	local keys = {}
	for key in cells do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

-- Greedy merge of the given voxels (same palette index) into boxes, edges capped at maxEdge.
function VoxelGrid.merge(self: Grid, keys: { number }, maxEdge: number): { Box }
	local open: { [number]: boolean } = {}
	for _, key in keys do
		if self.cells[key] then
			open[key] = true
		end
	end
	local order = table.clone(keys)
	table.sort(order)
	local boxes: { Box } = {}

	local function fits(x: number, y: number, z: number, p: number): boolean
		if x >= self.gx or y >= self.gy or z >= self.gz then
			return false
		end
		local key = self:key(x, y, z)
		return open[key] == true and self.cells[key].p == p
	end

	for _, start in order do
		if not open[start] then
			continue
		end
		local v = self.cells[start]
		local w, h, d = 1, 1, 1
		while w < maxEdge and fits(v.x + w, v.y, v.z, v.p) do
			w += 1
		end
		local function rowFits(z: number, y: number): boolean
			for x = v.x, v.x + w - 1 do
				if not fits(x, y, z, v.p) then
					return false
				end
			end
			return true
		end
		while d < maxEdge and rowFits(v.z + d, v.y) do
			d += 1
		end
		local function layerFits(y: number): boolean
			for z = v.z, v.z + d - 1 do
				if not rowFits(z, y) then
					return false
				end
			end
			return true
		end
		while h < maxEdge and layerFits(v.y + h) do
			h += 1
		end
		local used = {}
		for x = v.x, v.x + w - 1 do
			for y = v.y, v.y + h - 1 do
				for z = v.z, v.z + d - 1 do
					local key = self:key(x, y, z)
					open[key] = nil
					table.insert(used, key)
				end
			end
		end
		table.insert(boxes, { x = v.x, y = v.y, z = v.z, w = w, h = h, d = d, p = v.p, keys = used })
	end
	return boxes
end

-- The fewest boxes that look like the whole toy: voxels nobody can see are left out, and boxes
-- may run through them. For showing a toy, not for smashing one.
function VoxelGrid.shell(self: Grid, palette: { { kind: string } }): { Box }
	local cells = self.cells
	local function solid(x: number, y: number, z: number): boolean
		if x < 0 or y < 0 or z < 0 or x >= self.gx or y >= self.gy or z >= self.gz then
			return false
		end
		local v = cells[self:key(x, y, z)]
		return v ~= nil and palette[v.p].kind ~= "Glass"
	end
	local order, hidden, done = {}, {}, {}
	for key, v in cells do
		local open = false
		for _, n in NEIGHBORS do
			if not solid(v.x + n[1], v.y + n[2], v.z + n[3]) then
				open = true
				break
			end
		end
		if open then
			table.insert(order, key)
		else
			hidden[key] = true
		end
	end
	table.sort(order)
	local boxes: { Box } = {}
	for _, start in order do
		if done[start] then
			continue
		end
		local v = cells[start]
		local function fits(x: number, y: number, z: number): boolean
			if x >= self.gx or y >= self.gy or z >= self.gz then
				return false
			end
			local key = self:key(x, y, z)
			return hidden[key] or (cells[key] ~= nil and cells[key].p == v.p and not done[key])
		end
		local w, h, d = 1, 1, 1
		while fits(v.x + w, v.y, v.z) do
			w += 1
		end
		local function rowFits(z: number, y: number): boolean
			for x = v.x, v.x + w - 1 do
				if not fits(x, y, z) then
					return false
				end
			end
			return true
		end
		while rowFits(v.z + d, v.y) do
			d += 1
		end
		local function layerFits(y: number): boolean
			for z = v.z, v.z + d - 1 do
				if not rowFits(z, y) then
					return false
				end
			end
			return true
		end
		while layerFits(v.y + h) do
			h += 1
		end
		for x = v.x, v.x + w - 1 do
			for y = v.y, v.y + h - 1 do
				for z = v.z, v.z + d - 1 do
					done[self:key(x, y, z)] = true
				end
			end
		end
		table.insert(boxes, { x = v.x, y = v.y, z = v.z, w = w, h = h, d = d, p = v.p, keys = {} })
	end
	return boxes
end

function VoxelGrid.allKeys(self: Grid): { number }
	return sortedKeys(self.cells)
end

function VoxelGrid.remove(self: Grid, keys: { number }): { Voxel }
	local removed = {}
	for _, key in keys do
		local v = self.cells[key]
		if v then
			self.cells[key] = nil
			self.count -= 1
			if v.core then
				self.coreCount -= 1
			end
			table.insert(removed, v)
		end
	end
	return removed
end

-- Voxels no longer face-connected to the ground layer. The core is held in place until the end.
function VoxelGrid.floating(self: Grid): { number }
	-- every hit on the server runs this over the whole toy, so neighbours are plain key offsets
	local cells = self.cells
	local lastX, lastY, lastZ = self.gx - 1, self.gy - 1, self.gz - 1
	local row, layer = self.gx, self.gx * self.gz
	local seen: { [number]: boolean } = {}
	local queue: { number } = {}
	local found = 0
	local function reach(key: number)
		if cells[key] and not seen[key] then
			seen[key] = true
			found += 1
			queue[found] = key
		end
	end
	for key, v in cells do
		if v.y == 0 or v.core then
			reach(key)
		end
	end
	local head = 1
	while head <= found do
		local key = queue[head]
		local v = cells[key]
		head += 1
		if v.x < lastX then
			reach(key + 1)
		end
		if v.x > 0 then
			reach(key - 1)
		end
		if v.y < lastY then
			reach(key + layer)
		end
		if v.y > 0 then
			reach(key - layer)
		end
		if v.z < lastZ then
			reach(key + row)
		end
		if v.z > 0 then
			reach(key - row)
		end
	end
	local loose = {}
	for key in cells do
		if not seen[key] then
			table.insert(loose, key)
		end
	end
	table.sort(loose)
	return loose
end

-- How many non-core voxels would be left if `keys` were removed and whatever that leaves
-- hanging fell off. The grid is not changed.
function VoxelGrid.ordinaryAfter(self: Grid, keys: { number }): number
	local cells = table.clone(self.cells)
	local trial = setmetatable({}, { __index = self }) :: any
	trial.cells, trial.count, trial.coreCount = cells, self.count, self.coreCount
	trial:remove(keys)
	trial:remove(trial:floating())
	return trial.count - trial.coreCount
end

-- The `n` non-core voxels nearest to a point given in voxel coordinates. `shape` weights
-- the x, y and z distances, so a tool can cut a slice or a column instead of a ball.
function VoxelGrid.nearest(self: Grid, px: number, py: number, pz: number, n: number, shape: { number }?): { number }
	local wx, wy, wz = 1, 1, 1
	if shape then
		wx, wy, wz = shape[1], shape[2], shape[3]
	end
	local list: { { key: number, dist: number } } = {}
	for key, v in self.cells do
		if not v.core then
			local dx, dy, dz = v.x + 0.5 - px, v.y + 0.5 - py, v.z + 0.5 - pz
			table.insert(list, { key = key, dist = wx * dx * dx + wy * dy * dy + wz * dz * dz })
		end
	end
	table.sort(list, function(a, b)
		if a.dist == b.dist then
			return a.key < b.key
		end
		return a.dist < b.dist
	end)
	local out = {}
	for i = 1, math.min(n, #list) do
		table.insert(out, list[i].key)
	end
	return out
end

export type Chunk = { x: number, y: number, z: number, w: number, h: number, d: number, p: number, voxels: number }

-- place along a Z-order curve: voxels near each other in the list are near each other in the toy
local function curve(v: Voxel): number
	local out, bit, x, y, z = 0, 1, v.x, v.y, v.z
	while x > 0 or y > 0 or z > 0 do
		out += (x % 2 + 2 * (z % 2) + 4 * (y % 2)) * bit
		bit *= 8
		x, y, z = x // 2, y // 2, z // 2
	end
	return out
end

-- Groups removed voxels into `maxChunks` debris pieces of nearly equal size, fewer only when there
-- are not that many voxels. No voxel is lost.
function VoxelGrid.chunk(voxels: { Voxel }, maxChunks: number): { Chunk }
	if #voxels == 0 or maxChunks < 1 then
		return {}
	end
	local order: { { v: Voxel, at: number } } = {}
	for _, v in voxels do
		table.insert(order, { v = v, at = curve(v) })
	end
	table.sort(order, function(a, b)
		return a.at < b.at
	end)
	local n = math.min(maxChunks, #order)
	local chunks = {}
	local from = 1
	for i = 1, n do
		local to = (#order * i) // n
		local count = to - from + 1
		local first = order[from].v
		local x0, y0, z0, x1, y1, z1 = first.x, first.y, first.z, first.x, first.y, first.z
		local sx, sy, sz = 0, 0, 0
		local colors: { [number]: number } = {}
		local p, most = first.p, 0
		for j = from, to do
			local v = order[j].v
			x0, y0, z0 = math.min(x0, v.x), math.min(y0, v.y), math.min(z0, v.z)
			x1, y1, z1 = math.max(x1, v.x), math.max(y1, v.y), math.max(z1, v.z)
			sx, sy, sz = sx + v.x + 0.5, sy + v.y + 0.5, sz + v.z + 0.5
			colors[v.p] = (colors[v.p] or 0) + 1
			if colors[v.p] > most then
				p, most = v.p, colors[v.p]
			end
		end
		-- no wider than a cube of that many voxels, so a run that jumps across the toy stays small
		local side = 1
		while side < 3 and side * side * side < count do
			side += 1
		end
		local w, h, d = math.min(x1 - x0 + 1, side), math.min(y1 - y0 + 1, side), math.min(z1 - z0 + 1, side)
		table.insert(chunks, {
			x = math.floor(sx / count - w / 2 + 0.5),
			y = math.floor(sy / count - h / 2 + 0.5),
			z = math.floor(sz / count - d / 2 + 0.5),
			w = w,
			h = h,
			d = d,
			p = p,
			voxels = count,
		})
		from = to + 1
	end
	return chunks
end

return VoxelGrid
