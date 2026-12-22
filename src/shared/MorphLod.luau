-- Turns a model's parts into cubes at two levels of detail, for the upgrade animation (Shared/Morph).
--   voxels  the model's outside in small cubes: what it breaks into and is built back from
--   blocks  the same in a few big cubes: what flies around and spells the word
-- Both are measured from the model: the cubes are as small as the budget allows, and wear its colors.
-- Only for upgrades. Toys that get smashed have their own voxels (VoxelGrid, VoxelFlight).
local MorphLod = {}

-- `y` is the middle of the part it was cut from, which is hidden and shown as one piece
export type Voxel = { at: Vector3, color: Color3, neon: boolean, y: number, block: number }
export type Block = { at: Vector3, color: Color3, neon: boolean }
export type Lod = { cell: number, big: number, voxels: { Voxel }, blocks: { Block }, low: Vector3, high: Vector3 }

type Piece = { inverse: CFrame, at: Vector3, half: Vector3, reach: Vector3, shape: string?, color: Color3, neon: boolean, volume: number, thick: number }

local BLOCK_SHARE = 0.4 -- most big cubes for each small one in the budget
local FINEST = 26 -- cells along the longest side, at most
local TRIES = 6

-- a part says where it is with a CFrame in cf, or with pos and rot
local function frameOf(part: any): CFrame
	if part.cf then
		return part.cf
	end
	local rot = part.rot or { 0, 0, 0 }
	return CFrame.new(part.pos[1], part.pos[2], part.pos[3]) * CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
end

local function read(parts: { any }): ({ Piece }, Vector3, Vector3)
	local pieces: { Piece } = {}
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in parts do
		if (part.transparency or 0) >= 0.5 then
			continue
		end
		local cf, size = frameOf(part), part.size
		local half = Vector3.new(size[1], size[2], size[3]) / 2
		local x, y, z = cf.XVector, cf.YVector, cf.ZVector
		local reach = Vector3.new(
			math.abs(x.X) * half.X + math.abs(y.X) * half.Y + math.abs(z.X) * half.Z,
			math.abs(x.Y) * half.X + math.abs(y.Y) * half.Y + math.abs(z.Y) * half.Z,
			math.abs(x.Z) * half.X + math.abs(y.Z) * half.Y + math.abs(z.Z) * half.Z
		)
		low, high = low:Min(cf.Position - reach), high:Max(cf.Position + reach)
		local sides = { size[1], size[2], size[3] }
		table.sort(sides)
		table.insert(pieces, {
			inverse = cf:Inverse(), at = cf.Position, half = half, reach = reach, shape = part.shape,
			color = Color3.fromRGB(part.color[1], part.color[2], part.color[3]), neon = part.material == "Neon",
			volume = size[1] * size[2] * size[3], thick = sides[2],
		})
	end
	-- the small pieces last: they are the detail that sits on the big ones
	table.sort(pieces, function(a, b)
		return a.volume > b.volume
	end)
	return pieces, low, high
end

-- which piece fills each cell of a grid with this cell size
local function fill(pieces: { Piece }, low: Vector3, high: Vector3, cell: number): ({ [number]: Piece }, Vector3, number, number, number)
	local span = high - low
	local nx, ny, nz = math.max(1, math.ceil(span.X / cell - 0.05)), math.max(1, math.ceil(span.Y / cell - 0.05)), math.max(1, math.ceil(span.Z / cell - 0.05))
	-- centred on the model, standing on its floor
	local from = Vector3.new((low.X + high.X - nx * cell) / 2, low.Y, (low.Z + high.Z - nz * cell) / 2)
	local cells: { [number]: Piece } = {}
	local least = cell * 0.5
	for i, piece in pieces do
		if piece.thick < cell * 0.45 and i > 1 then
			continue -- a bolt would grow into a whole cube
		end
		-- a sheet or a rod thinner than a cell still fills one
		local hx, hy, hz = math.max(piece.half.X, least), math.max(piece.half.Y, least), math.max(piece.half.Z, least)
		local a = (piece.at - piece.reach - from) / cell
		local b = (piece.at + piece.reach - from) / cell
		for x = math.clamp(math.floor(a.X), 0, nx - 1), math.clamp(math.floor(b.X), 0, nx - 1) do
			for y = math.clamp(math.floor(a.Y), 0, ny - 1), math.clamp(math.floor(b.Y), 0, ny - 1) do
				for z = math.clamp(math.floor(a.Z), 0, nz - 1), math.clamp(math.floor(b.Z), 0, nz - 1) do
					local p = piece.inverse * (from + Vector3.new(x + 0.5, y + 0.5, z + 0.5) * cell)
					local inside
					if piece.shape == "Cylinder" then
						inside = math.abs(p.X) <= hx and (p.Y / hy) ^ 2 + (p.Z / hz) ^ 2 <= 1
					elseif piece.shape == "Ball" then
						inside = (p.X / hx) ^ 2 + (p.Y / hy) ^ 2 + (p.Z / hz) ^ 2 <= 1
					else
						inside = math.abs(p.X) <= hx and math.abs(p.Y) <= hy and math.abs(p.Z) <= hz
					end
					if inside then
						cells[x + nx * (y + ny * z)] = piece
					end
				end
			end
		end
	end
	return cells, from, nx, ny, nz
