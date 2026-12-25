-- Pure: the glowing pad in the middle of the hall. A voxel disc with a running rim in the seven
-- rarity colours, a pixel "smash burst" that ripples from its middle, a turning ring of dashes,
-- seven rarity cubes circling it and little voxels drifting up. The server builds `parts()`,
-- the client moves and repaints them with `pose` and `paint`, so a preview sees the same thing.
-- Everything is measured from the pad's middle, on the floor.
local Rarity = require(script.Parent.Rarity)

local SpawnPad = {}

SpawnPad.Radius = 9 -- studs; the floor round it is kept clear by MapLayout.atrium

export type Part = { role: string, index: number, size: Vector3, at: Vector3, color: Color3, glow: boolean }

local DARK = Color3.fromRGB(24, 18, 58)
local AQUA = Color3.fromRGB(40, 235, 255)
local PINK = Color3.fromRGB(255, 70, 220)
local GOLD = Color3.fromRGB(255, 190, 40)
local HOT = Color3.fromRGB(255, 225, 140)

local CELL = 1.4 -- a rim voxel
local ACROSS = 6 -- rim voxels from the middle to the edge
local ROUND = (ACROSS + 0.4) ^ 2 -- a pixel circle with no lone voxel at its four tips
local PIXEL = 0.72 -- an emblem voxel
local DASHES = 16
local SPARKS = 18

-- the emblem, seen from above: G gold, W white-hot
local BURST = {
	"......G......",
	".G....G....G.",
	"..G..GGG..G..",
	"...G.G.G.G...",
	"....G...G....",
	"..GG..W..GG..",
	"GGG..WWW..GGG",
	"..GG..W..GG..",
	"....G...G....",
	"...G.G.G.G...",
	"..G..GGG..G..",
	".G....G....G.",
	"......G......",
}

