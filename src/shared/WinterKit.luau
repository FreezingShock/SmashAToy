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
	long: number?, -- icicles: the longest
	gap: number?, -- icicles, lights: studs from one to the next
	bunch: number?, -- icicles: 0 for an even row, 1 for clusters with bare stretches between
	size: number?, -- lantern: across; lights: a bulb
	hang: number?, -- lantern: the length of its cord
}

local V, at = Vector3.new, CFrame.new
local SNOW = { Winter.color(Winter.SNOW[1]), Winter.color(Winter.SNOW[2]), Winter.color(Winter.SNOW[3]) }
local ICE, TIP = Winter.color(Winter.ICE[1]), Winter.color(Winter.ICE[2])
local WIRE = Winter.color(Winter.WIRE)
local WHITE = Winter.color(Winter.WHITE)
local FLAKE = Color3.fromRGB(170, 235, 255)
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
	local layers: { number } = {}
	local top = 0
	for z = 1, nz do
		for x = 1, nx do
			local n = math.floor(height(x, z) / step + 0.5)
			layers[(z - 1) * nx + x] = n
			top = math.max(top, n)
		end
	end
	for layer = 1, top do
		for i, r in Kit.cover(nx, nz, function(x, z)
			return layers[(z - 1) * nx + x] >= layer
		end) do
			local w, d = (r[3] - r[1] + 1) * cell, (r[4] - r[2] + 1) * cell
			local x, z = ((r[1] + r[3] - 1) / 2 - nx / 2) * cell, ((r[2] + r[4] - 1) / 2 - nz / 2) * cell
			add(out, opts, "snow", "Snow", SNOW[(top - layer + (if i % 3 == 0 then 1 else 0)) % 3 + 1], V(w, step, d), frame * at(x, (layer - 0.5) * step, z))
		end
	end
end

-- A cap of snow on something `sx` by `sz`; `top` is the middle of its top face. It bulges past the edges, hangs
-- over the front and back in uneven lips, and is heaped up in the middle.
function Kit.snowCap(out: { Piece }, top: CFrame, sx: number, sz: number, opts_: Opts?)
	local opts: Opts = opts_ or {}
	local dice = Random.new(opts.seed or 1)
	local thick, over = opts.thick or 0.5, opts.over or 0.25
	local w, d = sx + over * 2, sz + over * 2
	add(out, opts, "snow", "Snow", SNOW[2], V(w, thick, d), top * at(0, thick / 2, 0))
	-- lips: they start inside the slab's lower half, just proud of its edge
	for side = -1, 1, 2 do
		local x = -w / 2 + dice:NextNumber(0.2, 0.8)
		while x < w / 2 - 0.7 do
			local long = math.min(dice:NextNumber(0.8, 2.4), w / 2 - 0.1 - x)
			local drop = dice:NextNumber(0.25, 0.6) * math.min(1, thick * 2)
			if long > 0.4 then
				add(out, opts, "snow", "Snow", SNOW[1], V(long, thick * 0.6 + drop, over), top * at(x + long / 2, thick * 0.6 - (thick * 0.6 + drop) / 2, side * (d / 2 - over / 2 + 0.05))).fine = true
			end
			x += long + dice:NextNumber(0.8, 2.6)
		end
	end
	local y, mw, md = thick, w, d
	for i = 1, opts.mounds or 2 do
		local nw, nd = mw * dice:NextNumber(0.62, 0.82), md * dice:NextNumber(0.6, 0.8)
		if nw < 0.6 or nd < 0.4 then
			break
		end
		local tall = thick * dice:NextNumber(0.55, 0.8)
		local x, z = (mw - nw) / 2 * dice:NextNumber(-0.7, 0.7), (md - nd) / 2 * dice:NextNumber(-0.7, 0.7)
		top *= at(x, 0, z)
		add(out, opts, "snow", "Snow", SNOW[i % 2 * 2 + 1], V(nw, tall, nd), top * at(0, y + tall / 2, 0))
		y, mw, md = y + tall, nw, nd
	end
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