end

-- the cells that can be seen from outside, from the ground up
local function shell(cells: { [number]: Piece }, nx: number, ny: number, nz: number): { number }
	local out = {}
	for key in cells do
		local x, y, z = key % nx, key // nx % ny, key // (nx * ny)
		if x == 0 or y == 0 or z == 0 or x == nx - 1 or y == ny - 1 or z == nz - 1
			or not (cells[key - 1] and cells[key + 1] and cells[key - nx] and cells[key + nx] and cells[key - nx * ny] and cells[key + nx * ny]) then
			table.insert(out, key)
		end
	end
	table.sort(out, function(a, b)
		local ya, yb = a // nx % ny, b // nx % ny
		return if ya == yb then a < b else ya < yb
	end)
	return out
end

-- groups the voxels into cubes `times` as wide, each in the color most of its voxels have
local function group(voxels: { Voxel }, from: Vector3, cell: number, times: number): { Block }
	local blocks: { Block } = {}
	local index: { [number]: number } = {}
	local votes: { { [string]: number } } = {}
	local most: { number } = {}
	for _, voxel in voxels do
		local at = (voxel.at - from) / (cell * times)
		local x, y, z = math.floor(at.X), math.floor(at.Y), math.floor(at.Z)
		local key = x + 1000 * (y + 1000 * z)
		local i = index[key]
		if not i then
			i = #blocks + 1
			index[key] = i
			blocks[i] = { at = from + Vector3.new(x + 0.5, y + 0.5, z + 0.5) * cell * times, color = voxel.color, neon = voxel.neon }
			votes[i], most[i] = {}, 0
		end
		voxel.block = i
		local color = voxel.color
		local name = `{color.R},{color.G},{color.B}`
		local count = (votes[i][name] or 0) + (if voxel.neon then 1.5 else 1) -- lit pieces are what a thing is known by
		votes[i][name] = count
		if count > most[i] then
			most[i] = count
			blocks[i].color, blocks[i].neon = color, voxel.neon
		end
	end
	return blocks
end

-- `limit` is the most voxels there may be; the cells are made as small as that allows
function MorphLod.of(parts: { any }, limit: number): Lod
	local pieces, low, high = read(parts)
	if #pieces == 0 then
		return { cell = 1, big = 2, voxels = {}, blocks = {}, low = Vector3.zero, high = Vector3.zero }
	end
	local span = high - low
	local finest = math.max(span.X, span.Y, span.Z) / FINEST
	local cell = math.max(finest, math.sqrt(2 * (span.X * span.Y + span.Y * span.Z + span.X * span.Z) / limit) * 0.9)
	local best: any = nil
	for _ = 1, TRIES do
		local cells, from, nx, ny, nz = fill(pieces, low, high, cell)
		local keys = shell(cells, nx, ny, nz)
		local fits = #keys <= limit
		if fits and (not best or cell < best.cell) then
			best = { cell = cell, cells = cells, keys = keys, from = from, nx = nx, ny = ny }
		end
		if fits and (#keys > limit * 0.8 or cell <= finest * 1.001) then
			break
		end
		local better = math.max(finest, cell * math.sqrt(#keys / (limit * 0.9)))
		cell = if not fits then math.max(better, cell * 1.04) elseif best and better >= best.cell then best.cell * 0.94 else better
	end
	while not best do -- an awkward shape: coarser until it fits
		cell *= 1.15
		local cells, from, nx, ny, nz = fill(pieces, low, high, cell)
		local keys = shell(cells, nx, ny, nz)
		if #keys <= limit then
			best = { cell = cell, cells = cells, keys = keys, from = from, nx = nx, ny = ny }
		end
	end
	local voxels: { Voxel } = {}
	for i, key in best.keys do
		local piece: Piece = best.cells[key]
		local x, y, z = key % best.nx, key // best.nx % best.ny, key // (best.nx * best.ny)
		voxels[i] = { at = best.from + Vector3.new(x + 0.5, y + 0.5, z + 0.5) * best.cell, color = piece.color, neon = piece.neon, y = piece.at.Y, block = 0 }
	end
	local times = 1
	local blocks: { Block }
	repeat
		times += 1
		blocks = group(voxels, best.from, best.cell, times)
	until #blocks <= math.max(12, limit * BLOCK_SHARE) or times >= 6
	return { cell = best.cell, big = best.cell * times, voxels = voxels, blocks = blocks, low = low, high = high }
end

return MorphLod
