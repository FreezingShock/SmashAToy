--!strict
-- Pure: what winter is made of, for the hall and the Arcades. Every function adds pieces to `out`, in the
-- caller's own space, and builds nothing itself: server/WinterShell.place makes parts of them, and the
-- Arcade looks draw them on the client.
--
-- The same `seed` always gives the same shapes. No two pieces from one call share a face's plane where they
-- overlap (tests/winter_kit), so nothing flickers.
local Winter = require(script.Parent.Winter)

local Kit = {}

export type Piece = {
	size: Vector3, at: CFrame, color: Color3, material: string, shape: string?,
	clear: number?, shine: number?,
	move: string?, phase: number?, -- "twinkle", and where in its cycle it starts
	fine: boolean?, -- small stuff that a weak phone leaves out
	roof: boolean?, -- overhead: hidden from a camera above the building
	mesh: string?, -- a model in ReplicatedStorage.Assets, stretched to `size`, in place of a block
	kind: string, -- "snow", "ice", "bulb", "wire" or "flake": what it does when it melts
}
export type Opts = {
	seed: number?, roof: boolean?,
	thick: number?, -- snowCap: the bottom layer
	over: number?, -- snowCap: how far it hangs past the edge
	mounds: number?, -- snowCap: layers on top of the first
	depth: number?, -- drift: how far it reaches from the wall
	cell: number?, -- drift: a voxel's width
	step: number?, -- field, drift: a layer's height
	levels: { number }?, -- field: the layers' tops, when they are not all the same height
	plain: boolean?, -- fewer pieces, for what hangs high up: no bulb sockets, icicles in two blocks, simpler flakes, no lips
	long: number?, -- icicles: the longest
	gap: number?, -- icicles, lights: studs from one to the next
	lip: number?, -- icicles: how thick the snow is that each bunch grows out of; 0 for none
	bunch: number?, -- icicles: 0 for an even row, 1 for clusters with bare stretches between
	size: number?, -- lantern: across; lights: a bulb
	hang: number?, -- lantern: the length of its cord
}

local V, at = Vector3.new, CFrame.new

-- Meshes from tools/winter/meshes.py: `size`, and where its middle is from the point it hangs by. One is used only
-- once its model has been imported (`Kit.imported`, set by whoever can see the assets); until then parts are drawn.
local MESHES = {
	winter_flake = { size = V(3.5778, 4.1108, 0.2941), middle = V(0, 0, 0) },
	winter_icicles_1 = { size = V(4.1411, 3.0675, 0.8948), middle = V(-0.0706, -1.4763, -0.0112) },
	winter_icicles_2 = { size = V(4.0577, 3.069, 0.8083), middle = V(-0.0289, -1.4755, -0.0008) },
	winter_icicles_3 = { size = V(4.0906, 3.0677, 0.8931), middle = V(-0.0453, -1.4762, -0.0183) },
}
Kit.imported = {} :: { [string]: boolean }

function Kit.meshes(): { string }
	local ids = {}
	for id in MESHES do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end
local SNOW = { Winter.color(Winter.SNOW[1]), Winter.color(Winter.SNOW[2]), Winter.color(Winter.SNOW[3]) }
local ICE, TIP = Winter.color(Winter.ICE[1]), Winter.color(Winter.ICE[2])
local MESH_ICE = ICE:Lerp(TIP, 0.5) -- one color for a whole bunch
local WIRE = Winter.color(Winter.WIRE)
local WHITE = Winter.color(Winter.WHITE)
local FLAKE = Color3.fromRGB(120, 215, 255) -- paler neon blooms to a white ball
local BULBS = {}
for i, rgb in Winter.BULBS do
	BULBS[i] = Winter.color(rgb)
end

local function add(out: { Piece }, opts: Opts, kind: string, material: string, color: Color3, size: Vector3, frame: CFrame): Piece
	local piece: Piece = { size = size, at = frame, color = color, material = material, kind = kind, roof = opts.roof }
	table.insert(out, piece)
	return piece
end