-- Icicles hanging from the edge `a` to `b`, from a thin crust of ice. Each is two or three tapering blocks.
function Kit.icicles(out: { Piece }, a: Vector3, b: Vector3, opts_: Opts?)
	local opts: Opts = opts_ or {}
	local dice = Random.new(opts.seed or 1)
	local long, gap, bunch = opts.long or 2.4, opts.gap or 1.1, opts.bunch or 0.6
	local span = b - a
	local length = span.Magnitude
	if length < 0.2 then
		return
	end
	local line = CFrame.lookAt(a, b, Vector3.yAxis) -- along -Z
	local swing, start = dice:NextNumber(5, 8), dice:NextNumber(0, 6)
	local s = dice:NextNumber(0.2, 0.6) * gap
	local side = 1
	while s < length - 0.15 do
		local crest = 0.5 + 0.5 * math.sin(s / swing * 2 * math.pi + start)
		if crest < bunch * 0.42 then
			s += gap
			continue
		end
		local full = math.max(0.45, long * (0.3 + 0.7 * crest) * dice:NextNumber(0.5, 1))
		local wide = math.clamp(0.2 + full * 0.13, 0.24, 0.62)
		side = -side
		local spot = line * at(side * dice:NextNumber(0.02, 0.12), 0, -s) * CFrame.Angles(0, dice:NextNumber(-0.5, 0.5), 0)
		local y = 0
		local blocks = if full > 1.5 then { { 0.42, 1 }, { 0.34, 0.66 }, { 0.24, 0.34 } } else { { 0.6, 1 }, { 0.4, 0.5 } }
		for i, share in blocks do
			local tall, w = full * share[1], wide * share[2]
			local last = i == #blocks
			local piece = add(out, opts, "ice", if last then "Neon" else "Ice", if last then TIP else ICE, V(w, tall, w), spot * at(0, y - tall / 2, 0))
			piece.fine = full < 0.9 or nil
			y -= tall
		end
		s += gap * dice:NextNumber(0.65, 1.45)
	end
end

-- A string of fairy lights from `a` to `b`, sagging `sag` studs in the middle. The bulbs hang from the wire.
function Kit.lights(out: { Piece }, a: Vector3, b: Vector3, sag: number, opts_: Opts?)
	local opts: Opts = opts_ or {}
	local gap, size = opts.gap or 1.9, opts.size or 0.36
	local length = (b - a).Magnitude
	local bulbs = math.max(1, math.floor(length / gap + 0.5))
	local segments = math.clamp(math.floor(length / 3.6 + 0.5), 2, 14)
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
		local cap = add(out, opts, "wire", "SmoothPlastic", WIRE, V(size * 0.6, size * 0.45, size * 0.6), at(on - V(0, size * 0.25, 0)))
		cap.fine = true
		local bulb = add(out, opts, "bulb", "Neon", BULBS[(i + first) % #BULBS + 1], V(size, size * 1.35, size), at(on - V(0, size * 1.14, 0)))
		bulb.move, bulb.phase = "twinkle", (i * 0.37 + first * 0.11) % 1
	end
end

-- A glowing snowflake `size` studs across, facing +Z and -Z of `frame`, on a cord `hang` studs long.
function Kit.lantern(out: { Piece }, frame: CFrame, opts_: Opts?)
	local opts: Opts = opts_ or {}
	local size = opts.size or 4
	local u = size / 12
	-- the arms cross in the middle, so each is a hair thicker than the last
	for i = 0, 2 do
		add(out, opts, "flake", "Neon", FLAKE, V(size, u, u * (1 + i * 0.16)), frame * CFrame.Angles(0, 0, math.rad(90 + i * 60)))
	end
	for i = 0, 5 do
		local arm = frame * CFrame.Angles(0, 0, math.rad(90 + i * 60))
		for side = -1, 1, 2 do
			for _, twig in { { 3.7, 2.1, 0.7 }, { 2, 1.2, 0.56 } } do -- how far out it leaves the arm, its length and depth
				local piece = add(out, opts, "flake", "Neon", WHITE, V(twig[2] * u, u * 0.8, u * twig[3]), arm * at(twig[1] * u, 0, 0) * CFrame.Angles(0, 0, side * math.rad(60)) * at(twig[2] * u / 2 + u * 0.3, 0, 0))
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
