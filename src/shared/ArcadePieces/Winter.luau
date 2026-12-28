--!strict
-- Pure: a Classic Arcade in winter: what each of its parts adds while it has not been upgraded. Buying a stage for a
-- part takes that part's winter away (client/ArcadeShow melts it). The shapes come from shared/WinterKit; the colors
-- under the snow are in `Paint`.
--
-- Snow lies deep along the walls and thins out to bare floor where people walk, buy, play and work.
local Winter = require(script.Parent.Parent.Winter)
local WinterKit = require(script.Parent.Parent.WinterKit)
local Kit = require(script.Parent.Kit)

type Pen = Kit.Pen
type Find = (name: string) -> { Kit.Source }

local Look = {}

local V, at = Vector3.new, CFrame.new

Look.Paint = {
	floor = { Floor = { "#57539a", "Plain" }, Border = { "#5f78b4", "Plain" } },
	walls = { Brickwork = { "#3f4286", "" }, UpperField = { "#45508f", "" }, Panel = { "#45508f", "" } },
	roof = { Lamp = { "#e8f6ff", "Neon" } },
} :: { [string]: { [string]: { string } } }

-- how deep the snow is ----------------------------------------------------------------------------------------

-- An odd half of a cell reaches 37 studs, so the lit lines on the floor run down the middle of a row of cells.
local CELL = 1.6445
local HALF = 29 -- cells from the middle to the walls
local LEVELS = { 0.4, 0.8, 1.3, 1.8, 2.4, 3, 3.6 }
local LINE, WALL = 37, CELL * HALF

-- { from x, from z, to x, to z, how high snow is swept up against it, the thing it is (shared/Builds) }: what stands
-- there, and what must stay bare for it. Until the thing is built, the spot is floor like the rest.
local KEEP: { { any } } = {
	{ -8, 17, 8, 48, 0 }, -- the way in
	{ -18.7, -18.7, 18.7, 18.7, 0 }, -- the smash zone
	{ -47.5, 14, -24.6, 30, 0.9, "claw" }, { -45.4, 11, -33.5, 16, 0, "claw" }, -- the toy machines, their stands and rugs
	{ -46, -8.4, -24.2, 8.6, 0.9, "drop" }, { -45, -13.5, -35, -8, 0.9, "drop" }, { -47.5, -30.5, -19.8, -14, 0.9, "cannon" },
	{ -35.5, -35.5, -29.5, -30, 0.7, "cannon" }, { -48, -34.2, -30.3, -14, 0, "cannon" },
	{ -22.4, -23.3, -18.7, -3.8, 0, "rail" }, -- the spots to stand on beside the waiting toys
	{ -34, -48, -20, -37.7, 0, "zone1" }, { -20, -48, -6, -37.7, 0, "zone2" }, { -6, -48, 8, -37.7, 0, "zone3" }, { 8, -48, 22, -37.7, 0, "zone4" },
	{ -30, -38, -20, -33.5, 0, "zone1" }, { -20, -38, -6, -33.5, 0, "zone2" }, { -6, -38, 8, -33.5, 0, "zone3" }, { 8, -38, 18, -33.5, 0, "zone4" },
	{ 24.5, -48, 37.5, -38, 1.3, "chute" }, { 28, -39, 34, -29.5, 0, "chute" },
	{ 43.6, -45, 48, -28.5, 1.3, "charms" }, { 36.5, -33.5, 44, -26.5, 0, "charms" },
	{ 42.8, -29.5, 48, -24, 0, "plants" }, -- the cactus
	{ 34.9, -24.8, 48, 25, 0.9, "shelves" }, { 33, 0, 36, 6, 0, "shelves" },
	{ 18.5, -20, 29, -8, 0.9, "rebirth" }, { 20.5, -8.5, 27.5, 0, 0, "rebirth" },
	{ 26.4, 10.6, 33.8, 16.4, 0.7, "blueprint" }, { 28, 5.5, 32, 11, 0, "blueprint" },
	{ 23.5, 23.5, 48, 48, 0 }, -- the sell stand
	{ -40.4, 41, -9, 48, 0, "bench" }, { -38, 37.4, -10, 42, 0, "bench" }, { 8, 40.5, 27, 48, 0, "bags" }, { 9.5, 37.4, 24, 42, 0, "bags" },
	{ -47, 33.4, -41.4, 45.4, 0.9, "keepers" },
}
-- the fir trees: x, z, how tall, seed. They come with the plants.
local FIRS = { { 40.6, -45.2, 11, 3 }, { -43.6, 11.2, 8.4, 5 }, { -44, -43.6, 9.6, 8 } }
local BOUGH = 2.4 -- snow this high stays under a fir's lowest boughs
local CORNER = 41.2 -- the crystals the beams' fourth stage grows in every corner stand past this; `has("crystals")` says they do
type Has = (id: string, place: boolean?) -> boolean -- whether a thing stands; with `place`, or has its outline on the floor
-- buttons and prompts: { x, z }, no block's middle this near on either axis (a button reaches 2.85, half a block 0.8)
local SPOTS, BARE = { { -30.5, 22.5 }, { -33, 0 }, { -27, -34 }, { -13, -34 }, { 1, -34 }, { 15, -34 }, { 39.5, -30 }, { 30, 7 }, { 0, 26 }, { 26, 26 }, { -21.5, 12 }, { 37, 3 }, { 20, 27.5 }, { -20, 27 }, { 31, -31.5 }, { 19.8, 38.5 }, { 10, 27.5 }, { -34, 37 }, { -24.5, 36.5 }, { 13.2, 37 }, { -10, 27.5 }, { -9.5, 37 }, { -27, -15 }, { 24, -3.5 } }, 3.7