-- Covers every true cell of a grid with as few rectangles as it can: { x0, z0, x1, z1 }, counted from 1.
function Kit.cover(nx: number, nz: number, filled: (x: number, z: number) -> boolean, most: number?): { { number } }
	local free: { [number]: boolean } = {}
	for z = 1, nz do
		for x = 1, nx do
			if filled(x, z) then
				free[(z - 1) * nx + x] = true
			end
		end
	end
	local limit = most or math.huge
	local found = {}
	for z = 1, nz do
		for x = 1, nx do
			if not free[(z - 1) * nx + x] then
				continue
			end
			local x1 = x
			while x1 < nx and x1 - x + 1 < limit and free[(z - 1) * nx + x1 + 1] do
				x1 += 1
			end
			local z1, open = z, true
			while open and z1 < nz and z1 - z + 1 < limit do
				for i = x, x1 do
					open = open and free[z1 * nx + i] == true
				end
				if open then
					z1 += 1
				end
			end
			for j = z, z1 do
				for i = x, x1 do
					free[(j - 1) * nx + i] = nil
				end
			end
			table.insert(found, { x, z, x1, z1 })
		end
	end
	return found
end

-- Voxel snow on a floor. `height(x, z)` gives each cell's height in studs, 0 for none; it is rounded to whole
-- layers, and each layer is laid in as few slabs as it takes. `frame` is the grid's middle on the floor.
function Kit.field(out: { Piece }, frame: CFrame, nx: number, nz: number, cell: number, height: (x: number, z: number) -> number, opts_: Opts?)
	local opts: Opts = opts_ or {}
	local step = opts.step or 0.5
	local tops = opts.levels
	local function topOf(layer: number): number
		return if layer == 0 then 0 elseif tops then tops[layer] else layer * step
	end
	local layers: { number } = {}
	local most = 0
	for z = 1, nz do
		for x = 1, nx do
			local h, n = height(x, z), 0
			if tops then
				while n < #tops and h >= (topOf(n) + tops[n + 1]) / 2 do
					n += 1
				end
			else
				n = math.floor(h / step + 0.5)
			end
			layers[(z - 1) * nx + x] = n
			most = math.max(most, n)
		end
	end
	for layer = 1, most do
		local low, high = topOf(layer - 1), topOf(layer)
		for i, r in Kit.cover(nx, nz, function(x, z)
			return layers[(z - 1) * nx + x] >= layer
		end) do
			local w, d = (r[3] - r[1] + 1) * cell, (r[4] - r[2] + 1) * cell
			local x, z = ((r[1] + r[3] - 1) / 2 - nx / 2) * cell, ((r[2] + r[4] - 1) / 2 - nz / 2) * cell
			add(out, opts, "snow", "Snow", SNOW[(most - layer + (if i % 3 == 0 then 1 else 0)) % 3 + 1], V(w, high - low, d), frame * at(x, (low + high) / 2, z))
		end
	end
end

-- How high snow may lie in the cell round a point without reaching into any of `things`: the lowest underside over
-- that cell, 0 where something stands on the floor, math.huge where it is free.
export type Thing = { at: CFrame, size: Vector3 }
function Kit.headroom(things: { Thing }, cell: number): (x: number, z: number) -> number
	local SQUARE = 4
	local squares: { [number]: { any } } = {}
	local half = cell / 2 - 0.01
	for _, thing in things do
		local r, u, l, size = thing.at.RightVector, thing.at.UpVector, thing.at.LookVector, thing.size / 2
		local p = thing.at.Position
		local wide = math.abs(r.X) * size.X + math.abs(u.X) * size.Y + math.abs(l.X) * size.Z
		local tall = math.abs(r.Y) * size.X + math.abs(u.Y) * size.Y + math.abs(l.Y) * size.Z
		local deep = math.abs(r.Z) * size.X + math.abs(u.Z) * size.Y + math.abs(l.Z) * size.Z
		local low = p.Y - tall
		if low > 4 or p.Y + tall < 0.02 then
			continue -- above any snow, or part of the floor
		end
		local entry = { x = p.X, z = p.Z, wide = wide, deep = deep, low = math.max(0, low), turned = nil :: any }
		if math.abs(u.Y) > 0.999 and math.abs(r.X) > 0.02 and math.abs(r.Z) > 0.02 then
			entry.turned = { r.X, r.Z, l.X, l.Z, size.X, size.Z } -- upright but turned: its own sides count too
		end
		for i = math.floor((p.X - wide - cell) / SQUARE), math.floor((p.X + wide + cell) / SQUARE) do
			for j = math.floor((p.Z - deep - cell) / SQUARE), math.floor((p.Z + deep + cell) / SQUARE) do
				local key = i * 10000 + j
				squares[key] = squares[key] or {}
				table.insert(squares[key], entry)
			end
		end
	end
	return function(x: number, z: number): number
		local least = math.huge
		for _, e in squares[math.floor(x / SQUARE) * 10000 + math.floor(z / SQUARE)] or {} do
			if e.low < least and math.abs(x - e.x) < e.wide + half and math.abs(z - e.z) < e.deep + half then
				local t = e.turned
				local dx, dz = x - e.x, z - e.z
				if not t or (math.abs(dx * t[1] + dz * t[2]) < t[5] + half * (math.abs(t[1]) + math.abs(t[2]))
					and math.abs(dx * t[3] + dz * t[4]) < t[6] + half * (math.abs(t[3]) + math.abs(t[4]))) then
					least = e.low
				end
			end
		end
		return least
	end
