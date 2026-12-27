--!strict
-- What every kind of dice is built from, and the pictures their sides show. Pure data, for the game
-- (client/Dice moves the parts) and for the podium in UPGRADES. All sizes are shares of the die's side; the
-- die's middle is 0, 0, 0.
local DiceKinds = require(script.Parent.Parent.DiceKinds)

local DiceModels = {}

type C3 = { number }
export type Part = {
	name: string?,
	size: { number },
	pos: { number },
	rot: { number }?, -- degrees
	color: C3,
	material: string,
	shape: string?,
	clear: number?, -- transparency
	-- how it lives, only while a die is on screen in the game
	turn: { number }?, -- goes round the die about this axis, `speed` radians a second
	speed: number?,
	hue: number?, -- runs through the rainbow, starting this far along it
	pulse: number?, -- brightens and dims, this far out of step with the others
	bob: number?, -- slides out and back by this much
	extra: boolean?, -- left out on phones
}

-- The sides' pictures, seven by seven: # is the roll's ink, o its brighter partner
DiceModels.Pictures = {
	up = { "...#...", "..###..", ".#####.", "...#...", "...#...", "...o...", "...o..." },
	left = { ".......", "..#....", ".##....", "#####oo", ".##....", "..#....", "......." },
	right = { ".......", "....#..", "....##.", "oo#####", "....##.", "....#..", "......." },
	chip = { "....#..", "...#...", "..##...", ".o###..", "...##..", "...#...", "..#...." },
	gust_left = { ".......", "..#.###", ".##....", "#######", ".##....", "..#.oo.", "......." },
	gust_right = { ".......", "###.#..", "....##.", "#######", "....##.", ".oo.#..", "......." },
	shift = { ".......", "..#.#..", ".##.##.", "###.###", ".##.##.", "..#.#..", "......." },
	pegs = { "..###..", "..#o#..", "..###..", ".......", "###.###", "#o#.#o#", "###.###" },
	nudge = { "#.....#", "##...##", "#######", "#######", "##...##", "#.....#", ".ooooo." },
	fuse = { "....o..", "...o.o.", "...#...", "..###..", ".#####.", ".#####.", "..###.." },
	bigball = { "..###..", ".#oo##.", "#oo####", "#o#####", "#######", ".#####.", "..###.." },
	slow = { "#######", ".#ooo#.", "..#o#..", "...#...", "..#o#..", ".#ooo#.", "#######" },
	extra = { "..###..", "..#o#..", "..###..", "...#...", ".......", "ooo.ooo", "ooo.ooo" },
	hold = { "##...##", "##...##", ".......", "..###..", ".......", "##...##", "##...##" },
	gold = { "..###..", ".#ooo#.", "#oo#oo#", "#oo#oo#", "#oo#oo#", ".#ooo#.", "..###.." },
	pull = { "ooo.ooo", "ooo.ooo", "###.###", "###.###", "###.###", "#######", ".#####." },
	star = { "...#...", "...#...", "#######", ".##o##.", "..###..", ".##.##.", "##...##" },
	sweet = { "...#...", ".#####.", "##.o...", ".####..", "...o##.", ".#####.", "...#..." },
	grow = { "###.###", "##...##", "#.....#", "...o...", "#.....#", "##...##", "###.###" },
	enchant = { ".#...o.", "###.ooo", ".#...o.", "...#...", "..###..", ".#####.", "...#..." },
	rankup = { "...o...", "..ooo..", ".oo.oo.", "...#...", "..###..", ".##.##.", "##...##" },
	jackpot = { ".......", "#..ooo.", "##.o.o.", ".#.o.o.", ".#.o.o.", ".#.o.o.", "###ooo." },
	mythic = { "..###..", ".#####.", "##o#o##", "###o###", ".##o##.", "..###..", "...#..." },
	bigbang = { "..###.o", ".####o.", "####o##", "###o###", "##o####", ".o####.", "o.###.." },
	vault = { "#######", "#.....#", "#.ooo.#", "#.o#o.#", "#.ooo.#", "#.....#", "#######" },
	divine = { "..ooo..", ".......", "#..#..#", "##.#.##", "#######", "#o#o#o#", "#######" },
} :: { [string]: { string } }