-- The snow's depth in studs at a spot of the floor; 0 is bare floor.
function Look.ground(x: number, z: number, has: Has): number
	local edge = math.max(math.abs(x), math.abs(z))
	if math.abs(edge - LINE) < 0.7 then
		return 0 -- the lit line
	end
	if math.min(math.abs(x), math.abs(z)) > CORNER - 0.9 and has("crystals") then
		return 0
	end
	local near, bank = math.huge, 0
	for _, keep in KEEP do
		if keep[6] and not has(keep[6], true) then
			continue
		end
		local dx = math.max(keep[1] - x, x - keep[3])
		local dz = math.max(keep[2] - z, z - keep[4])
		local out = math.max(dx, dz)
		if out < 0.75 then
			return 0
		end
		near = math.min(near, out)
		if keep[5] > 0 then
			bank = math.max(bank, keep[5] * (1.1 - out / 4) * (0.95 + 0.6 * math.noise(x / 4, z / 4, 9.1)))
		end
	end
	for _, spot in SPOTS do
		local dx, dz = math.abs(x - spot[1]), math.abs(z - spot[2])
		local out = math.max(math.max(dx, dz) - BARE, math.sqrt(dx * dx + dz * dz) - BARE * 1.22) -- a square with its corners cut, like a button
		if out < 0 then
			return 0
		end
		near = math.min(near, out + 0.5)
	end
	local deep: number
	local rough = math.noise(x / 9, z / 9, 5.5) + 0.35 * math.noise(x / 3.3, z / 3.3, 8.2)
	if edge > LINE then
		-- against the walls it is blown up high, higher still in the corners
		local out = WALL - edge
		local corner = math.clamp(1 - (WALL - math.min(math.abs(x), math.abs(z))) / 12, 0, 1)
		local reach = 5 + 3 * corner + 2.5 * rough
		deep = if out < reach then (3.6 + corner) * (1 - (out / reach) ^ 0.8) * (0.95 + 0.4 * rough) + 0.4 else 0
	else
		local drifted = math.noise(x / 13, z / 11, 3.7) + 0.2 * math.noise(x / 5, z / 5, 1.3)
		deep = if drifted > 0.24 then 0.45 + (drifted - 0.24) * 1.6 else 0 -- small loose patches; most of the floor shows
	end
	if bank < 0.45 then
		bank = 0 -- a thin even strip would only outline the thing
	end
	if has("plants") then
		for i, fir in FIRS do
			if i ~= 2 and has("crystals") then
				continue
			end
			local out = math.max(math.abs(x - fir[1]), math.abs(z - fir[2]))
			if out < 1.75 + 0.85 then
				return 0 -- its pot
			elseif out < fir[3] * 0.45 + 0.85 then
				deep = math.min(deep, BOUGH)
			end
		end
	end
	return math.max(0, math.min(math.max(deep, bank), 0.2 + near * 0.8)) -- it never ends in a wall of snow at a path