end

-- A cap of snow on something `sx` by `sz`; `top` is the middle of its top face. It bulges past the edges, hangs
-- over the front and back in uneven lips, and is heaped up in rounded voxel mounds.
function Kit.snowCap(out: { Piece }, top: CFrame, sx: number, sz: number, opts_: Opts?)
	local opts: Opts = opts_ or {}
	local dice = Random.new(opts.seed or 1)
	local thick, over = opts.thick or 0.5, opts.over or 0.25
	local w, d = sx + over * 2, sz + over * 2
	add(out, opts, "snow", "Snow", SNOW[2], V(w, thick, d), top * at(0, thick / 2, 0))
	-- lips: they start inside the slab's lower half, just proud of its edge
	for side = if opts.plain then 3 else -1, 1, 2 do
		local x = -w / 2 + dice:NextNumber(0.15, 0.5)
		while x < w / 2 - 0.7 do
			local long = math.min(dice:NextNumber(0.6, 1.8), w / 2 - 0.1 - x)
			local drop = dice:NextNumber(0.2, 0.75) * math.min(1, thick * 2)
			if long > 0.4 then
				add(out, opts, "snow", "Snow", SNOW[1], V(long, thick * 0.6 + drop, over), top * at(x + long / 2, thick * 0.6 - (thick * 0.6 + drop) / 2, side * (d / 2 - over / 2 + 0.05))).fine = true
			end
			x += long + dice:NextNumber(0.3, 1.8)
		end
	end
	local mounds = opts.mounds or 2
	local cell = math.clamp(math.min(w, d) / 5, 0.5, 2)
	local nx, nz = math.floor((w - cell * 0.6) / cell), math.floor((d - cell * 0.6) / cell)
	if mounds < 1 or nx < 1 or nz < 1 then
		return
	end
	local a, b, c = dice:NextNumber(0, 6), dice:NextNumber(0, 6), dice:NextNumber(7, 11)
	local step = thick * 0.7
	Kit.field(out, top * at(0, thick, 0), nx, nz, cell, function(x, z)
		local px, pz = (x - 0.5) * cell, (z - 0.5) * cell
		local rim = math.min(px, nx * cell - px, pz, nz * cell - pz) / (cell * 0.9) -- low at the edges, so it looks round
		local wave = 0.62 + 0.3 * math.sin(px / c * 6.28 + a) + 0.25 * math.sin(pz / c * 5 + px / c * 2.6 + b)
		return step * mounds * math.min(1, rim) * wave
	end, { step = step, roof = opts.roof })
end

-- A drift blown up against a wall: `foot` is where wall and floor meet, halfway along, with +Z out of the wall.
-- Highest at the wall, falling in voxel steps to nothing `depth` studs out, and uneven along its length.
function Kit.drift(out: { Piece }, foot: CFrame, length: number, height: number, opts_: Opts?)
	local opts: Opts = opts_ or {}
	local dice = Random.new(opts.seed or 1)
	local cell = opts.cell or 1
	local depth = opts.depth or height * 1.6
	local nx, nz = math.max(1, math.floor(length / cell + 0.5)), math.max(1, math.floor(depth / cell + 0.5))
	local a, b, wave = dice:NextNumber(0, 6), dice:NextNumber(0, 6), dice:NextNumber(5, 8)
	local rough = {}
	for i = 1, nx * nz do
		rough[i] = dice:NextNumber(-0.09, 0.09)
	end
	Kit.field(out, foot * at(0, 0, nz * cell / 2), nx, nz, cell, function(x, z)
		local along = (x - 0.5) * cell
		local swell = 0.74 + 0.17 * math.sin(along / wave * 2 * math.pi + a) + 0.09 * math.sin(along / wave * 4.6 * math.pi + b)
		local ends = math.min(1, math.min(along, nx * cell - along) / math.max(cell, height * 0.9) + 0.15) -- it tails off at both ends
		local out_ = (z - 0.5) / nz
		local h = height * (swell * ends * (1 - out_ ^ 1.25) + rough[(z - 1) * nx + x])
		return if z > 1 and h < height * 0.12 then 0 else math.max(h, 0)
	end, opts)
