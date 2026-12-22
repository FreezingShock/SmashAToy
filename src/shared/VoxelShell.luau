--!strict
-- Turns a pile of boxes (a machine, a toy, a character) into the bars of a voxel outline. Pure.
--
-- The grid's planes are laid on the boxes' own faces, so the outline sits on the model and not beside
-- it. Every outward edge becomes bars, cut into blocks so each block can take its own color. A bar knows
-- which two ways it faces: it belongs to the silhouette when just one of them faces the camera
-- (VoxelShell.lit), so finding the outline from a new angle costs two comparisons a bar.
local VoxelShell = {}

export type Box = { cframe: CFrame, size: Vector3 }
export type Bar = {
	axis: number, -- 1, 2 or 3: it runs along x, y or z
	middle: Vector3,
	length: number,
	out: Vector3, -- the two ways it faces, as signs; 0 along its axis
	first: boolean, -- the run's ends reach round the corner, the cuts inside it do not
	last: boolean,
	place: number, -- 0 at the bottom of the model to 1 at the top, leaning a little sideways
}
export type Shell = { bars: { Bar }, low: Vector3, high: Vector3, cell: number }

local SNAP = 0.05 -- studs; steadies the planes round a character that breathes

-- half the size of the upright box round a turned one
local function reach(box: Box): Vector3
	local r, u, l, s = box.cframe.RightVector, box.cframe.UpVector, box.cframe.LookVector, box.size / 2
	return Vector3.new(
		math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z,
		math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z,
		math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
	)
end