end

-- the cells of the band by the walls, or the ones inside the lit lines
local function field(pen: Pen, band: boolean, has: Has)
	WinterKit.field(pen.out :: any, at(0, 0.02, 0), HALF * 2, HALF * 2, CELL, function(i, j)
		local x, z = (i - 0.5 - HALF) * CELL, (j - 0.5 - HALF) * CELL
		if (math.max(math.abs(x), math.abs(z)) > LINE) ~= band then
			return 0
		end
		local deep = Look.ground(x, z, has)
		-- a block with no other beside it looks dropped, not snowed
		if deep > 0 and math.max(Look.ground(x + CELL, z, has), Look.ground(x - CELL, z, has)) <= 0 and math.max(Look.ground(x, z + CELL, has), Look.ground(x, z - CELL, has)) <= 0 then
			return 0
		end
		return deep
	end, { levels = LEVELS })
end

-- shapes ------------------------------------------------------------------------------------------------------

type Opts = WinterKit.Opts

local function icicles(pen: Pen, a: Vector3, b: Vector3, opts: Opts)
	WinterKit.icicles(pen.out :: any, a, b, opts)
end
local function lights(pen: Pen, a: Vector3, b: Vector3, sag: number, seed: number)
	WinterKit.lights(pen.out :: any, a, b, sag, { plain = true, gap = 3, size = 0.46, seed = seed })
end
local function cap(pen: Pen, top: CFrame, wide: number, deep: number, opts: Opts)
	WinterKit.snowCap(pen.out :: any, top, wide, deep, opts)
end
-- a block that is neither snow nor light: trees and candy canes
local function block(pen: Pen, frame: CFrame, size: Vector3, color: { number }, kind: string?, material: string?): any
	local piece: any = { at = frame, size = size, color = Winter.color(color), material = material or "SmoothPlastic", kind = kind or "prop" }
	table.insert(pen.out, piece)
	return piece
end

-- leaves out on a weak phone everything drawn since `from`
local function fine(pen: Pen, from: number)
	for i = from, #pen.out do
		pen.out[i].fine = true
	end
end

-- snow along the top of a sign, however many strips its frame is made of, and icicles up to `long` under it
local function signs(pen: Pen, list: { Kit.Source }, seed: number, long: number)
	local boards: { { source: Kit.Source, top: number, low: number } } = {}
	for _, source in list do
		local pos = source.at.Position
		local mine
		for _, board in boards do
			local gap = board.source.at.Position - pos
			if V(gap.X, 0, gap.Z).Magnitude < 1 and math.abs(gap.Y) < 4 then
				mine = board
			end
		end
		if not mine then
			mine = { source = source, top = -math.huge, low = math.huge }
			table.insert(boards, mine)
		end
		mine.top, mine.low = math.max(mine.top, pos.Y + source.size.Y / 2), math.min(mine.low, pos.Y - source.size.Y / 2)
		if source.size.Y > mine.source.size.Y then
			mine.source = source
		end
	end
	for i, board in boards do
		if board.top > 21.9 then
			continue -- it touches the cornice
		end
		local source = board.source
		local frame = at(source.at.X, board.top - 0.03, source.at.Z) * source.at.Rotation
		local wide, deep = source.size.X - 0.7, source.size.Z
		cap(pen, frame, wide, deep + 0.3, { thick = 0.4, over = 0.22, mounds = 1, seed = seed + i })
		if long > 0 then
			local under = at(source.at.X, board.low + 0.02, source.at.Z) * source.at.Rotation
			icicles(pen, under * V(-wide / 2 + 0.6, 0, 0), under * V(wide / 2 - 0.6, 0, 0), { seed = seed + i * 7, long = long, gap = 1.4, bunch = 0.9, plain = true })
		end
	end