end

-- Icicles hanging from the edge `a` to `b`, each bunch out of its own lip of snow, so none hangs from a bare beam.
-- Each is two or three tapering blocks.
function Kit.icicles(out: { Piece }, a: Vector3, b: Vector3, opts_: Opts?)
	local opts: Opts = opts_ or {}
	local dice = Random.new(opts.seed or 1)
	local long, gap, bunch = opts.long or 2.4, opts.gap or 0.85, opts.bunch or 0.5
	local span = b - a
	local length = span.Magnitude
	if length < 0.2 then
		return
	end
	local line = CFrame.lookAt(a, b, Vector3.yAxis) -- along -Z
	local lip = opts.lip or 0.42
	local lips = 0
	-- the snow over the icicles between two points of the edge; every other one is a little thicker, so where two
	-- meet their faces are never level
	local function snow(from: number, to: number)
		if lip <= 0 then
			return
		end
		lips += 1
		local more = lips % 3 * 0.05
		from, to = math.max(-0.05, from), math.min(length + 0.05, to)
		add(out, opts, "snow", "Snow", SNOW[lips % 2 + 1], V(0.86 + more, lip + more, to - from), line * at(0, lip / 2 - 0.16, -(from + to) / 2))
	end
	if Kit.imported.winter_icicles_1 and Kit.imported.winter_icicles_2 and Kit.imported.winter_icicles_3 then
		-- whole bunches, a little apart, turned and stretched so no two look alike
		local s = 0
		while length - s > 0.8 do
			local wide = math.min(dice:NextNumber(3.2, 4.8), length - s)
			local id = `winter_icicles_{dice:NextInteger(1, 3)}`
			local spec = MESHES[id]
			local across, down = wide / spec.size.X, long * dice:NextNumber(0.6, 1) / spec.size.Y
			local flip = if dice:NextNumber() < 0.5 then math.pi / 2 else -math.pi / 2
			local piece = add(out, opts, "ice", "Ice", MESH_ICE, V(wide, spec.size.Y * down, spec.size.Z), line * at(0, spec.middle.Y * down, -s - wide / 2) * CFrame.Angles(0, flip, 0))
			piece.mesh = id
			snow(s - 0.15, s + wide + 0.15)
			s += across * spec.size.X + dice:NextNumber(0.4, 1.6) * (0.5 + bunch * 2)
		end
		return
	end
	local swing, start = dice:NextNumber(5, 8), dice:NextNumber(0, 6)
	local s = dice:NextNumber(0.2, 0.6) * gap
	local side = 1
	local first: number?, last = nil, 0 -- the bunch being hung
	while s < length - 0.15 do
		local crest = 0.5 + 0.5 * math.sin(s / swing * 2 * math.pi + start)
		if crest < bunch * 0.42 then
			s += gap
			continue
		end
		if first and s - last > gap * 1.6 then
			snow(first - 0.5, last + 0.5)
			first = nil
		end
		first, last = first or s, s
		local full = math.max(0.45, long * (0.3 + 0.7 * crest) * dice:NextNumber(0.5, 1))
		local wide = math.clamp(0.22 + full * 0.15, 0.28, 0.75)
		side = -side
		local spot = line * at(side * dice:NextNumber(0.02, 0.12), 0, -s) * CFrame.Angles(0, dice:NextNumber(-0.5, 0.5), 0)
		local y = 0
		local blocks = if full > 1.5 and not opts.plain then { { 0.3, 1 }, { 0.36, 0.62 }, { 0.34, 0.3 } } elseif full < 0.95 and opts.plain then { { 1, 0.75 } } else { { 0.58, 1 }, { 0.42, 0.5 } }
		for i, share in blocks do
			local tall, w = full * share[1], wide * share[2]
			local last = i == #blocks
			local piece = add(out, opts, "ice", if last then "Neon" else "Ice", if last then TIP else ICE, V(w, tall, w), spot * at(0, y - tall / 2, 0))
			piece.fine = full < 0.9 or nil
			y -= tall
		end
		s += gap * dice:NextNumber(0.65, 1.45)
	end
	if first then
		snow(first - 0.5, last + 0.5)
	end
