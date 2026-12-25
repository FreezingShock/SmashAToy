--!strict
-- Pure: how a thing builds itself out of its button (client/Builds plays it). Every solid block is cut into
-- tiles that fill it exactly, so when a block's last tile has landed the real part can take its place and
-- nobody sees the change. Each tile leaves the button as a small green cube, flies a curve round the site,
-- unfolds and snaps on. Round and odd parts arrive as one cube and pop into shape. Lamps come on last.
-- Everything here is in the room's own space, in studs and seconds from the foot on the button.
local BuildShow = {}

BuildShow.Times = { cap = 0.16, coins = 0.55, open = 0.62, first = 1.02, land = 0.24, lights = 0.7, finish = 1.2 }
local T = BuildShow.Times
local FLY_LOW, FLY_HIGH = 0.62, 0.95 -- how long a tile is in the air

-- how long the tiles stream, the order they attach in, how big they are, how wide they swing round the
-- site. `flat` things raise no dust.
export type Look = { time: number, order: string, tile: number, whirl: number, coins: boolean?, flat: boolean? }
BuildShow.Looks = {
	pad = { time = 2.6, order = "ring", tile = 2.1, whirl = 1.5 },
	sell = { time = 2.6, order = "up", tile = 1.7, whirl = 1.1, coins = true },
	claw = { time = 2.7, order = "up", tile = 1.15, whirl = 1.25 },
	drop = { time = 2.9, order = "up", tile = 1.3, whirl = 1.25 },
	cannon = { time = 2.8, order = "up", tile = 1.3, whirl = 1.2 },
	chute = { time = 3, order = "floors", tile = 1.4, whirl = 1.3 },
	zone1 = { time = 1.9, order = "up", tile = 1.5, whirl = 1 },
	zone2 = { time = 1.9, order = "up", tile = 1.5, whirl = 1 },
	zone3 = { time = 1.9, order = "up", tile = 1.5, whirl = 1 },
	zone4 = { time = 1.9, order = "up", tile = 1.5, whirl = 1 },
	rail = { time = 2.8, order = "side", tile = 2.2, whirl = 0.5, flat = true },
	bench = { time = 2.4, order = "side", tile = 1.3, whirl = 1 },
	bags = { time = 1.7, order = "up", tile = 1, whirl = 1.1 },
	buyer = { time = 1.5, order = "up", tile = 0.9, whirl = 1.1 },
	shelves = { time = 2.8, order = "shelf", tile = 2.1, whirl = 0.6 },
	charms = { time = 1.7, order = "up", tile = 1.3, whirl = 0.9 },
	keepers = { time = 2.2, order = "up", tile = 1.1, whirl = 0.9 },
	rebirth = { time = 2.6, order = "up", tile = 0.9, whirl = 2.2 },
	plants = { time = 1.6, order = "up", tile = 1.4, whirl = 1.2, flat = true },
	art = { time = 2, order = "side", tile = 1.4, whirl = 0.6, flat = true },
	blueprint = { time = 1.8, order = "up", tile = 1, whirl = 1.2 },
	trim = { time = 2.2, order = "side", tile = 3, whirl = 0.3, flat = true },
	arch = { time = 2.4, order = "up", tile = 1.6, whirl = 0.8, flat = true },
	stand = { time = 2.2, order = "up", tile = 1.2, whirl = 1.4, flat = true },
} :: { [string]: Look }

function BuildShow.clamp(v: number): number
	return math.clamp(v, 0, 1)
end
function BuildShow.smooth(v: number): number
	v = math.clamp(v, 0, 1)
	return v * v * (3 - 2 * v)
end
function BuildShow.backOut(v: number, k: number?): number
	local pull = k or 1.9
	v = math.clamp(v, 0, 1) - 1
	return 1 + v * v * ((pull + 1) * v + pull)
end
function BuildShow.bounce(v: number): number
	v = math.clamp(v, 0, 1)
	if v < 1 / 2.75 then
		return 7.5625 * v * v
	elseif v < 2 / 2.75 then
		v -= 1.5 / 2.75
		return 7.5625 * v * v + 0.75
	elseif v < 2.5 / 2.75 then
		v -= 2.25 / 2.75
		return 7.5625 * v * v + 0.9375
	end
	v -= 2.625 / 2.75
	return 7.5625 * v * v + 0.984375
end
local clamp, smooth = BuildShow.clamp, BuildShow.smooth

-- the last tile lands, the lamps come on, everything is over
function BuildShow.last(id: string): number
	return T.first + BuildShow.Looks[id].time
end
function BuildShow.lit(id: string): number
	return BuildShow.last(id) + 0.15
end
function BuildShow.seconds(id: string): number
	return BuildShow.lit(id) + T.lights + T.finish
end

-- `whole`: a round or odd part, which is one tile
export type Solid = { at: CFrame, size: Vector3, whole: boolean }
export type Tile = {
	solid: number, -- index into the list given to `plan`
	offset: CFrame, -- from the middle of its part
	size: Vector3,
	born: number, lands: number,
	c1: Vector3, c2: Vector3, -- the two bends of its flight
	axis: Vector3, turns: number, cube: number,
}