end

-- a potted fir tree with baubles and a star; server/WinterEntrance puts two by every door
function Look.fir(pen: Pen, x: number, z: number, tall: number, seed: number)
	local dice = Random.new(seed)
	local foot = at(x, 0, z) * CFrame.Angles(0, dice:NextNumber(0, 1.5), 0)
	block(pen, foot * at(0, 0.8, 0), V(2.2, 1.6, 2.2), { 122, 70, 44 })
	block(pen, foot * at(0, 1.6, 0), V(2.5, 0.4, 2.5), { 158, 96, 58 })
	block(pen, foot * at(0, 2.3, 0), V(0.8, 1.6, 0.8), { 94, 58, 40 })
	local tiers = 4
	local step = (tall - 2.6) / tiers
	for i = 0, tiers - 1 do
		local wide = (tall * 0.62) * (1 - i / (tiers + 0.6))
		local y = 2.6 + step * i
		local turn = foot * at(0, y, 0) * CFrame.Angles(0, (i % 2) * 0.35, 0)
		block(pen, turn * at(0, step * 0.32, 0), V(wide, step * 0.6, wide), Winter.PINE[i % 3 + 1])
		block(pen, turn * at(0, step * 0.72, 0), V(wide * 0.72, step * 0.6, wide * 0.72), Winter.PINE[(i + 1) % 3 + 1])
		block(pen, turn * at(0, step * 0.62 + 0.08, 0), V(wide + 0.12, 0.24, wide * 0.55), Winter.SNOW[1], "snow", "Snow")
		block(pen, turn * at(0, step * 0.62 + 0.05, 0), V(wide * 0.5, 0.22, wide + 0.12), Winter.SNOW[2], "snow", "Snow")
		for k = 0, 3 do
			local side = turn * CFrame.Angles(0, k * math.pi / 2, 0) * at(dice:NextNumber(-0.3, 0.3) * wide, step * 0.2, wide / 2 + 0.06)
			local bulb = block(pen, side, V(0.42, 0.42, 0.42), Winter.BULBS[(i + k) % 4 + 1], "bulb", "Neon")
			bulb.move, bulb.phase = "twinkle", dice:NextNumber()
		end
	end
	block(pen, foot * at(0, tall + 0.4, 0) * CFrame.Angles(0, 0, math.pi / 4), V(1, 1, 0.4), Winter.GOLD, "bulb", "Neon")
	block(pen, foot * at(0, tall + 0.4, 0), V(1.02, 1.02, 0.5), Winter.GOLD, "bulb", "Neon")
end

local CANE = 8.4
-- a candy cane, its hook toward +X of `foot`
local function cane(pen: Pen, foot: CFrame)
	local tall = CANE / 7
	for i = 0, 6 do
		block(pen, foot * at(0, tall * (i + 0.5), 0), V(0.66, tall, 0.66), if i % 2 == 0 then Winter.RED else Winter.WHITE)
	end
	for i = 1, 4 do
		local a = math.rad(180 - i * 45 + 22.5)
		block(pen, foot * at(1.1 + math.cos(a) * 1.1, CANE - 0.1 + math.sin(a) * 1.1, 0) * CFrame.Angles(0, 0, a + math.pi / 2), V(1, 0.55 + i * 0.035, 0.55 + i * 0.035), if i % 2 == 1 then Winter.WHITE else Winter.RED)
	end
