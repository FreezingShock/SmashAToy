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

export type Slab = Box & { grow: { number } } -- voxels it stands out by: left, down, back, right, up, front

local LAYERS = 2 -- how many boxes may lie on top of each other
local STEP = 0.15 -- voxels each one stands out from the one under it

-- About a quarter fewer boxes than `shell`, for toys seen small: a box may run on under spots of other
-- colors, and those lie on top of it, a hair higher where they can be seen. The biggest colors go first.
function VoxelGrid.display(self: Grid, palette: { { kind: string } }): { Slab }
	local cells = self.cells
	local function clear(v: Voxel): boolean
		return palette[v.p].kind == "Glass"
	end
	local function at(x: number, y: number, z: number): (number?, Voxel?)
		if x < 0 or y < 0 or z < 0 or x >= self.gx or y >= self.gy or z >= self.gz then
			return nil, nil
		end
		local key = self:key(x, y, z)
		return key, cells[key]
	end
	local function solid(x: number, y: number, z: number): boolean
		local _, v = at(x, y, z)
		return v ~= nil and not clear(v)
	end
	local open, count, order = {}, {}, {}
	for key, v in cells do
		for _, n in NEIGHBORS do
			if not solid(v.x + n[1], v.y + n[2], v.z + n[3]) then
				open[key] = true
				count[v.p] = (count[v.p] or 0) + 1
				table.insert(order, key)
				break
			end
		end
	end
	table.sort(order, function(a, b)
		local p, q = cells[a].p, cells[b].p
		if p == q then
			return a < b
		elseif count[p] ~= count[q] then
			return count[p] > count[q]
		end
		return p < q
	end)

	local done: { [number]: boolean } = {}
	local level: { [number]: number } = {}
	local slabs: { Slab } = {}
	for _, start in order do
		if done[start] then
			continue
		end
		local v = cells[start]
		local see = clear(v)
		-- how many voxels of its own a layer of the box would show, or nil if the box may not go there
		local function gain(a: { number }, b: { number }): number?
			local own = 0
			for x = a[1], b[1] do
				for y = a[2], b[2] do
					for z = a[3], b[3] do
						local key, c = at(x, y, z)
						if not key or not c or done[key] then
							return nil
						end
						local mine = c.p == v.p and open[key] == true
						if see and not mine then
							return nil
						elseif not mine and (clear(c) or (open[key] and (level[key] or 0) >= LAYERS)) then
							return nil
						end
						own += if mine then 1 else 0
					end
				end
			end
			return own
		end
		local low, high = { v.x, v.y, v.z }, { v.x, v.y, v.z }
		local grew = true
		while grew do
			grew = false
			for axis = 1, 3 do
				for _, way in { 1, -1 } do
					local far, step = 0, 0
					while true do
						step += 1
						local a, b = table.clone(low), table.clone(high)
						local place = if way > 0 then high[axis] + step else low[axis] - step
						a[axis], b[axis] = place, place
						local own = gain(a, b)
						if not own then
							break
						elseif own > 0 then
							far = step -- it never ends on somebody else's color
						end
					end
					if far > 0 then
						grew = true
						if way > 0 then
							high[axis] += far
						else
							low[axis] -= far
						end
					end
				end
			end
		end
		local top = 0
		local covered = {}
		for x = low[1], high[1] do
			for y = low[2], high[2] do
				for z = low[3], high[3] do
					local key = self:key(x, y, z)
					if open[key] and cells[key].p == v.p then
						done[key] = true
						top = math.max(top, level[key] or 0)
					elseif open[key] then
						table.insert(covered, key)
					end
				end
			end
		end
		for _, key in covered do
			level[key] = math.max(level[key] or 0, top + 1)
		end
		local grow = { 0, 0, 0, 0, 0, 0 }
		if top > 0 then
			-- only the sides that look out on open air: the others would cover the neighbours
			for x = low[1], high[1] do
				for y = low[2], high[2] do
					for z = low[3], high[3] do
						if x == low[1] and not solid(x - 1, y, z) then
							grow[1] = top * STEP
						end
						if y == low[2] and not solid(x, y - 1, z) then
							grow[2] = top * STEP
						end
						if z == low[3] and not solid(x, y, z - 1) then
							grow[3] = top * STEP
						end
						if x == high[1] and not solid(x + 1, y, z) then
							grow[4] = top * STEP
						end
						if y == high[2] and not solid(x, y + 1, z) then
							grow[5] = top * STEP
						end
						if z == high[3] and not solid(x, y, z + 1) then
							grow[6] = top * STEP
						end
					end
				end
			end
		end
		table.insert(slabs, { x = low[1], y = low[2], z = low[3], w = high[1] - low[1] + 1, h = high[2] - low[2] + 1,
			d = high[3] - low[3] + 1, p = v.p, keys = {}, grow = grow })
	end
	return slabs
end

function VoxelGrid.allKeys(self: Grid): { number }
	return sortedKeys(self.cells)
end

-- everything but the Core
function VoxelGrid.ordinary(self: Grid): { number }
	local keys = {}
	for _, key in sortedKeys(self.cells) do
		if not self.cells[key].core then
			table.insert(keys, key)
		end
	end
	return keys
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