local function cuts(solid: Solid, tile: number): (number, number, number)
	if solid.whole then
		return 1, 1, 1
	end
	return math.clamp(math.round(solid.size.X / tile), 1, 40), math.clamp(math.round(solid.size.Y / tile), 1, 40),
		math.clamp(math.round(solid.size.Z / tile), 1, 40)
end

-- without the ones inside a thick block, which nobody would see
local function shell(x: number, y: number, z: number): number
	return x * y * z - math.max(0, x - 2) * math.max(0, y - 2) * math.max(0, z - 2)
end

-- the tile size at which all of it takes at most `budget` tiles, never fewer than one a part
function BuildShow.fit(solids: { Solid }, tile: number, budget: number): number
	for _ = 1, 14 do
		local n = 0
		for _, solid in solids do
			n += shell(cuts(solid, tile))
		end
		if n <= budget or n <= #solids then
			break
		end
		tile *= 1.2
	end
	return tile
end

-- `from`: the button's hole. Tiles come sorted by when they set off.
function BuildShow.plan(id: string, solids: { Solid }, from: Vector3, budget: number, seed: number): { Tile }
	local look = BuildShow.Looks[id]
	local dice = Random.new(seed)
	local function roll(): number
		return dice:NextNumber()
	end
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, solid in solids do
		low, high = low:Min(solid.at.Position), high:Max(solid.at.Position)
	end
	local size, mid = high - low, (low + high) / 2
	local span = math.max(size.X, size.Z, 1)
	local function order(p: Vector3): number
		local up = clamp((p.Y - low.Y) / math.max(1, size.Y))
		local away = clamp(Vector3.new(p.X - from.X, 0, p.Z - from.Z).Magnitude / span)
		local o
		if look.order == "ring" then
			o = clamp(math.max(math.abs(p.X), math.abs(p.Z)) / 19) * 0.76 + up * 0.14
		elseif look.order == "side" then
			o = away * 0.5 + up * 0.4
		elseif look.order == "shelf" then
			o = clamp((p.Z - low.Z) / math.max(1, size.Z)) * 0.47 + up * 0.43
		elseif look.order == "floors" then
			o = math.floor(up * 6) / 6 * 0.84
		else
			o = up * 0.84
		end
		return clamp(o + roll() * 0.13)
	end
	local tile = BuildShow.fit(solids, look.tile, budget)
	local out: { Tile } = {}
	for index, solid in solids do
		local nx, ny, nz = cuts(solid, tile)
		local dims = Vector3.new(solid.size.X / nx, solid.size.Y / ny, solid.size.Z / nz)
		for x = 0, nx - 1 do
			for y = 0, ny - 1 do
				for z = 0, nz - 1 do
					if x > 0 and y > 0 and z > 0 and x < nx - 1 and y < ny - 1 and z < nz - 1 then
						continue
					end
					local offset = Vector3.new((x + 0.5) * dims.X, (y + 0.5) * dims.Y, (z + 0.5) * dims.Z) - solid.size / 2
					local p = solid.at * offset
					local lands = T.first + order(p) * look.time
					local flat = Vector3.new(p.X - mid.X, 0, p.Z - mid.Z)
					local out_ = if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis
					local spin = (if roll() < 0.5 then -1 else 1) * look.whirl * (0.6 + roll() * 0.6)
					table.insert(out, {
						solid = index, offset = CFrame.new(offset), size = dims, lands = lands,
						born = math.max(T.open, lands - (FLY_LOW + (FLY_HIGH - FLY_LOW) * roll())),
						c1 = from + Vector3.new((roll() - 0.5) * 5, 7 + roll() * 7, (roll() - 0.5) * 5),
						c2 = p + CFrame.Angles(0, spin, 0) * out_ * (4 + roll() * 4) + Vector3.new(0, 2.5 + roll() * 4, 0),
						axis = Vector3.new(roll() - 0.5, roll() - 0.5, roll() - 0.501).Unit, turns = 4 + roll() * 7, cube = 0.32 + roll() * 0.26,
					})
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.born < b.born
	end)
	return out
end

-- Where a tile is `u` (0 to 1) of the way from the hole to `home`, how far it has unfolded from cube to tile,
-- and how far its green has turned into its own color.
function BuildShow.flight(tile: Tile, from: Vector3, home: CFrame, u: number): (CFrame, number, number)
	local w = u ^ 1.25
	local v = 1 - w
	local at = from * (v * v * v) + tile.c1 * (3 * v * v * w) + tile.c2 * (3 * v * w * w) + home.Position * (w * w * w)
	local turn = CFrame.fromAxisAngle(tile.axis, tile.turns * (1 - smooth(u)))
	return CFrame.new(at) * turn * home.Rotation, smooth((u - 0.68) / 0.32), smooth(u * 2.4)
end

return BuildShow