-- faces closer together than most of a cell share a plane; the outermost ones stay where they are
local function planes(faces: { number }, cell: number): { number }
	table.sort(faces)
	local out = { faces[1] }
	local near, final = cell * 0.6, faces[#faces]
	for _, face in faces do
		local gap = face - out[#out]
		if gap >= near and final - face >= near then
			table.insert(out, face)
		end
	end
	if final - out[#out] > 1e-3 then
		table.insert(out, final)
	end
	-- long gaps are cut up, so a turned box comes out as steps
	local cut = { out[1] }
	for i = 2, #out do
		local gap = out[i] - out[i - 1]
		local steps = math.max(1, math.floor(gap / cell + 0.01))
		for step = 1, steps do
			table.insert(cut, out[i - 1] + gap * step / steps)
		end
	end
	return cut
end

local function snap(n: number): number
	return math.round(n / SNAP) * SNAP
end

-- one try with a given cell; nil when it needs more planes than `most`
local function try(boxes: { Box }, reaches: { Vector3 }, cell: number, most: number, hollow: boolean, whole: boolean, breathe: () -> ()): Shell?
	local fx, fy, fz = {}, {}, {}
	for i, box in boxes do
		local at, r = box.cframe.Position, reaches[i]
		table.insert(fx, snap(at.X - r.X))
		table.insert(fx, snap(at.X + r.X))
		table.insert(fy, snap(at.Y - r.Y))
		table.insert(fy, snap(at.Y + r.Y))
		table.insert(fz, snap(at.Z - r.Z))
		table.insert(fz, snap(at.Z + r.Z))
	end
	local at = { planes(fx, cell), planes(fy, cell), planes(fz, cell) }
	if math.max(#at[1], #at[2], #at[3]) > most then
		return nil
	end
	local px, py, pz = at[1], at[2], at[3]
	-- cells sit between planes, with an empty ring round them
	local nx, ny, nz = #px + 1, #py + 1, #pz + 1
	local dy, dz = nx, nx * ny
	local full = buffer.create(nx * ny * nz)
	local slack = cell * 0.3

	local function span(p: { number }, from: number, to: number): (number, number)
		local a, b = 1, #p - 1
		while a < b and p[a + 1] <= from do
			a += 1
		end
		while b > a and p[b] >= to do
			b -= 1
		end
		return a, b
	end
	for i, box in boxes do
		breathe()
		local middle, r = box.cframe.Position, reaches[i]
		local x0, x1 = span(px, middle.X - r.X, middle.X + r.X)
		local y0, y1 = span(py, middle.Y - r.Y, middle.Y + r.Y)
		local z0, z1 = span(pz, middle.Z - r.Z, middle.Z + r.Z)
		-- thin panels still fill the cell they are in
		local half = (box.size / 2 + Vector3.one * slack):Max(Vector3.one * cell * 0.5)
		local turn = box.cframe
		-- nearly every part stands square to the grid, and then plain numbers are enough
		local square = math.max(math.abs(turn.RightVector.X), math.abs(turn.RightVector.Y), math.abs(turn.RightVector.Z)) > 0.9999
			and math.max(math.abs(turn.UpVector.X), math.abs(turn.UpVector.Y), math.abs(turn.UpVector.Z)) > 0.9999
		if square then
			local hx, hy, hz = math.max(r.X + slack, cell * 0.5), math.max(r.Y + slack, cell * 0.5), math.max(r.Z + slack, cell * 0.5)
			local mx, my, mz = middle.X, middle.Y, middle.Z
			for z = z0, z1 do
				if math.abs((pz[z] + pz[z + 1]) / 2 - mz) <= hz then
					for y = y0, y1 do
						if math.abs((py[y] + py[y + 1]) / 2 - my) <= hy then
							for x = x0, x1 do
								if math.abs((px[x] + px[x + 1]) / 2 - mx) <= hx then
									buffer.writeu8(full, x + y * dy + z * dz, 1)
								end
							end
						end
					end
				end
			end
			continue
		end
		local back = turn:Inverse()
		for z = z0, z1 do
			for y = y0, y1 do
				for x = x0, x1 do
					local p = back * Vector3.new((px[x] + px[x + 1]) / 2, (py[y] + py[y + 1]) / 2, (pz[z] + pz[z + 1]) / 2)
					if math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z then
						buffer.writeu8(full, x + y * dy + z * dz, 1)
					end
				end
			end
		end
	end

	if hollow or whole then
		-- `whole` asks for less: closed in on two of the three axes is enough, and what hangs over a cell
		-- closes it from above and below. Shelves, awnings and gaps between things melt into one shape.
		local inside, beside = if whole then 1 else 2, if whole then 0 else 1
		local enough = if whole then 2 else 5
		-- a cell with something beyond it on five of its six sides is inside the thing: the toys behind
		-- a machine's glass, or the chute they drop down, get no outline of their own
		local walled = buffer.create(buffer.len(full))
		local across = { { jump = 1, n = nx, u = dy, nu = ny, v = dz, nv = nz }, { jump = dy, n = ny, u = 1, nu = nx, v = dz, nv = nz }, { jump = dz, n = nz, u = 1, nu = nx, v = dy, nv = ny } }
		for _, way in across do
			for v = 0, way.nv - 1 do
				breathe()
				for u = 0, way.nu - 1 do
					local first = u * way.u + v * way.v
					local a, b = 0, way.n - 1
					while a < way.n and buffer.readu8(full, first + a * way.jump) == 0 do
						a += 1
					end
					while b > a and buffer.readu8(full, first + b * way.jump) == 0 do
						b -= 1
					end
					-- between the first and the last filled cell, both ends are walls; past them, one is
					if a < way.n then
						if whole and way.jump == dy then
							a = 0
						end
						for i = 1, way.n - 2 do
							local c = first + i * way.jump
							buffer.writeu8(walled, c, buffer.readu8(walled, c) + if i > a and i < b then inside else beside)
						end
					end
				end
			end
		end
		for c = 0, buffer.len(full) - 1 do
			if buffer.readu8(walled, c) >= enough then
				buffer.writeu8(full, c, 1)
			end
		end
	end

	local low, high = Vector3.new(px[1], py[1], pz[1]), Vector3.new(px[#px], py[#py], pz[#pz])
	local across = high - low
	local block = math.max(cell, math.max(across.X, across.Y, across.Z) / 9)
	local bars: { Bar } = {}
	local jump = { 1, dy, dz }

	local function emit(axis: number, u: number, v: number, outU: number, outV: number, from: number, to: number, first: boolean, last: boolean)
		local along = (from + to) / 2
		local middle, out
		if axis == 1 then
			middle, out = Vector3.new(along, u, v), Vector3.new(0, outU, outV)
		elseif axis == 2 then
			middle, out = Vector3.new(v, along, u), Vector3.new(outV, 0, outU)
		else
			middle, out = Vector3.new(u, v, along), Vector3.new(outU, outV, 0)
		end
		local p = middle - low
		local place = 0.8 * p.Y / math.max(across.Y, 0.01) + 0.2 * (p.X + p.Z) / math.max(across.X + across.Z, 0.01)
		table.insert(bars, { axis = axis, middle = middle, length = to - from, out = out, first = first, last = last, place = math.clamp(place, 0, 1) })
	end

	for axis = 1, 3 do
		local uAxis = axis % 3 + 1
		local vAxis = uAxis % 3 + 1
		local pa, pu, pv = at[axis], at[uAxis], at[vAxis]
		local da, du, dv = jump[axis], jump[uAxis], jump[vAxis]
		for iv = 1, #pv do
			breathe()
			for iu = 1, #pu do
				-- `kind` is which of the four cells round the edge are filled: 1 low low, 2 high low, 4 low high, 8 high high
				local running, start, head = 0, 1, true
				local base = iu * du + iv * dv
				for ia = 1, #pa do
					local kind = 0
					local c = base + ia * da
					if ia < #pa then
						kind = buffer.readu8(full, c - du - dv) + 2 * buffer.readu8(full, c - dv) + 4 * buffer.readu8(full, c - du) + 8 * buffer.readu8(full, c)
						-- only a lone corner, or two that touch at the edge, stick out
						if kind ~= 1 and kind ~= 2 and kind ~= 4 and kind ~= 8 and kind ~= 6 and kind ~= 9 then
							kind = 0
						end
					end
					local ends = running ~= 0 and kind ~= running
					if ends or running ~= 0 and pa[ia] - pa[start] >= block - 1e-3 then
						for bit, corner in { 1, 2, 4, 8 } do
							if bit32.btest(running, corner) then
								local outU = if bit == 1 or bit == 3 then 1 else -1
								local outV = if bit <= 2 then 1 else -1
								emit(axis, pu[iu], pv[iv], outU, outV, pa[start], pa[ia], head, ends)
							end
						end
						start, head = ia, false
					end
					if kind ~= running then
						running, start, head = kind, ia, true
					end
				end
			end
		end
	end
	return { bars = bars, low = low, high = high, cell = cell }
end

-- `cell` is the finest step in studs; it grows until the outline fits in `bars` bars and `planes`
-- planes a side. `hollow` fills what is walled in; `whole` goes further and melts a busy stand into one
-- simple shape. `breathe` is called all through the work, so a caller
-- in a coroutine can stop there and carry on next frame. nil when there is nothing to outline.
function VoxelShell.build(boxes: { Box }, cell: number, limits: { bars: number, planes: number }, hollow: boolean?, breathe: (() -> ())?, whole: boolean?): Shell?
	if #boxes == 0 then
		return nil
	end
	local reaches = table.create(#boxes)
	for i, box in boxes do
		reaches[i] = reach(box)
	end
	for _ = 1, 12 do
		local shell = try(boxes, reaches, cell, limits.planes, hollow == true, whole == true, breathe or function() end)
		if shell and #shell.bars <= limits.bars then
			return shell
		end
		cell *= if shell and #shell.bars > limits.bars * 1.5 then 1.6 else 1.3
	end
	return nil
end

-- is this bar part of the outline, seen from `eye` (in the shell's own space)?
function VoxelShell.lit(bar: Bar, eye: Vector3): boolean
	local way = (eye - bar.middle) * bar.out
	if bar.axis == 1 then
		return (way.Y > 0) ~= (way.Z > 0)
	elseif bar.axis == 2 then
		return (way.X > 0) ~= (way.Z > 0)
	end
	return (way.X > 0) ~= (way.Y > 0)
end

return VoxelShell
