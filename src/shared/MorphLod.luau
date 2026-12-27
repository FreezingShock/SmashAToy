-- Turns a model's parts into cubes at two levels of detail, for the upgrade animation (Shared/Morph).
--   voxels  the model's outside in small cubes: what it breaks into and is built back from
--   blocks  the same in a few big cubes: what flies around and spells the word
-- Both are measured from the model: the cubes are as small as the budget allows, wear its colors and
-- lie along its own axes, so a thing that stands turned still has straight edges.
-- Only for upgrades. Toys that get smashed have their own voxels (VoxelGrid, VoxelFlight).
local MorphLod = {}

-- `turn` is how every cube is turned.
-- `y` is the middle of the part it was cut from, which is hidden and shown as one piece
export type Voxel = { at: Vector3, color: Color3, neon: boolean, y: number, block: number }
export type Block = { at: Vector3, color: Color3, neon: boolean }
export type Lod = { cell: number, big: number, turn: CFrame, voxels: { Voxel }, blocks: { Block }, low: Vector3, high: Vector3 }

type Piece = { inverse: CFrame, at: Vector3, half: Vector3, reach: Vector3, shape: string?, color: Color3, neon: boolean, volume: number, thick: number, long: number, leans: boolean }

MorphLod.Clear = 0.5 -- parts this see-through, or more, are not turned to cubes

local BLOCK_SHARE = 0.4 -- most big cubes for each small one in the budget
local FINEST = 26 -- cells along the longest side, at most
local TRIES = 6
local THIN = 0.45 -- of a cell: a bolt thinner than this is left out, and a rod only fills what is empty

-- a part says where it is with a CFrame in cf, or with pos and rot
local function frameOf(part: any): CFrame
	if part.cf then
		return part.cf
	end
	local rot = part.rot or { 0, 0, 0 }
	return CFrame.new(part.pos[1], part.pos[2], part.pos[3]) * CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
end

-- how far round the most of the model is turned; its upright parts say so, each by its size
local function turnOf(parts: { any }): CFrame
	local votes: { [number]: number } = {}
	local best, most = 0, 0
	for _, part in parts do
		local look = frameOf(part).XVector
		if math.abs(look.Y) > 0.02 and math.abs(look.Y) < 0.98 then
			continue -- it leans
		elseif math.abs(look.Y) >= 0.98 then
			look = frameOf(part).ZVector
		end
		local degrees = math.round(math.deg(math.atan2(-look.Z, look.X)) * 10) % 900
		votes[degrees] = (votes[degrees] or 0) + part.size[1] * part.size[2] * part.size[3]
		if votes[degrees] > most then
			best, most = degrees, votes[degrees]
		end
	end
	return CFrame.Angles(0, math.rad(best / 10), 0)
end

-- the size of the cube a toy is made of, or nil: every side of every part is a whole number of them
local function unitOf(parts: { any }): number?
	local unit = math.huge
	for _, part in parts do
		unit = math.min(unit, part.size[1], part.size[2], part.size[3])
	end
	for _, part in parts do
		for _, side in part.size do
			local times = side / unit
			if part.shape or math.abs(times - math.round(times)) > 0.02 then
				return nil
			end
		end
	end
	return unit
end

local function read(parts: { any }, back: CFrame): ({ Piece }, Vector3, Vector3)
	local pieces: { Piece } = {}
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in parts do
		local cf, size = back * frameOf(part), part.size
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
			volume = size[1] * size[2] * size[3], thick = sides[2], long = sides[3],
			leans = math.max(math.abs(x.X), math.abs(x.Y), math.abs(x.Z)) < 0.98 or math.max(math.abs(y.X), math.abs(y.Y), math.abs(y.Z)) < 0.98,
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
		for i, piece in pieces do
		-- a bolt would grow into a whole cube, but a handle's thin neck holds the model together
		local rod = piece.thick < cell * THIN and i > 1
		if rod and piece.long < cell * 1.2 then
			continue
		end
		-- a sheet or a rod thinner than a cell still fills one; a leaning rod has to be wider to miss none
		local least = cell * (if piece.leans and piece.long > piece.thick * 2.2 then 0.68 else 0.5)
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
					local key = x + nx * (y + ny * z)
					if inside and not (rod and cells[key]) then
						cells[key] = piece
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

