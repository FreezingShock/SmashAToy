--!strict
--!native
--!optimize 2
-- Finds the outline of a model from where the camera is. Pure.
--
-- Every part is a solid with flat sides, and a line can only ever run along one of its own edges, so the
-- outline touches the model by construction: there is no second shape round it to float off. Which edges
-- show takes two questions. An edge counts when one of its two sides faces the camera and the other does
-- not. And just past it there must be nothing of the model at all, in front or behind, or the line would
-- run across the model's face. For that the whole model is first filled in on a small flat mask, as the
-- camera sees it, and each edge is looked up there bit by bit.
local Outline = {}

-- anything with a place, a size and maybe a shape: a Part, or a plain table
export type Solid = { CFrame: CFrame, Size: Vector3, Shape: Enum.PartType? }
type Edge = { a: number, b: number, left: number, right: number } -- two corners and the two sides that meet there
type Shape = { corners: { Vector3 }, sides: { { number } }, edges: { Edge } }
export type Item = {
	solid: Solid,
	shape: Shape,
	size: Vector3, -- of the solid when it was last looked at
	x: { number }, y: { number }, z: { number }, -- its corners as the camera sees them, in studs
	u: { number }, v: { number }, -- and on the mask
	facing: { boolean },
	seen: boolean, -- big enough to count
}
-- a piece of one edge, from `from` to `to` along it (0 to 1)
export type Stroke = { item: Item, edge: number, block: number, from: number, to: number }
export type Traced = { strokes: { Stroke }, low: Vector3, high: Vector3 }
export type Fineness = { mask: number, blocks: number, tiny: number }

-- `mask` is how many steps the longest side of the view gets, `blocks` how many blocks the model's longest
-- side is cut into, `tiny` the share of that side under which a part is only a bump in the line
Outline.Fine = { mask = 150, blocks = 12, tiny = 0.022 } :: Fineness
Outline.Coarse = { mask = 90, blocks = 8, tiny = 0.04 } :: Fineness
Outline.Block = { mask = 1, blocks = 3, tiny = 0 } :: Fineness -- one loose part

local PAST = 1.3 -- steps on the mask, how far past an edge must be empty
local NEAREST = 0.3 -- studs; what is closer to the camera, or behind it, is taken to be here

-- shapes ---------------------------------------------------------------------------------------

