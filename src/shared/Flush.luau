-- Two faces in the same plane flicker where they overlap, because Roblox can't tell which is in
-- front. This finds those spots among standing parts, and `separate` pushes the smaller face out
-- by a hair, too little to see, so detail always sits on top of what it decorates.
-- Only anchored parts are looked at (moving a welded one would drag the rest with it): the models
-- as they are spawned, and the arcade once built.
local Flush = {}

local NEAR = 0.015 -- faces closer than this flicker, from far enough away
local APART = 0.02 -- where the pushed face ends up
local SMALL = 0.02 -- square studs; less than this can't be seen
local CELL = 8

-- Parts and faces are kept as plain numbers: an arcade has tens of thousands of faces, and almost
-- all of them are turned away by a few comparisons.
local function read(part: any, loose: boolean?): any
	if not (loose or part.Anchored) or part.Transparency >= 0.98 or not (part:IsA("Part") or part:IsA("SpawnLocation") or part:IsA("Seat")) then
		return nil
	end
	if part:FindFirstChildOfClass("SpecialMesh") then -- rounded: no flat faces where its box is
		return nil
	end
	local shape = if part.Shape then part.Shape.Name else "Block"
	if shape ~= "Block" and shape ~= "Cylinder" or not part.Color then -- only the test engine has no color
		return nil
	end
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = part.CFrame:GetComponents()
	local size = part.Size
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	return {
		part = part,
		at = { x, y, z },
		axes = { { r00, r10, r20 }, { r01, r11, r21 }, { r02, r12, r22 } },
		half = { hx, hy, hz },
		reach = {
			math.abs(r00) * hx + math.abs(r01) * hy + math.abs(r02) * hz,
			math.abs(r10) * hx + math.abs(r11) * hy + math.abs(r12) * hz,
			math.abs(r20) * hx + math.abs(r21) * hy + math.abs(r22) * hz,
		},
		cylinder = shape == "Cylinder",
		solid = part.Transparency < 0.05,
	}
end

-- how a part looks, and which face its words are on; read only for parts that come close
local function look(box: any): string
	if not box.look then
		local part = box.part
		local color = part.Color
		box.look = `{color.R},{color.G},{color.B},{if part.Material then part.Material.Name else ""},{part.Transparency}`
		for _, gui in part:GetChildren() do
			if gui:IsA("SurfaceGui") then
				box.words = gui.Face.Name
			end
		end
	end
	return box.look
end

local SIDES = { { "Left", "Right" }, { "Bottom", "Top" }, { "Front", "Back" } }

local function half(box: any, i: number): number
	return box.cylinder and box.half[i] * 0.7 or box.half[i]
end

-- the faces of `box`, leaving out any that look down from `floor` height or lower
local function faces(box: any, floor: number?, out: { any })
	local at = box.at
	for axis = 1, if box.cylinder then 1 else 3 do -- a round side only touches a plane along a line
		local a, u, w = box.axes[axis], box.axes[axis % 3 + 1], box.axes[(axis + 1) % 3 + 1]
		local hu, hw = half(box, axis % 3 + 1), half(box, (axis + 1) % 3 + 1)
		local rx = math.abs(u[1]) * hu + math.abs(w[1]) * hw
		local ry = math.abs(u[2]) * hu + math.abs(w[2]) * hw
		local rz = math.abs(u[3]) * hu + math.abs(w[3]) * hw
		for side = -1, 1, 2 do
			local nx, ny, nz = a[1] * side, a[2] * side, a[3] * side
			local h = box.half[axis]
			local mx, my, mz = at[1] + nx * h, at[2] + ny * h, at[3] + nz * h
			local d = nx * mx + ny * my + nz * mz
			if floor and ny < -0.99 and -d <= floor + 0.05 then
				continue
			end
			table.insert(out, {
				box = box, axis = axis, side = side, nx = nx, ny = ny, nz = nz, d = d, area = hu * hw * 4, order = #out,
				x0 = mx - rx, x1 = mx + rx, y0 = my - ry, y1 = my + ry, z0 = mz - rz, z1 = mz + rz,
			})
		end
	end
end