end

-- A string of fairy lights from `a` to `b`, sagging `sag` studs in the middle. The bulbs hang from the wire.
function Kit.lights(out: { Piece }, a: Vector3, b: Vector3, sag: number, opts_: Opts?)
	local opts: Opts = opts_ or {}
	local gap, size = opts.gap or 1.9, opts.size or 0.36
	local length = (b - a).Magnitude
	local bulbs = math.max(1, math.floor(length / gap + 0.5))
	local segments = math.clamp(math.floor(length / (if opts.plain then 6 else 3.6) + 0.5), 3, 14)
	local function spot(t: number): Vector3
		return a:Lerp(b, t) - V(0, 4 * sag * t * (1 - t), 0)
	end
	for i = 1, segments do
		local from, to = spot((i - 1) / segments), spot(i / segments)
		add(out, opts, "wire", "SmoothPlastic", WIRE, V(0.09, 0.09, (to - from).Magnitude), CFrame.lookAt((from + to) / 2, to))
	end
	local first = opts.seed or 0
	for i = 0, bulbs - 1 do
		local t = (i + 0.5) / bulbs
		local n = math.min(segments - 1, math.floor(t * segments))
		local on = spot(n / segments):Lerp(spot((n + 1) / segments), t * segments - n) -- on the straight wire, not beside it
		if not opts.plain then
			local cap = add(out, opts, "wire", "SmoothPlastic", WIRE, V(size * 0.6, size * 0.45, size * 0.6), at(on - V(0, size * 0.25, 0)))
			cap.fine = true
		end
		local bulb = add(out, opts, "bulb", "Neon", BULBS[(i + first) % #BULBS + 1], V(size, size * 1.35, size), at(on - V(0, size * 1.14, 0)))
		bulb.move, bulb.phase = "twinkle", (i * 0.37 + first * 0.11) % 1
	end
end

-- A glowing snowflake `size` studs across, facing +Z and -Z of `frame`, on a cord `hang` studs long.
function Kit.lantern(out: { Piece }, frame: CFrame, opts_: Opts?)
	local opts: Opts = opts_ or {}
	local size = opts.size or 4
	local u = size / 15
	local whole = Kit.imported.winter_flake
	if whole then
		local spec = MESHES.winter_flake
		local piece = add(out, opts, "flake", "Neon", FLAKE, spec.size * (size / spec.size.Y), frame)
		piece.mesh = "winter_flake"
	end
	-- the arms cross in the middle, so each is a hair thicker than the last
	for i = 0, if whole then -1 else 2 do
		add(out, opts, "flake", "Neon", FLAKE, V(size, u, u * (1 + i * 0.16)), frame * CFrame.Angles(0, 0, math.rad(90 + i * 60)))
	end
	for i = 0, if whole then -1 else 5 do
		local arm = frame * CFrame.Angles(0, 0, math.rad(90 + i * 60))
		for side = -1, 1, 2 do
			for k, twig in { { 4.6, 2.5, 0.7 }, { 2.4, 1.5, 0.56 } } do -- how far out it leaves the arm, its length and depth
				if k == 2 and opts.plain then
					break
				end
				local piece = add(out, opts, "flake", "Neon", FLAKE, V(twig[2] * u, u * 0.8, u * twig[3]), arm * at(twig[1] * u, 0, 0) * CFrame.Angles(0, 0, side * math.rad(60)) * at(twig[2] * u / 2 + u * 0.3, 0, 0))
				piece.fine = twig[2] < 2 or nil
			end
		end
	end
	add(out, opts, "flake", "Neon", WHITE, V(u * 2, u * 2, u * 1.9), frame * CFrame.Angles(0, 0, math.rad(45)))
	local hang = opts.hang or 0
	if hang > 0 then
		add(out, opts, "wire", "SmoothPlastic", WIRE, V(0.12, hang, 0.12), frame * at(0, size / 2 + hang / 2, 0))
		add(out, opts, "snow", "Snow", SNOW[1], V(u * 1.7, u * 0.7, u * 1.7), frame * at(0, size / 2 + u * 0.35, 0))
	end
end

return Kit