end

-- the parts ---------------------------------------------------------------------------------------------------

function Look.floor(pen: Pen, _: Find, has: Has)
	field(pen, false, has)
end

-- { from, to, how far the wall is from it }: along each wall at the rails, leaving out the collection's sign
local SIDES = {
	{ V(-46, 0, -47.4), V(46, 0, -47.4), 6 }, { V(-47.4, 0, 46), V(-47.4, 0, -46), 5 },
	{ V(47.4, 0, -46), V(47.4, 0, -13), 2 }, { V(47.4, 0, 13), V(47.4, 0, 46), 2 },
	{ V(-46, 0, 47.4), V(-9.6, 0, 47.4), 2 }, { V(9.6, 0, 47.4), V(46, 0, 47.4), 2 },
} :: { { any } }

function Look.walls(pen: Pen, _: Find, has: Has)
	field(pen, true, has)
	if not has("shelves") then -- the collection is as high as the wall
		lights(pen, V(47.4, 21, -13), V(47.4, 21, 13), 1.4, 2)
	end
	local dice = Random.new(77)
	for s, side in SIDES do
		local from, to, swags = side[1], side[2], side[3]
		local line = CFrame.lookAt(from, to)
		local long = (to - from).Magnitude
		-- pillows of snow on the rail halfway up
		local along = dice:NextNumber(0, 2)
		while along < long - 2 do
			local wide = math.min(dice:NextNumber(3, 8), long - along)
			local thick = dice:NextNumber(0.3, 0.62)
			table.insert(pen.out, { at = line * at(0, 13.74 + thick / 2, -(along + wide / 2)), size = V(0.8 + thick * 0.4, thick, wide), color = Winter.color(Winter.SNOW[s % 2 + 1]), material = "Snow", kind = "snow" } :: any)
			along += wide + dice:NextNumber(0.6, 5)
		end
		for i = 0, swags - 1 do -- fairy lights from there to there under the top rail
			local first = #pen.out + 1
			lights(pen, from:Lerp(to, i / swags) + V(0, 21, 0), from:Lerp(to, (i + 1) / swags) + V(0, 21, 0), if s == 2 then 0.5 else 1.4, s + i * 3) -- over the capsule pipes on the left
			if s % 2 == 0 then
				fine(pen, first)
			end
		end
	end
end

function Look.beams(pen: Pen)
	-- under the ceiling's beams, on both edges; the toy line runs under one of them, which stays bare there
	local y = 22.82
	for i, beam in { { V(0, y, -46), V(0, y, -15.9) }, { V(0, y, 15.9), V(0, y, 46) }, { V(15.9, y, 0), V(46, y, 0) }, { V(-46, y, 0), V(-29, y, 0) } } do
		icicles(pen, beam[1], beam[2], { seed = 40 + i, long = 2.6, gap = 1.05, bunch = 1.4, lip = 0.55 })
	end
	-- from the cornice along the walls
	for i, side in SIDES do
		local from = #pen.out + 1
		icicles(pen, side[1] + V(0, 22.02, 0), side[2] + V(0, 22.02, 0), { seed = 50 + i, long = 1.8, gap = 1.2, bunch = 1.75, plain = true })
		fine(pen, from)
	end
	for i, foot in { { -46.4, -46.4 }, { -46.4, 46.4 }, { 46.4, -46.4 }, { 46.4, 46.4 } } do
		cap(pen, at(foot[1], 3.23, foot[2]), 3.2, 3.2, { thick = 0.5, mounds = 2, seed = 60 + i, plain = true })
	end
end

-- the snowflakes that hang from the ceiling: x, z, how high their middle is, across, turn
local FLAKES = { { 20, 31, 18.6, 4.6, 25 }, { 35, 13, 19, 4, 60 }, { 34, -27, 18.2, 5, -30 }, { 9, -26.5, 19, 3.8, 0 }, { -8.5, 31, 19, 3.8, 0 }, { -36, 33, 18.4, 5, -35 }, { -38, -36, 18.4, 4.6, 40 } }