-- `sides` list their corners all the same way round
local function solid(corners: { Vector3 }, sides: { { number } }): Shape
	local edges: { Edge } = {}
	local at: { [number]: Edge } = {}
	local heart = Vector3.zero
	for _, corner in corners do
		heart += corner / #corners
	end
	for i, side in sides do
		-- turn every side so its corners run anticlockwise seen from outside
		local a, b, c = corners[side[1]], corners[side[2]], corners[side[3]]
		if (b - a):Cross(c - b):Dot(a - heart) < 0 then
			local turned = {}
			for k = #side, 1, -1 do
				table.insert(turned, side[k])
			end
			sides[i] = turned
			side = turned
		end
		for k, from in side do
			local to = side[k % #side + 1]
			local key = math.min(from, to) * 1000 + math.max(from, to)
			local edge = at[key]
			if edge then
				edge.right = i
			else
				edge = { a = from, b = to, left = i, right = i }
				at[key] = edge
				table.insert(edges, edge)
			end
		end
	end
	return { corners = corners, sides = sides, edges = edges }
end

local BOX = solid({
	Vector3.new(-0.5, -0.5, -0.5), Vector3.new(0.5, -0.5, -0.5), Vector3.new(0.5, 0.5, -0.5), Vector3.new(-0.5, 0.5, -0.5),
	Vector3.new(-0.5, -0.5, 0.5), Vector3.new(0.5, -0.5, 0.5), Vector3.new(0.5, 0.5, 0.5), Vector3.new(-0.5, 0.5, 0.5),
}, { { 1, 2, 3, 4 }, { 5, 6, 7, 8 }, { 1, 2, 6, 5 }, { 4, 3, 7, 8 }, { 1, 4, 8, 5 }, { 2, 3, 7, 6 } })

-- a wedge is as high as its box at the back (+Z) and runs down to nothing at the front
local WEDGE = solid({
	Vector3.new(-0.5, -0.5, -0.5), Vector3.new(0.5, -0.5, -0.5), Vector3.new(-0.5, -0.5, 0.5), Vector3.new(0.5, -0.5, 0.5),
	Vector3.new(-0.5, 0.5, 0.5), Vector3.new(0.5, 0.5, 0.5),
}, { { 1, 2, 4, 3 }, { 3, 4, 6, 5 }, { 1, 2, 6, 5 }, { 1, 3, 5 }, { 2, 4, 6 } })

-- a round part as one with `n` flat sides, half inside the true circle and half outside it
local function tube(n: number): Shape
	local corners, sides = {}, { {}, {} } :: { { number } }
	local r = 0.5 * (1 + 1 / math.cos(math.pi / n)) / 2
	for i = 0, n - 1 do
		local turn = (i + 0.5) / n * math.pi * 2
		local y, z = math.cos(turn) * r, math.sin(turn) * r
		table.insert(corners, Vector3.new(-0.5, y, z))
		table.insert(corners, Vector3.new(0.5, y, z))
		table.insert(sides[1], i * 2 + 1)
		table.insert(sides[2], i * 2 + 2)
		local next_ = (i + 1) % n
		table.insert(sides, { i * 2 + 1, i * 2 + 2, next_ * 2 + 2, next_ * 2 + 1 })
	end
	return solid(corners, sides)
end

local function ball(around: number, rings: number): Shape
	local r = 0.5 * (1 + 1 / math.cos(math.pi / around)) / 2
	local corners, sides = {}, {} :: { { number } }
	local top, bottom = {}, {}
	for ring = 1, rings do
		-- flat at the top and bottom, so there is no point where many sides meet
		local up = (ring - 0.5) / rings * math.pi
		for i = 0, around - 1 do
			local turn = (i + 0.5) / around * math.pi * 2
			table.insert(corners, Vector3.new(math.sin(up) * math.cos(turn), math.cos(up), math.sin(up) * math.sin(turn)) * r)
			local here, beside = (ring - 1) * around + i + 1, (ring - 1) * around + (i + 1) % around + 1
			if ring == 1 then
				table.insert(top, here)
			end
			if ring == rings then
				table.insert(bottom, here)
			else
				table.insert(sides, { here, beside, beside + around, here + around })
			end
		end
	end
	table.insert(sides, top)
	table.insert(sides, bottom)
	return solid(corners, sides)
end

local TUBE, WIDE_TUBE, BALL, WIDE_BALL = tube(8), tube(16), ball(8, 4), ball(12, 6)

-- which flat-sided shape stands for a part, and the size it takes
local function shapeOf(part: Solid): (Shape, Vector3)
	local size = part.Size
	local name = if typeof(part) == "Instance" and not (part :: any):IsA("Part")
		then (if (part :: any):IsA("WedgePart") then "Wedge" else "Block")
		elseif part.Shape then part.Shape.Name
		else "Block"
	if name == "Cylinder" then
		local across = math.min(size.Y, size.Z)
		return if across > 2 then WIDE_TUBE else TUBE, Vector3.new(size.X, across, across)
	elseif name == "Ball" then
		local across = math.min(size.X, size.Y, size.Z)
		return if across > 2 then WIDE_BALL else BALL, Vector3.one * across
	end
	return if name == "Wedge" then WEDGE else BOX, size
end

function Outline.item(part: Solid): Item
	local shape, size = shapeOf(part)
	return { solid = part, shape = shape, size = size, x = {}, y = {}, z = {}, u = {}, v = {}, facing = {}, seen = true }
end

-- One edge in the part's own space: its two ends, and the way out of the part there. Moving `out` times
-- some studs puts a line that far off both sides that meet at the edge.
function Outline.edge(item: Item, index: number): (Vector3, Vector3, Vector3)
	local shape, size = item.shape, item.size
	local edge = shape.edges[index]
	local function way(side: number): Vector3
		local corners = shape.sides[side]
		local a, b, c = shape.corners[corners[1]] * size, shape.corners[corners[2]] * size, shape.corners[corners[3]] * size
		return (b - a):Cross(c - b).Unit
	end
	local left, right = way(edge.left), way(edge.right)
	return shape.corners[edge.a] * size, shape.corners[edge.b] * size, (left + right) / (1 + math.max(-0.5, left:Dot(right)))
end

-- tracing --------------------------------------------------------------------------------------

local function nothing() end

-- the mask of everything, one byte a step
local function fill(mask: buffer, wide: number, tall: number, item: Item, low: { number }, high: { number })
	local u, v, facing = item.u, item.v, item.facing
	local first, last = math.huge, -math.huge
	for n = 1, #item.shape.corners do
		first, last = math.min(first, v[n]), math.max(last, v[n])
	end
	first, last = math.max(0, math.floor(first)), math.min(tall - 1, math.ceil(last))
	for row = first, last do
		low[row], high[row] = math.huge, -math.huge
	end
	for _, edge in item.shape.edges do
		if facing[edge.left] ~= facing[edge.right] then
			local ua, va, ub, vb = u[edge.a], v[edge.a], u[edge.b], v[edge.b]
			if va > vb then
				ua, va, ub, vb = ub, vb, ua, va
			end
			-- the rows whose middle this edge crosses
			local from, to = math.max(0, math.ceil(va - 0.5)), math.min(tall - 1, math.ceil(vb - 0.5) - 1)
			if from <= to then
				local lean = (ub - ua) / (vb - va)
				local at = ua + (from + 0.5 - va) * lean
				for row = from, to do
					if at < low[row] then
						low[row] = at
					end
					if at > high[row] then
						high[row] = at
					end
					at += lean
				end
			end
		end
	end
	for row = first, last do
		local a, b = math.max(0, math.ceil(low[row] - 0.5)), math.min(wide - 1, math.ceil(high[row] - 0.5) - 1)
		if a <= b then
			buffer.fill(mask, row * wide + a, 1, b - a + 1)
		end
	end
end

-- Small windows in the model (between two shelves, behind a rope) would each get a line of their own, all
-- over its face. Only what the outside reaches, and openings over `most` steps big, stay open.
local function close(mask: buffer, wide: number, tall: number, most: number, breathe: () -> ())
	local stack = table.create(256)
	for start = 0, wide * tall - 1 do
		if buffer.readu8(mask, start) == 0 then
			-- 2 is open and looked at already
			local count, border = 0, start == 0
			local found = {}
			stack[1] = start
			local top = 1
			buffer.writeu8(mask, start, 2)
			while top > 0 do
				local c = stack[top]
				top -= 1
				count += 1
				if not border and count <= most then
					found[count] = c
				end
				local x = c % wide
				if x > 0 and buffer.readu8(mask, c - 1) == 0 then
					buffer.writeu8(mask, c - 1, 2)
					top += 1
					stack[top] = c - 1
				end
				if x < wide - 1 and buffer.readu8(mask, c + 1) == 0 then
					buffer.writeu8(mask, c + 1, 2)
					top += 1
					stack[top] = c + 1
				end
				if c >= wide and buffer.readu8(mask, c - wide) == 0 then
					buffer.writeu8(mask, c - wide, 2)
					top += 1
					stack[top] = c - wide
				end
				if c < wide * (tall - 1) and buffer.readu8(mask, c + wide) == 0 then
					buffer.writeu8(mask, c + wide, 2)
					top += 1
					stack[top] = c + wide
				end
				if count % 2000 == 0 then
					breathe()
				end
			end
			if not border and count <= most then
				for _, c in found do
					buffer.writeu8(mask, c, 1)
				end
			end
		end
	end
end

local TILE = 8 -- steps; a multiple of 4, since the mask is read four at a time

-- which tiles of the mask have a hole in them. Most of a model's parts lie wholly over tiles without one,
-- and nothing about them has to be looked at.
local function holes(mask: buffer, wide: number, tall: number): (buffer, number, number)
	local across, down = wide // TILE + 1, tall // TILE + 1
	local out = buffer.create(across * down)
	for row = 0, tall - 1 do
		local start, line = row * wide, row // TILE * across
		for column = 0, wide - 4, 4 do
			if buffer.readu32(mask, start + column) ~= 0x01010101 then
				buffer.writeu8(out, line + column // TILE, 1)
			end
		end
	end
	return out, across, down
end

-- Where the outline of `items` runs, seen from `eye`. `breathe` is called all through the work, so a caller
-- in a coroutine can stop there and carry on next frame. nil when there is nothing to outline.
function Outline.trace(items: { Item }, eye: Vector3, fine: Fineness, breathe: (() -> ())?): Traced?
	local rest = breathe or nothing
	if #items == 0 then
		return nil
	end
	-- the box round it all, near enough: each part counts as an upright box
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, item in items do
		local shape, size = shapeOf(item.solid)
		item.shape, item.size = shape, size
		local turn, half = item.solid.CFrame, size / 2
		local r, u, l = turn.RightVector, turn.UpVector, turn.LookVector
		local reach = Vector3.new(
			math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z,
			math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z,
			math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
		)
		low, high = low:Min(turn.Position - reach), high:Max(turn.Position + reach)
	end
	rest()
	local across = high - low
	local longest = math.max(across.X, across.Y, across.Z)
	local middle = (low + high) / 2
	if (middle - eye).Magnitude < 0.01 then
		return nil
	end
	local view = CFrame.lookAt(eye, middle):Inverse()

	-- every corner as the camera sees it
	local u0, v0, u1, v1 = math.huge, math.huge, -math.huge, -math.huge
	for i, item in items do
		local size = item.size
		item.seen = #items == 1 or math.max(size.X, size.Y, size.Z) >= longest * fine.tiny
		if not item.seen then
			continue
		end
		local px, py, pz, a, b, c, d, e, f, g, h, k = (view * item.solid.CFrame):GetComponents()
		local sx, sy, sz = size.X, size.Y, size.Z
		local x, y, z, u, v = item.x, item.y, item.z, item.u, item.v
		for n, corner in item.shape.corners do
			local cx, cy, cz = corner.X * sx, corner.Y * sy, corner.Z * sz
			local vx, vy, vz = px + a * cx + b * cy + c * cz, py + d * cx + e * cy + f * cz, -(pz + g * cx + h * cy + k * cz)
			vz = math.max(vz, NEAREST)
			x[n], y[n], z[n] = vx, vy, vz
			local un, vn = vx / vz, vy / vz
			u[n], v[n] = un, vn
			u0, v0, u1, v1 = math.min(u0, un), math.min(v0, vn), math.max(u1, un), math.max(v1, vn)
		end
		for n, side in item.shape.sides do
			local p, q, s = side[1], side[2], side[3]
			item.facing[n] = (u[q] - u[p]) * (v[s] - v[q]) - (v[q] - v[p]) * (u[s] - u[q]) > 0
		end
		if i % 16 == 0 then
			rest()
		end
	end
	if u0 > u1 then
		return nil
	end

	local alone = #items == 1
	local step = math.max(u1 - u0, v1 - v0, 1e-4) / fine.mask
	local left, foot = u0 - step * 3, v0 - step * 3
	local wide, tall = (math.ceil((u1 - u0) / step) + 9) // 4 * 4, math.ceil((v1 - v0) / step) + 6
	local mask: buffer = if alone then nil :: any else buffer.create(wide * tall)
	local open: buffer, tilesAcross, tilesDown = mask, 0, 0
	if not alone then
		local lows, highs = {}, {}
		for i, item in items do
			if item.seen then
				local u, v = item.u, item.v
				for n = 1, #item.shape.corners do
					u[n], v[n] = (u[n] - left) / step, (v[n] - foot) / step
				end
				fill(mask, wide, tall, item, lows, highs)
			end
			if i % 16 == 0 then
				rest()
			end
		end
		close(mask, wide, tall, fine.mask * fine.mask * 0.012, rest)
		open, tilesAcross, tilesDown = holes(mask, wide, tall)
		rest()
	end

	local strokes: { Stroke } = {}
	local block, bit = longest / fine.blocks, longest / fine.mask * 2
	for i, item in items do
		if not item.seen then
			continue
		end
		local shape, facing = item.shape, item.facing
		local x, y, z, u, v = item.x, item.y, item.z, item.u, item.v
		if not alone then
			local ua, va, ub, vb = u[1], v[1], u[1], v[1]
			for n = 2, #shape.corners do
				ua, va, ub, vb = math.min(ua, u[n]), math.min(va, v[n]), math.max(ub, u[n]), math.max(vb, v[n])
			end
			local near = false
			for row = math.max(0, (va - 2) // TILE), math.min(tilesDown - 1, (vb + 2) // TILE) do
				for column = math.max(0, (ua - 2) // TILE), math.min(tilesAcross - 1, (ub + 2) // TILE) do
					near = near or buffer.readu8(open, row * tilesAcross + column) == 1
				end
			end
			if not near then
				continue
			end
		end
		for n, edge in shape.edges do
			if facing[edge.left] == facing[edge.right] then
				continue
			end
			local a, b = edge.a, edge.b
			local long = ((shape.corners[b] - shape.corners[a]) * item.size).Magnitude
			local blocks = math.max(1, math.round(long / block))
			if alone then
				for k = 1, blocks do
					table.insert(strokes, { item = item, edge = n, block = k, from = (k - 1) / blocks, to = k / blocks })
				end
				continue
			end
			-- the way past the edge: a side that faces the camera has its corners anticlockwise, so out is to the right
			local du, dv = u[b] - u[a], v[b] - v[a]
			if not facing[edge.left] then
				du, dv = -du, -dv
			end
			local size = math.sqrt(du * du + dv * dv)
			if size < 1e-3 then
				continue
			end
			local pastU, pastV = dv / size * PAST, -du / size * PAST
			local bits = math.clamp(math.ceil(long / blocks / bit), 1, 10)
			for k = 1, blocks do
				-- the longest open stretch of this block
				local best, bestFrom, run, from = 0, 0, 0, 0
				for m = 0, bits - 1 do
					local t = (k - 1 + (m + 0.5) / bits) / blocks
					local vz = z[a] + (z[b] - z[a]) * t
					local su = ((x[a] + (x[b] - x[a]) * t) / vz - left) / step + pastU
					local sv = ((y[a] + (y[b] - y[a]) * t) / vz - foot) / step + pastV
					local column, row = math.floor(su), math.floor(sv)
					if column < 0 or row < 0 or column >= wide or row >= tall or buffer.readu8(mask, row * wide + column) ~= 1 then
						if run == 0 then
							from = m
						end
						run += 1
						if run > best then
							best, bestFrom = run, from
						end
					else
						run = 0
					end
				end
				if best > 0 then
					table.insert(strokes, {
						item = item, edge = n, block = k,
						from = (k - 1 + bestFrom / bits) / blocks, to = (k - 1 + (bestFrom + best) / bits) / blocks,
					})
				end
			end
		end
		if i % 8 == 0 then
			rest()
		end
	end
	return { strokes = strokes, low = low, high = high }
end

return Outline