local function corners(f: any): { Vector3 }
	local box = f.box
	local i, j = f.axis % 3 + 1, (f.axis + 1) % 3 + 1
	local u = Vector3.new(table.unpack(box.axes[i])) * half(box, i)
	local w = Vector3.new(table.unpack(box.axes[j])) * half(box, j)
	local h = box.half[f.axis]
	local at = box.at
	local mid = Vector3.new(at[1] + f.nx * h, at[2] + f.ny * h, at[3] + f.nz * h)
	return { mid + u + w, mid - u + w, mid - u - w, mid + u - w }
end

-- the part of polygon `a` inside polygon `b`, both flat and in the plane with normal `n`
local function clip(a: { Vector3 }, b: { Vector3 }, n: Vector3): { Vector3 }
	local centre = (b[1] + b[3]) / 2
	local out = a
	for i = 1, #b do
		local p, q = b[i], b[i % #b + 1]
		local inward = n:Cross(q - p).Unit
		if inward:Dot(centre - p) < 0 then
			inward = -inward
		end
		local kept = {}
		for j = 1, #out do
			local s, e = out[j], out[j % #out + 1]
			local ds, de = inward:Dot(s - p), inward:Dot(e - p)
			if ds >= 0 then
				table.insert(kept, s)
			end
			if (ds > 1e-6 and de < -1e-6) or (ds < -1e-6 and de > 1e-6) then
				table.insert(kept, s + (e - s) * (ds / (ds - de)))
			end
		end
		out = kept
		if #out < 3 then
			return {}
		end
	end
	return out
end

local function area(poly: { Vector3 }): number
	local total = Vector3.zero
	for i = 2, #poly - 1 do
		total += (poly[i] - poly[1]):Cross(poly[i + 1] - poly[1])
	end
	return total.Magnitude / 2
end

-- Every flickering pair of faces among `parts`, as { a = face, b = face, area, at }. Spots buried
-- inside something solid are left out, and so is anything facing down at `floor` height or lower.
-- With `only`, a pair is looked at only if one of its parts is in that set.
function Flush.find(parts: { any }, floor: number?, only: { [any]: boolean }?, loose: boolean?): { any }
	local boxes, all = {}, {}
	for _, part in parts do
		local box = if part:IsA("BasePart") then read(part, loose) else nil
		if not box then
			continue
		end
		box.dirty = not only or only[part] == true
		table.insert(boxes, box)
		faces(box, floor, all)
	end

	-- solid parts by where they are, made the first time a spot has to be looked into
	local grid: { [number]: { any } }? = nil
	local function cell(x: number, y: number, z: number): number
		return x * 1000000 + y * 1000 + z
	end
	local function covered(p: Vector3): boolean
		if not grid then
			local made: { [number]: { any } } = {}
			for _, box in boxes do
				if box.solid then
					local at, reach = box.at, box.reach
					for x = (at[1] - reach[1]) // CELL, (at[1] + reach[1]) // CELL do
						for y = (at[2] - reach[2]) // CELL, (at[2] + reach[2]) // CELL do
							for z = (at[3] - reach[3]) // CELL, (at[3] + reach[3]) // CELL do
								local key = cell(x, y, z)
								made[key] = made[key] or {}
								table.insert(made[key], box)
							end
						end
					end
				end
			end
			grid = made
		end
		local px, py, pz = p.X, p.Y, p.Z
		for _, box in (grid :: any)[cell(px // CELL, py // CELL, pz // CELL)] or {} do
			local at, axes, h = box.at, box.axes, box.half
			local x, y, z = px - at[1], py - at[2], pz - at[3]
			local a = x * axes[1][1] + y * axes[1][2] + z * axes[1][3]
			local b = x * axes[2][1] + y * axes[2][2] + z * axes[2][3]
			local c = x * axes[3][1] + y * axes[3][2] + z * axes[3][3]
			if math.abs(a) < h[1] and math.abs(b) < h[2] and math.abs(c) < h[3] then
				if not box.cylinder or (b / h[2]) ^ 2 + (c / h[3]) ^ 2 < 1 then
					return true
				end
			end
		end
		return false
	end

	-- faces can only fight if they look the same way
	local planes: { [number]: { any } } = {}
	for _, f in all do
		local key = math.round(f.nx * 500) * 1000000 + math.round(f.ny * 500) * 1000 + math.round(f.nz * 500)
		planes[key] = planes[key] or {}
		table.insert(planes[key], f)
	end

	local found = {}
	local function compare(a: any, b: any)
		local p, q = a.box, b.box
		-- (a face has no thickness across its own plane, so allow that much either way)
		if a.x0 - b.x1 > NEAR or b.x0 - a.x1 > NEAR or a.y0 - b.y1 > NEAR or b.y0 - a.y1 > NEAR
			or a.z0 - b.z1 > NEAR or b.z0 - a.z1 > NEAR then
			return
		end
		if p == q or not (p.dirty or q.dirty) then
			return
		end
		local same = look(p) == look(q)
		a.words = p.words == SIDES[a.axis][if a.side < 0 then 1 else 2]
		b.words = q.words == SIDES[b.axis][if b.side < 0 then 1 else 2]
		if same and not a.words and not b.words then
			return
		end
		local n = Vector3.new(a.nx, a.ny, a.nz)
		local shared = clip(corners(a), corners(b), n)
		if #shared < 3 or area(shared) < SMALL then
			return
		end
		local mid = Vector3.zero
		for _, point in shared do
			mid += point / #shared
		end
		local seen = not covered(mid + n * APART)
		for _, point in shared do
			seen = seen or not covered(point:Lerp(mid, 0.1) + n * APART)
		end
		if seen then
			table.insert(found, { a = a, b = b, area = area(shared), at = mid })
		end
	end

	-- faces in one plane, or nearly: each run is swept along an axis that lies in the plane
	for _, list in planes do
		table.sort(list, function(a, b)
			return if a.d == b.d then a.order < b.order else a.d < b.d
		end)
		local first = 1
		for i = 1, #list do
			if i < #list and list[i + 1].d - list[i].d < NEAR then
				continue
			end
			if i > first then
				local low, high = "x0", "x1"
				if math.abs(list[first].nx) > 0.7 then
					low, high = "z0", "z1"
				end
				local run = table.create(i - first + 1)
				table.move(list, first, i, 1, run)
				table.sort(run, function(a: any, b: any)
					return if a[low] == b[low] then a.order < b.order else a[low] < b[low]
				end)
				for j, a in run do
					local edge = a[high]
					for k = j + 1, #run do
						local b = run[k]
						if b[low] >= edge then
							break
						end
						if math.abs(b.d - a.d) < NEAR then
							compare(a, b)
						end
					end
				end
			end
			first = i + 1
		end
	end
	return found
end

-- Pushes faces apart until none flicker. Returns how many faces it moved.
function Flush.separate(parts: { any }, floor: number?, loose: boolean?): number
	local moved = 0
	local only: { [any]: boolean }? = nil -- after the first pass, just what the last one moved
	for _ = 1, 8 do
		local pushes: { [any]: { [number]: number } } = {}
		for _, spot in Flush.find(parts, floor, only, loose) do
			local a, b = spot.a, spot.b
			-- words stay on top, then the smaller face, then the one built later
			local top, under = a, b
			if b.words or (not a.words and (b.area < a.area or (b.area == a.area and b.order > a.order))) then
				top, under = b, a
			end
			local by = under.d + APART - top.d
			local face = top.axis * 2 + (if top.side > 0 then 1 else 0)
			local of = pushes[top.box] or {}
			pushes[top.box] = of
			of[face] = math.max(of[face] or 0, by)
		end
		if not next(pushes) then
			break
		end
		only = {}
		for box, of in pushes do
			local part = box.part
			only[part] = true
			for face, by in of do
				local axis, side = face // 2, if face % 2 == 1 then 1 else -1
				local grow = { 0, 0, 0 }
				grow[axis] = by
				local frame = part.CFrame
				part.Size += Vector3.new(grow[1], grow[2], grow[3])
				part.CFrame = frame + Vector3.new(table.unpack(box.axes[axis])) * (side * by / 2)
				moved += 1
			end
		end
	end
	return moved
end

-- The same for a character, whose parts hang on motors: they are moved, then the motors are told.
function Flush.character(model: Instance)
	if Flush.separate(model:GetDescendants(), nil, true) > 0 then
		for _, d in model:GetDescendants() do
			if d:IsA("Motor6D") then
				d.C0 = d.Part0.CFrame:Inverse() * d.Part1.CFrame * d.C1
			end
		end
	end
end

return Flush