function Look.roof(pen: Pen)
	for i, spot in FLAKES do
		local size = spot[4]
		WinterKit.lantern(pen.out :: any, at(spot[1], spot[3], spot[2]) * CFrame.Angles(0, math.rad(spot[5]), 0), { size = size, hang = 24 - spot[3] - size / 2, plain = i > 3, seed = i })
	end
	-- round the skylight, under its lit lip, and a string of lights before them
	local r, y = 14.35, 24.02
	for i = 0, 3 do
		local turn = CFrame.Angles(0, i * math.pi / 2, 0)
		icicles(pen, turn * V(-r + 0.8, y, r), turn * V(r - 0.8, y, r), { seed = 70 + i, long = 2.2, gap = 1.1, bunch = 1.45, plain = true })
		-- and out to the corners of the room
		lights(pen, turn * V(15.6, 23.5, 15.6), turn * V(45, 22.6, 45), 1.2, 80 + i)
	end
end

function Look.signs(pen: Pen, find: Find)
	signs(pen, find("BannerBoard"), 100, 1.3)
	signs(pen, find("MachineSignBoard"), 120, 1.3)
	signs(pen, find("WallSignBoard"), 140, 0.6)
	signs(pen, find("ShelfSignBoard"), 160, 0)
end

local POST = 16.4
function Look.smash(pen: Pen, find: Find)
	if #find("PadTop") == 0 then
		return
	end
	for i, corner in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		local foot = at(corner[1] * POST, 0.1, corner[2] * POST)
		cane(pen, foot * at(0, 0.06, 0) * CFrame.Angles(0, if corner[1] < 0 then 0 else math.pi, 0))
		-- a heap round its foot
		WinterKit.field(pen.out :: any, foot, 5, 5, 0.75, function(x, z)
			return 1.5 - (math.abs(x - 3) + math.abs(z - 3)) * 0.42 + ((x * 3 + z * 5 + i) % 4) * 0.12
		end, { step = 0.42 })
	end
	-- lights from cane to cane on three sides; the front is open
	local y = CANE - 0.2
	for i, side in { { V(-POST, y, POST), V(-POST, y, -POST) }, { V(-POST, y, -POST), V(POST, y, -POST) }, { V(POST, y, -POST), V(POST, y, POST) } } do
		lights(pen, side[1], side[2], 1.2, 90 + i)
	end
end

function Look.bench(pen: Pen, find: Find)
	-- snow on the gear boards; `Board` is as wide as its frame
	for i, board in find("Board") do
		if board.size.Y > 4 then
			local top = at(board.at.X, board.at.Y + board.size.Y / 2 + 0.12, board.at.Z) * board.at.Rotation
			cap(pen, top, board.size.X, 0.7, { thick = 0.45, mounds = 1, seed = 200 + i })
			local low = board.at * V(-board.size.X / 2 + 0.4, 0, 0)
			local high = board.at * V(board.size.X / 2 - 0.4, 0, 0)
			local out = V(0, board.size.Y / 2 - 0.2, -0.75)
			lights(pen, low + out, high + out, 0.7, 210 + i)
		end
	end
	for i, rail in find("Rail") do
		cap(pen, at(rail.at.X, rail.at.Y + rail.size.Y / 2 - 0.02, rail.at.Z) * rail.at.Rotation, rail.size.X, 0.6, { thick = 0.4, mounds = 1, seed = 220 + i })
	end
end