export type Rect = { x: number, y: number, w: number, h: number, bright: boolean }

-- a picture in as few boxes as it takes; x and y are the box's middle, in cells from the picture's
local function boxes(picture: { string }): { Rect }
	local taken: { [number]: boolean } = {}
	local out: { Rect } = {}
	local function cell(x: number, y: number): string
		return if x > 7 or y > 7 or taken[y * 8 + x] then "." else string.sub(picture[y], x, x)
	end
	for y = 1, 7 do
		for x = 1, 7 do
			local ink = cell(x, y)
			if ink == "." then
				continue
			end
			local w, h = 1, 1
			while cell(x + w, y) == ink do
				w += 1
			end
			local function full(row: number): boolean
				for i = 0, w - 1 do
					if cell(x + i, row) ~= ink then
						return false
					end
				end
				return true
			end
			while full(y + h) do
				h += 1
			end
			for row = y, y + h - 1 do
				for i = x, x + w - 1 do
					taken[row * 8 + i] = true
				end
			end
			table.insert(out, { x = x + (w - 1) / 2 - 4, y = 4 - y - (h - 1) / 2, w = w, h = h, bright = ink == "o" })
		end
	end
	return out
end

DiceModels.Boxes = {} :: { [string]: { Rect } }
DiceModels.Most = 0 -- boxes in the busiest picture
for id, picture in DiceModels.Pictures do
	DiceModels.Boxes[id] = boxes(picture)
	DiceModels.Most = math.max(DiceModels.Most, #DiceModels.Boxes[id])
end

DiceModels.Cell = 0.078 -- a picture's cell
DiceModels.Plate = 0.62 -- the plate it sits on
DiceModels.PlateAt = 0.462 -- how far out the plate's middle is
DiceModels.InkAt = 0.492

-- the kinds --------------------------------------------------------------------------

local CORNERS = {}
for _, x in { -1, 1 } do
	for _, y in { -1, 1 } do
		for _, z in { -1, 1 } do
			table.insert(CORNERS, { x, y, z })
		end
	end
end
-- the twelve edges: which way each runs, and where it is
local EDGES = {}
for axis = 1, 3 do
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			local at = { a, b, a }
			at[axis] = 0
			if axis == 1 then
				at[2], at[3] = a, b
			elseif axis == 2 then
				at[1], at[3] = a, b
			else
				at[1], at[2] = a, b
			end
			table.insert(EDGES, { axis = axis, at = at })
		end
	end
end

local function part(size: { number }, pos: { number }, color: C3, material: string, more: any?): Part
	local out: any = { size = size, pos = pos, color = color, material = material }
	for key, value in more or {} do
		out[key] = value
	end
	return out
end

-- a box along an edge, from `from` to `to` of its length (-1 to 1)
local function along(edge: any, off: number, from: number, to: number, thick: number, color: C3, material: string, more: any?): Part
	local size, pos = { thick, thick, thick }, { edge.at[1] * off, edge.at[2] * off, edge.at[3] * off }
	size[edge.axis] = (to - from) / 2 * 0.92
	pos[edge.axis] = (from + to) / 2 * 0.46
	return part(size, pos, color, material, more)
end

local function corner(at: { number }, off: number, size: number, color: C3, material: string, more: any?): Part
	return part({ size, size, size }, { at[1] * off, at[2] * off, at[3] * off }, color, material, more)
end

local function body(color: C3, material: string, clear: number?): Part
	return part({ 0.9, 0.9, 0.9 }, { 0, 0, 0 }, color, material, { name = "Body", clear = clear })
end

-- a ring of small boxes round the die, tipped over and turning
local function ring(out: { Part }, count: number, radius: number, size: { number }, tip: number, speed: number, colors: { C3 }, material: string, more: any?)
	local lean = math.rad(tip)
	local axis = { math.sin(lean), math.cos(lean), 0 }
	for i = 1, count do
		local a = i / count * math.pi * 2
		local x, z = math.cos(a) * radius, math.sin(a) * radius
		local extra = table.clone(more or {})
		extra.turn, extra.speed, extra.rot = axis, speed, { 0, -math.deg(a), -tip }
		extra.extra = if i % 2 == 0 then true else nil
		table.insert(out, part(size, { x * math.cos(lean), -x * math.sin(lean), z }, colors[(i - 1) % #colors + 1], material, extra))
	end
end

local Build: { [string]: () -> { Part } } = {}

function Build.oak()
	local out = { body({ 150, 92, 50 }, "WoodPlanks") }
	for i, edge in EDGES do
		table.insert(out, along(edge, 0.455, -1, 1, 0.1, if i % 2 == 0 then { 116, 68, 36 } else { 132, 80, 42 }, "Wood"))
	end
	for _, at in CORNERS do
		table.insert(out, corner(at, 0.43, 0.2, { 74, 80, 98 }, "Metal")) -- iron caps with a brass nail
		table.insert(out, corner(at, 0.51, 0.07, { 255, 206, 96 }, "Metal", { extra = true }))
	end
	-- a clover that grew out of the top
	local leaf, light = { 74, 176, 70 }, { 134, 226, 96 }
	table.insert(out, part({ 0.05, 0.16, 0.05 }, { 0.38, 0.56, 0.36 }, { 58, 134, 52 }, "SmoothPlastic"))
	for i, at in { { 0.09, 0 }, { -0.09, 0 }, { 0, 0.09 }, { 0, -0.09 } } do
		table.insert(out, part({ 0.13, 0.05, 0.13 }, { 0.38 + at[1], 0.65, 0.36 + at[2] }, if i % 2 == 0 then leaf else light, "SmoothPlastic", { pulse = i }))
	end
	return out
end

function Build.frost()
	local out = { body({ 132, 206, 246 }, "Ice", 0.12) }
	for _, edge in EDGES do
		local top = edge.at[2] > 0
		table.insert(out, along(edge, 0.455, -1, 1, if top then 0.14 else 0.1, if top then { 250, 253, 255 } else { 176, 228, 255 }, if top then "Snow" else "Ice"))
	end
	for i, at in CORNERS do
		-- a crystal at every corner, standing off at an angle
		table.insert(out, part({ 0.13, 0.3, 0.13 }, { at[1] * 0.47, at[2] * 0.45, at[3] * 0.47 }, if i % 2 == 0 then { 214, 246, 255 } else { 122, 214, 255 }, "Neon",
			{ rot = { at[3] * at[2] * 40, i * 20, -at[1] * at[2] * 40 }, clear = 0.15 }))
		table.insert(out, corner(at, 0.42, 0.18, { 160, 222, 252 }, "Ice"))
	end
	for i, at in { { -0.2, 0.47 }, { 0.05, 0.47 }, { 0.28, 0.47 }, { 0.47, 0.1 }, { 0.47, -0.2 }, { -0.47, -0.05 }, { -0.47, 0.24 } } do
		local long = 0.12 + (i * 5 % 4) * 0.045 -- icicles
		table.insert(out, part({ 0.06, long, 0.06 }, { at[1], -0.47 - long / 2, at[2] }, { 206, 242, 255 }, "Glass", { extra = i % 2 == 0 }))
	end
	return out
end

function Build.inferno()
	local out = { body({ 255, 104, 20 }, "Neon") }
	out[1].pulse = 0
	for i, edge in EDGES do
		-- cooled rock, broken where the fire shows
		local gap = ((i * 7) % 5 - 2) * 0.16
		table.insert(out, along(edge, 0.45, -1, gap - 0.14, 0.15, { 46, 30, 34 }, "Basalt"))
		table.insert(out, along(edge, 0.45, gap + 0.14, 1, 0.15, { 58, 36, 38 }, "Basalt"))
		table.insert(out, along(edge, 0.46, gap - 0.14, gap + 0.14, 0.09, { 255, 196, 60 }, "Neon", { pulse = i }))
	end
	for i, at in CORNERS do
		table.insert(out, corner(at, 0.44, 0.22, { 36, 24, 30 }, "Basalt"))
		table.insert(out, corner(at, 0.53, 0.09, { 255, 132, 30 }, "Neon", { pulse = i * 2 }))
	end
	-- flames licking off the top
	for i, at in { { -0.26, -0.22, 0.26 }, { 0.05, 0.1, 0.38 }, { 0.28, -0.12, 0.24 }, { -0.12, 0.3, 0.2 }, { 0.3, 0.32, 0.18 } } do
		table.insert(out, part({ 0.15, at[3], 0.15 }, { at[1], 0.5 + at[3] / 2, at[2] }, { 255, 112, 24 }, "Neon", { bob = 0.07, pulse = i * 1.3 }))
		table.insert(out, part({ 0.09, at[3] * 0.6, 0.09 }, { at[1], 0.52 + at[3], at[2] }, { 255, 222, 92 }, "Neon", { bob = 0.12, pulse = i * 1.3, extra = i > 3 }))
	end
	return out
end

function Build.thunder()
	local out = { body({ 30, 46, 120 }, "SmoothPlastic") }
	for i, edge in EDGES do
		table.insert(out, along(edge, 0.45, -1, 1, 0.1, { 72, 98, 190 }, "Metal"))
		if i % 2 == 1 then
			-- a bolt jumping along the edge
			for j = 0, 3 do
				local side = if j % 2 == 0 then 0.5 else 0.55
				table.insert(out, along(edge, side, -0.72 + j * 0.36, -0.3 + j * 0.36, 0.06, { 255, 238, 84 }, "Neon", { pulse = i + j * 0.6, extra = i % 4 == 1 }))
			end
		end
	end
	for i, at in CORNERS do
		table.insert(out, corner(at, 0.44, 0.2, { 122, 146, 224 }, "Metal"))
		table.insert(out, corner(at, 0.52, 0.11, { 140, 226, 255 }, "Neon", { pulse = i * 1.7 }))
	end
	-- a small storm going round it
	ring(out, 10, 0.82, { 0.07, 0.07, 0.2 }, 24, 3.4, { { 255, 240, 96 }, { 150, 230, 255 } }, "Neon")
	return out
end

function Build.midas()
	local gold, deep, light = { 255, 190, 40 }, { 204, 130, 16 }, { 255, 232, 130 }
	local out = { body(gold, "Metal") }
	for _, edge in EDGES do
		table.insert(out, along(edge, 0.455, -1, 1, 0.12, deep, "Metal"))
		table.insert(out, along(edge, 0.5, -0.66, 0.66, 0.05, light, "Neon"))
	end
	local gems = { { 255, 62, 96 }, { 58, 226, 130 }, { 70, 150, 255 } }
	for i, at in CORNERS do
		table.insert(out, corner(at, 0.44, 0.22, gold, "Metal"))
		table.insert(out, corner(at, 0.54, 0.1, gems[i % 3 + 1], "Neon", { pulse = i }))
	end
	-- a crown
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local tall = if i % 2 == 0 then 0.24 else 0.13
		table.insert(out, part({ 0.13, tall, 0.07 }, { math.cos(a) * 0.27, 0.5 + tall / 2, math.sin(a) * 0.27 }, if i % 2 == 0 then gold else deep, "Metal", { rot = { 0, 90 - math.deg(a), 0 } }))
		if i % 2 == 0 then
			table.insert(out, part({ 0.08, 0.08, 0.08 }, { math.cos(a) * 0.27, 0.78, math.sin(a) * 0.27 }, gems[i // 2 % 3 + 1], "Neon", { pulse = i }))
		end
	end
	return out
end

function Build.brilliant()
	local out = { body({ 150, 228, 250 }, "Glass", 0.2) }
	for i, edge in EDGES do
		table.insert(out, along(edge, 0.45, -1, 1, 0.09, { 146, 212, 236 }, "Neon", { clear = 0.1, pulse = i }))
	end
	local colors = { { 255, 255, 255 }, { 150, 236, 255 }, { 196, 214, 255 }, { 178, 255, 240 } }
	for i, at in CORNERS do
		-- facets: two boxes across each other, so every corner looks cut
		table.insert(out, part({ 0.24, 0.24, 0.24 }, { at[1] * 0.43, at[2] * 0.43, at[3] * 0.43 }, colors[i % 4 + 1], "Glass", { rot = { 45, 0, 35 }, clear = 0.1 }))
		table.insert(out, part({ 0.12, 0.12, 0.12 }, { at[1] * 0.5, at[2] * 0.5, at[3] * 0.5 }, { 236, 250, 255 }, "SmoothPlastic", { rot = { 45, 0, 35 }, pulse = i * 1.4 }))
	end
	-- loose shards drifting round it
	ring(out, 12, 0.86, { 0.1, 0.16, 0.1 }, -20, 0.9, colors, "Neon", { clear = 0.1, bob = 0.05 })
	return out
end

function Build.prism()
	local out = { body({ 28, 22, 52 }, "SmoothPlastic") }
	local function rainbow(at: number): C3
		local function wave(o: number): number
			return math.clamp(math.abs((at * 6 + o) % 6 - 3) - 1, 0, 1) * 200 + 55
		end
		return { wave(0), wave(4), wave(2) }
	end
	for i, edge in EDGES do
		for j = 0, 2 do -- every edge in three colors that run on
			local hue = (i * 3 + j) / 36
			table.insert(out, along(edge, 0.455, -1 + j * 2 / 3, -1 + (j + 1) * 2 / 3, 0.13, rainbow(hue), "Neon", { hue = hue }))
		end
	end
	for i, at in CORNERS do
		table.insert(out, corner(at, 0.47, 0.2, { 255, 255, 255 }, "SmoothPlastic", { pulse = i }))
	end
	ring(out, 14, 0.84, { 0.09, 0.09, 0.09 }, 32, 1.8, { rainbow(0), rainbow(0.14), rainbow(0.29), rainbow(0.43), rainbow(0.57), rainbow(0.71), rainbow(0.86) }, "Neon")
	return out
end

function Build.galaxy()
	local out = { body({ 34, 16, 84 }, "SmoothPlastic") }
	for i, edge in EDGES do
		table.insert(out, along(edge, 0.455, -1, 1, 0.1, { 74, 32, 160 }, "SmoothPlastic"))
		for j = 0, 2 do -- stars caught in the edge
			local at = -0.7 + j * 0.55 + (i * 3 % 5) * 0.06
			table.insert(out, along(edge, 0.485, at, at + 0.13, 0.06, if (i + j) % 3 == 0 then { 255, 150, 236 } else { 220, 236, 255 }, "Neon", { pulse = i * 1.9 + j * 2.3, extra = j == 1 }))
		end
	end
	for i, at in CORNERS do
		table.insert(out, corner(at, 0.45, 0.19, { 116, 48, 220 }, "Neon", { pulse = i }))
	end
	-- two belts of stars and a planet with a moon
	ring(out, 16, 0.92, { 0.07, 0.05, 0.16 }, 22, 0.8, { { 255, 150, 236 }, { 176, 110, 255 }, { 120, 170, 255 } }, "Neon")
	ring(out, 9, 1.08, { 0.05, 0.05, 0.05 }, 22, 1.2, { { 255, 255, 255 }, { 255, 214, 250 } }, "Neon")
	table.insert(out, part({ 0.2, 0.2, 0.2 }, { 0.95, -0.38, 0 }, { 90, 190, 255 }, "SmoothPlastic", { turn = { 0.37, 0.93, 0 }, speed = 1.5, shape = "Ball" }))
	table.insert(out, part({ 0.13, 0.13, 0.13 }, { -0.86, 0.35, 0 }, { 255, 180, 90 }, "SmoothPlastic", { turn = { 0.37, 0.93, 0 }, speed = 2.1, shape = "Ball" }))
	return out
end

function Build.celestial()
	local gold, white = { 255, 206, 84 }, { 255, 252, 244 }
	local out = { body({ 248, 244, 236 }, "Marble") }
	for i, edge in EDGES do
		table.insert(out, along(edge, 0.455, -1, 1, 0.12, gold, "Metal"))
		table.insert(out, along(edge, 0.505, -0.6, 0.6, 0.045, { 255, 244, 190 }, "Neon", { pulse = i }))
	end
	for i, at in CORNERS do
		table.insert(out, corner(at, 0.45, 0.21, gold, "Metal"))
		table.insert(out, corner(at, 0.55, 0.1, { 150, 232, 255 }, "Neon", { pulse = i }))
	end
	-- wings, three feathers each, that beat
	for _, side in { -1, 1 } do
		for i, feather in { { 0.62, 0.3, 24 }, { 0.5, 0.12, 6 }, { 0.36, -0.05, -14 } } do
			table.insert(out, part({ feather[1], 0.15, 0.06 }, { side * (0.52 + feather[1] / 2), feather[2] + 0.1, -0.12 - i * 0.05 }, if i == 2 then { 170, 196, 226 } else { 226, 208, 170 }, "Neon",
				{ rot = { 0, side * 14, side * feather[3] }, bob = 0.06, pulse = i * 0.7 }))
			table.insert(out, part({ feather[1] * 0.4, 0.09, 0.07 }, { side * (0.46 + feather[1]), feather[2] + 0.1 + feather[3] * 0.004, -0.12 - i * 0.05 }, gold, "SmoothPlastic",
				{ rot = { 0, side * 14, side * feather[3] }, bob = 0.06, pulse = i * 0.7 }))
		end
	end
	-- a halo
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2
		table.insert(out, part({ 0.08, 0.07, 0.2 }, { math.cos(a) * 0.36, 0.78, math.sin(a) * 0.36 }, { 255, 232, 130 }, "Neon",
			{ rot = { 0, -math.deg(a), 0 }, turn = { 0, 1, 0 }, speed = 1.2 }))
	end
	return out
end

local made: { [string]: { Part } } = {}

-- the parts of a kind, without its six pictures
function DiceModels.parts(id: string): { Part }
	made[id] = made[id] or Build[id]()
	return made[id]
end

-- where each of the six sides sits: its way out, and its picture's up. The first faces the player.
DiceModels.Sides = {
	{ { 0, 0, 1 }, { 0, 1, 0 } },
	{ { 1, 0, 0 }, { 0, 1, 0 } },
	{ { 0, 1, 0 }, { 0, 0, -1 } },
	{ { 0, 0, -1 }, { 0, 1, 0 } },
	{ { -1, 0, 0 }, { 0, 1, 0 } },
	{ { 0, -1, 0 }, { 0, 0, 1 } },
}

local function cross(a: { number }, b: { number }): { number }
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end

-- a side's plate and picture as plain boxes in the die's own space, for the podium and for tests
function DiceModels.side(index: number, face: string): { Part }
	local out, up = DiceModels.Sides[index][1], DiceModels.Sides[index][2]
	local right = cross(up, out)
	local roll = DiceKinds.roll(face) :: DiceKinds.Roll
	local function box(x: number, y: number, z: number, w: number, h: number, color: C3, material: string): Part
		local size, pos = {}, {}
		for i = 1, 3 do
			size[i] = math.abs(right[i]) * w + math.abs(up[i]) * h + math.abs(out[i]) * 0.05
			pos[i] = right[i] * x + up[i] * y + out[i] * z
		end
		return part(size, pos, color, material)
	end
	local parts = { box(0, 0, DiceModels.PlateAt, DiceModels.Plate, DiceModels.Plate, roll.color, if roll.lit then "Neon" else "SmoothPlastic") }
	local cell = DiceModels.Cell
	for _, rect in DiceModels.Boxes[face] do
		table.insert(parts, box(rect.x * cell, rect.y * cell, DiceModels.InkAt, rect.w * cell, rect.h * cell, DiceModels.ink(roll, rect.bright), "Neon"))
	end
	return parts
end

function DiceModels.ink(roll: DiceKinds.Roll, bright: boolean): C3
	local ink = roll.ink
	if not bright then
		return ink
	elseif roll.lit then
		return { 255, 255, 255 } -- grey on a plate that glows
	end
	-- the second color: halfway to white on a dark ink, to the plate on a light one
	local light = (ink[1] + ink[2] + ink[3]) / 3 > 215
	local to = if light then roll.color else { 255, 255, 255 }
	return { (ink[1] + to[1]) / 2, (ink[2] + to[2]) / 2, (ink[3] + to[3]) / 2 }
end

-- the pictures a die of the podium shows, one a side
DiceModels.Display = { "gold", "sweet", "jackpot", "divine", "star", "pull" }

-- one part as the podium's pieces are written (UpgradeShow.fromSpecs), `size` studs to the die's side
-- A picture is too fine for its cubes, so it says which `side` it is painted on
local function piece(one: Part, size: number, at: { number }, side: number?, out: { number }?): any
	return {
		{ one.size[1] * size, one.size[2] * size, one.size[3] * size },
		{ one.pos[1] * size + at[1], one.pos[2] * size + at[2], one.pos[3] * size + at[3] },
		one.color, one.material, one.shape, rot = one.rot, clear = one.clear,
		face = out, side = side,
		name = if one.turn then "Tier" else nil, -- what circles a die does not count in its size
	}
end

-- a whole die, for the podium
function DiceModels.whole(id: string): { any }
	local out = {}
	for _, one in DiceModels.parts(id) do
		table.insert(out, piece(one, 4, { 0, 0, 0 }))
	end
	for i = 1, 6 do
		for n, one in DiceModels.side(i, DiceModels.Display[i]) do
			table.insert(out, if n == 1 then piece(one, 4, { 0, 0, 0 }) else piece(one, 4, { 0, 0, 0 }, i, DiceModels.Sides[i][1]))
		end
	end
	return out
end

-- where each die of a heap lies, in die sides
local HEAP = { { 0, 0, 0 }, { 1.15, 0, 0.15 }, { -1.15, 0, 0.1 }, { 0.55, 1.05, 0.1 }, { -0.55, 1.05, 0.05 }, { 0, 2.1, 0.1 }, { 0, 0, 1.15 } }

local FINE = 0.01 -- of a die's volume: trim smaller than this is not seen from across a room

-- `count` dice in a heap, with less on each. From `far` away their pictures are plain plates, and fine trim is left out.
function DiceModels.heap(id: string, count: number, far: boolean?): { any }
	local out = {}
	for n = 1, count do
		local spot = HEAP[n]
		local at = { spot[1] * 2, spot[2] * 2, spot[3] * 2 }
		for _, one in DiceModels.parts(id) do
			if not one.turn and not one.extra and not one.bob and not (far and one.size[1] * one.size[2] * one.size[3] < FINE) then
				table.insert(out, piece(one, 2, at))
			end
		end
		for i = 3, 5 do -- the top and the sides that are seen
			for k, one in DiceModels.side(i, DiceModels.Display[(i + n) % 6 + 1]) do
				if k == 1 then
					table.insert(out, piece(one, 2, at))
				elseif not far then
					table.insert(out, piece(one, 2, at, n * 6 + i, DiceModels.Sides[i][1]))
				end
			end
		end
	end
	return out
end

return DiceModels