-- cubes are made of it
local function solidPart(part: any): boolean
	return (part.transparency or 0) < MorphLod.Clear and not part.face
end

local function make(parts: { any }, limit: number): Lod
	local solid = {}
	for _, part in parts do
		if solidPart(part) then
			table.insert(solid, part)
		end
	end
	if #solid == 0 then
		return { cell = 1, big = 2, turn = CFrame.identity, voxels = {}, blocks = {}, low = Vector3.zero, high = Vector3.zero }
	end
	local turn = turnOf(solid)
	local pieces, low, high = read(solid, turn:Inverse())
	local span = high - low
	local best: any = nil
	local function try(cell: number): number
		local cells, from, nx, ny, nz = fill(pieces, low, high, cell)
		local keys = shell(cells, nx, ny, nz)
		if #keys <= limit and (not best or cell < best.cell) then
			best = { cell = cell, cells = cells, keys = keys, from = from, nx = nx, ny = ny }
		end
		return #keys
	end
	-- a toy small enough keeps the very cubes it is made of
	local unit = unitOf(solid)
	if not unit or try(unit) > limit then
		local finest = math.max(math.max(span.X, span.Y, span.Z) / FINEST, unit or 0)
		local cell = math.max(finest, math.sqrt(2 * (span.X * span.Y + span.Y * span.Z + span.X * span.Z) / limit) * 0.9)
		for _ = 1, TRIES do
			local count = try(cell)
			local fits = count <= limit
			if fits and (count > limit * 0.8 or cell <= finest * 1.001) then
				break
			end
			local better = math.max(finest, cell * math.sqrt(count / (limit * 0.9)))
			cell = if not fits then math.max(better, cell * 1.04) elseif best and better >= best.cell then best.cell * 0.94 else better
		end
		while not best do -- an awkward shape: coarser until it fits
			cell *= 1.15
			try(cell)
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
	-- worked out along the model's axes; now to where it really stands
	low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, block in blocks do
		block.at = turn * block.at
	end
	for _, voxel in voxels do
		voxel.at = turn * voxel.at
		low, high = low:Min(voxel.at), high:Max(voxel.at)
	end
	return { cell = best.cell, big = best.cell * times, turn = turn, voxels = voxels, blocks = blocks, low = low, high = high }
end

-- A model is asked for more than once: to stand there, to change and to change back. The answer is
-- kept for as long as somebody has the parts, so do not write to either.
local made: { [any]: { [number]: Lod } } = setmetatable({}, { __mode = "k" }) :: any

-- `limit` is the most voxels there may be; the cells are made as small as that allows
function MorphLod.of(parts: { any }, limit: number): Lod
	local known = made[parts]
	if not known then
		known = {}
		made[parts] = known
	end
	if not known[limit] then
		known[limit] = make(parts, limit)
	end
	return known[limit]
end

-- what stays a plain part beside the cubes: glass, and a face, which is moved to lie on them. A thing with
-- several faces, such as dice, names each one's `side`: a side moves by itself, and only onto cubes near it
function MorphLod.drawn(parts: { any }, lod: Lod): { any }
	local out, sides = {}, {} :: { [number]: { face: { any }, off: { number } } }
	for _, part in parts do
		if solidPart(part) then
			continue
		elseif not part.face then
			table.insert(out, part)
			continue
		end
		local copy = table.clone(part)
		local side = sides[part.side or 0] or { face = {}, off = {} }
		sides[part.side or 0] = side
		table.insert(side.face, copy)
		table.insert(out, copy)
		local front = -math.huge -- how far out the cubes behind it come
		for _, voxel in lod.voxels do
			local to = voxel.at - part.cf.Position
			local out = to:Dot(part.face)
			if (if part.side then math.abs(out) < lod.cell * 1.6 else math.abs(to.Y) < lod.cell * 0.6) and (to - part.face * out).Magnitude < lod.cell * 0.75 then
				front = math.max(front, out + lod.cell / 2)
			end
		end
		if front > -math.huge then
			table.insert(side.off, front + math.min(part.size[1], part.size[2], part.size[3]) * 0.4)
		end
	end
	-- all of it by the same, so a glint stays on its eye and hair still hangs over it
	for _, side in sides do
		table.sort(side.off)
		local move = side.off[math.ceil(#side.off / 2)] or 0
		for _, part in side.face do
			part.cf += part.face * move
		end
	end
	return out
end

return MorphLod