local function rarity(i: number): Color3
	local c = Rarity.Info[Rarity.Order[(i - 1) % #Rarity.Order + 1]].trim
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- a colour part way round the seven rarities, for `at` in turns
local function wheel(at: number): Color3
	local f = (at % 1) * #Rarity.Order
	local i = math.floor(f)
	return rarity(i + 1):Lerp(rarity(i + 2), f - i)
end

local rim: { Vector3 }? = nil

-- the cells of a pixel circle's edge, in order round it
local function rimCells(): { Vector3 }
	if rim then
		return rim
	end
	local out = {}
	local n = ACROSS
	local function inside(i: number, j: number): boolean
		return i * i + j * j <= ROUND
	end
	for i = -n, n do
		for j = -n, n do
			if inside(i, j) and not (inside(i + 1, j) and inside(i - 1, j) and inside(i, j + 1) and inside(i, j - 1)) then
				table.insert(out, Vector3.new(i * CELL, 0, j * CELL))
			end
		end
	end
	table.sort(out, function(a, b)
		return math.atan2(a.Z, a.X) < math.atan2(b.Z, b.X)
	end)
	rim = out
	return out
end

function SpawnPad.parts(): { Part }
	local out: { Part } = {}
	local function put(role: string, index: number, size: Vector3, at: Vector3, color: Color3, glow: boolean)
		table.insert(out, { role = role, index = index, size = size, at = at, color = color, glow = glow })
	end

	-- the dark plate: rows of a pixel circle. Its top (0.2) is under everything that glows.
	local n = ACROSS
	for j = -n, n do
		local half = math.floor(math.sqrt(ROUND - j * j))
		put("plate", j + n + 1, Vector3.new((2 * half + 1) * CELL, 0.12, CELL), Vector3.new(0, 0.14, j * CELL), DARK, false)
	end

	for i, cell in rimCells() do
		put("rim", i, Vector3.new(CELL - 0.18, 0.22, CELL - 0.18), cell + Vector3.new(0, 0.26, 0), rarity(i), true)
	end

	local mid = (#BURST + 1) / 2
	local index = 0
	for row, line in BURST do
		for col = 1, #line do
			local letter = string.sub(line, col, col)
			if letter ~= "." then
				index += 1
				local at = Vector3.new((col - mid) * PIXEL, 0.26, (row - mid) * PIXEL)
				put("burst", index, Vector3.new(PIXEL - 0.06, 0.18, PIXEL - 0.06), at, if letter == "W" then HOT else GOLD, true)
			end
		end
	end

	for i = 1, DASHES do
		put("dash", i, Vector3.new(1.3, 0.1, 0.36), Vector3.new(0, 0.25, 0), if i % 2 == 0 then AQUA else PINK, true)
	end

	for i = 1, #Rarity.Order do
		put("cube", i, Vector3.one * 0.85, Vector3.new(0, 2, 0), rarity(i), true)
	end

	for i = 1, SPARKS do
		put("spark", i, Vector3.one * 0.3, Vector3.new(0, 1, 0), if i % 3 == 0 then GOLD elseif i % 3 == 1 then AQUA else PINK, true)
	end
	return out
end

SpawnPad.Moving = { dash = true, cube = true, spark = true }

local TAU = math.pi * 2

-- where a moving part is at time `t`: its place from the pad's middle, its size and see-through.
-- `t` is the server's clock, so angles go round (% TAU) before a CFrame gets them: it keeps too few digits for big ones
function SpawnPad.pose(role: string, index: number, t: number): (CFrame, number, number)
	if role == "dash" then
		local a = (index / DASHES * TAU + t * 0.45) % TAU
		return CFrame.new(math.cos(a) * 6.3, 0.25, math.sin(a) * 6.3) * CFrame.Angles(0, -a + math.pi / 2, 0), 1, 0
	elseif role == "cube" then
		local a = index / #Rarity.Order * math.pi * 2 - t * 0.55
		local y = 2.1 + math.sin(t * 1.6 + index * 1.9) * 0.55
		return CFrame.new(math.cos(a) * 8.1, y, math.sin(a) * 8.1) * CFrame.Angles((t * 0.9 + index) % TAU, (t * 1.3 + index * 2) % TAU, 0.6), 1, 0
	end
	-- a spark: rises from its own spot, shrinking and fading, then starts again
	local life = 2.4 + (index % 5) * 0.35
	local run = t / life + (index * 0.618) % 1
	local u, go = run % 1, math.floor(run)
	local a = (index * 2.399 + go * 1.7) % (math.pi * 2)
	local r = 2 + ((index * 7 + go * 3) % 11) * 0.55
	local y = 0.4 + u * (3.5 + index % 4)
	local at = CFrame.new(math.cos(a) * r, y, math.sin(a) * r) * CFrame.Angles(u * 3, u * 4 + index, 0)
	return at, 1 - u * 0.6, math.clamp(math.max(u - 0.45, 0) / 0.55 + math.max(0.1 - u, 0) * 8, 0, 1)
end

-- the colour of a rim or burst voxel at time `t`; `calm` holds the flashing still
function SpawnPad.paint(part: Part, t: number, calm: boolean): Color3
	if part.role == "rim" then
		if calm then
			return part.color
		end
		local round = part.index / #rimCells()
		-- the seven colours sit round the rim and turn; a bright head runs the other way
		local color = wheel(round + t * 0.08)
		local head = math.max(0, math.cos((round * 3 - t * 0.7) * math.pi * 2)) ^ 6
		return color:Lerp(DARK, 0.3):Lerp(color:Lerp(Color3.new(1, 1, 1), 0.45), head)
	elseif part.role == "burst" then
		if calm then
			return part.color
		end
		-- a ring of light leaving the middle, like a hit landing
		local far = math.sqrt(part.at.X ^ 2 + part.at.Z ^ 2)
		local front = (t % 2.2) * 8
		local lit = math.max(0, 1 - math.abs(far - front) / 1.1)
		return part.color:Lerp(PINK, if far > 2.2 then 0.12 else 0):Lerp(Color3.new(1, 1, 1), lit * 0.7)
	end
	return part.color
end

return SpawnPad