function Look.sell(pen: Pen, find: Find)
	for i, beam in find("Beam") do -- beside the sign over it
		local top = beam.at * at(0, beam.size.Y / 2 - 0.02, 0)
		for side = -1, 1, 2 do
			local wide = beam.size.X / 2 - 6.9
			cap(pen, top * at(side * (beam.size.X / 2 - 1.5 - wide / 2), 0, 0), wide, beam.size.Z + 0.6, { thick = 0.6, mounds = 1, seed = 230 + i * 2 + side })
		end
	end
	-- a blanket over the awning, not quite even from stripe to stripe
	for i, stripe in find("Awning") do
		local thick = 0.36 + i % 3 * 0.08
		table.insert(pen.out, { at = stripe.at * at(0, stripe.size.Y / 2 + thick / 2 - 0.04, -0.12 + (i % 3) * 0.12), size = V(stripe.size.X - 0.09, thick, stripe.size.Z - 0.5 + (i % 2) * 0.3), color = Winter.color(Winter.SNOW[i % 2 + 1]), material = "Snow", kind = "snow" } :: any)
	end
	signs(pen, find("BankSignBoard"), 240, 0)
	for i, foot in find("ColumnFoot") do
		cap(pen, at(foot.at.X, foot.at.Y + foot.size.Y / 2 - 0.02, foot.at.Z) * foot.at.Rotation, 1.9, 1.9, { thick = 0.35, mounds = 0, seed = 250 + i, plain = true })
	end
end

function Look.collection(pen: Pen, find: Find)
	for i, cornice in find("Cornice") do
		local long = math.max(cornice.size.X, cornice.size.Z) - 0.3
		local x, y, z = cornice.at.X, cornice.at.Y, cornice.at.Z
		-- in lengths, so the snow is not one ruler-straight slab
		local n = 5
		for k = 0, n - 1 do
			local wide = long / n - 0.5 - (k % 2) * 0.8
			cap(pen, at(x - 0.35, y + 0.27, z + ((k + 0.5) / n - 0.5) * long) * CFrame.Angles(0, math.pi / 2, 0), wide, 1.3, { thick = 0.32 + (k % 2) * 0.12, mounds = if k == 2 then 0 else 1, plain = true, seed = 260 + i * 9 + k })
		end
		icicles(pen, V(x - 0.72, y - 0.28, z - long / 2 + 0.6), V(x - 0.72, y - 0.28, z + long / 2 - 0.6), { seed = 270 + i, long = 1.3, gap = 1.8, bunch = 1, plain = true })
	end
end

function Look.workers(pen: Pen, find: Find)
	for i, board in find("Board") do
		if board.size.X > 8 then
			cap(pen, at(board.at.X, 6.2, board.at.Z + 0.17) * board.at.Rotation, board.size.X - 0.64, 0.8, { thick = 0.42, mounds = 1, seed = 280 + i, plain = true })
		end
	end
	for i, rail in find("ClawRail") do
		for side = -1, 1, 2 do -- beside the station's sign
			cap(pen, rail.at * at(side * 5.4, rail.size.Y / 2 - 0.02, 0), 1.7, rail.size.Z, { thick = 0.35, mounds = 1, seed = 290 + i * 2 + side, plain = true })
		end
	end
	signs(pen, find("SignBoard"), 300, 0)
end

-- Snow on a thing's own flat tops, whatever shape it has: only cells with nothing standing on them, right to where
-- the next part begins. `over` is what runs above it.
local ROOM, MOVES, LIP = 1.15, 0.5, 0.17 -- studs that must be free over a cell, how far a moving part may swing, and how far snow hangs over
function Look.tops(pen: Pen, list: { Kit.Source }, over: { Kit.Source }, from: number)
	local boxes: { { Vector3 | boolean } } = {}
	local sizes: { [Kit.Source]: Vector3 } = {}
	for k, group in { list, over } do
		for _, source in group do
			local f, s = source.at, source.size
			local x, y, z = f.XVector * s.X, f.YVector * s.Y, f.ZVector * s.Z
			local half = V(math.abs(x.X) + math.abs(y.X) + math.abs(z.X), math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y), math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)) / 2
			sizes[source] = half * 2
			local more = if k == 2 or source.still then 0.03 else MOVES
			table.insert(boxes, { source.at.Position - half - V(more, 0, more), source.at.Position + half + V(more, 0, more) })
		end
	end
	for _, source in list do
		local size, pos = sizes[source], source.at.Position
		local top = pos.Y + size.Y / 2
		local square = math.max(math.abs(source.at.XVector.X), math.abs(source.at.XVector.Z)) > 0.999 and math.abs(source.at.YVector.Y) > 0.999
		if not source.still or not square or top < from or size.X < 1.1 or size.Z < 1.1 or size.X * size.Z < 3 then
			continue
		end
		local wide, deep = size.X + LIP * 2, size.Z + LIP * 2
		local nx, nz = math.floor(wide / (if wide < 3.5 then 0.42 else 0.7) + 0.5), math.floor(deep / (if deep < 3.5 then 0.42 else 0.7) + 0.5)
		local cx, cz = wide / nx, deep / nz
		local near = {}
		for _, box in boxes :: { any } do
			if box[2].Y > top + 0.02 and box[1].Y < top + ROOM and box[1].X < pos.X + wide / 2 and box[2].X > pos.X - wide / 2 and box[1].Z < pos.Z + deep / 2 and box[2].Z > pos.Z - deep / 2 then
				table.insert(near, box)
			end
		end
		local free = {}
		for i = 1, nx do
			for j = 1, nz do
				local x0, z0 = pos.X - wide / 2 + (i - 1) * cx, pos.Z - deep / 2 + (j - 1) * cz
				local open = true
				for _, box in near do
					open = open and (box[1].X >= x0 + cx or box[2].X <= x0 or box[1].Z >= z0 + cz or box[2].Z <= z0)
				end
				free[i * 100 + j] = open
			end
		end
		for layer = 1, 2 do
			for n, r in WinterKit.cover(nx, nz, function(i, j)
				if layer == 1 then
					return free[i * 100 + j]
				end
				-- heaped up away from the edges, and not everywhere
				return free[i * 100 + j] and free[(i - 1) * 100 + j] and free[(i + 1) * 100 + j] and (nz < 4 or free[i * 100 + j - 1] and free[i * 100 + j + 1]) and math.noise((pos.X + i * cx) / 3, top, (pos.Z + j * cz) / 3) > -0.15
			end) do
				local low, tall = if layer == 1 then -0.03 else 0.58, if layer == 1 then 0.61 else 0.45
				table.insert(pen.out, { at = at(pos.X - wide / 2 + (r[1] + r[3] - 1) / 2 * cx, top + low + tall / 2, pos.Z - deep / 2 + (r[2] + r[4] - 1) / 2 * cz), size = V((r[3] - r[1] + 1) * cx, tall, (r[4] - r[2] + 1) * cz),
					color = Winter.color(Winter.SNOW[(layer + n) % 2 + 1]), material = "Snow", kind = "snow" } :: any)
			end
		end
	end
end

-- the toy machines: their snow follows whichever rarity and stage stands there
Look.Machines = { "ClawMachine", "DropMachine", "CannonMachine" }

function Look.decor(pen: Pen, find: Find, has: Has)
	for _, name in Look.Machines do
		local first = #pen.out + 1
		Look.tops(pen, find(name), find("Conveyor"), 10)
		for i = first, #pen.out do
			pen.out[i].on = name
		end
	end
	if has("plants") then
		for i, fir in FIRS do
			if i ~= 2 and has("crystals") then
				continue -- the crystals have its corner
			end
			Look.fir(pen, fir[1], fir[2], fir[3], fir[4])
		end
	end
end

-- Draws the winter of one part of the Arcade. The hall's bulbs fade by themselves; here they run like the other
-- looks' lights (shared/ArcadeMotion).
function Look.draw(pen: Pen, area: string, find: Find, has: Has)
	local draw = (Look :: any)[area]
	if not draw then
		return
	end
	draw(pen, find, has)
	for _, piece in pen.out :: { any } do
		if piece.kind == "bulb" and piece.move == "twinkle" then
			piece.move = "chase"
		end
	end
end

return Look
