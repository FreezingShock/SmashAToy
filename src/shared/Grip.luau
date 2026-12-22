--!strict
-- Pure rules of the three timing games that tighten the claw once it has a toy. One is picked for
-- each grab. Shared so the client can react at once with the answer the server will give.
--   rings: press as each ring closes       dots: click circles in order       path: drag along a line
-- Places are in board units: the middle of the board is 0, 0, x runs right and y runs down.
local Grip = {}

export type Point = { number } -- x, y
export type Path = { points: { Point }, at: { number }, length: number }
export type Trace = {
	path: Path,
	count: number, -- how many stretches the path is graded in
	start: number,
	progress: number, -- how far along the path the handle is
	worst: number, -- furthest off the line in this stretch
	results: { string },
	burned: boolean, -- the fuse caught up
}

Grip.Kinds = { "rings", "dots", "path" }

-- any of the three, but never the same one twice in a row
function Grip.pick(last: string?, random: (number) -> number): string
	local from = {}
	for _, kind in Grip.Kinds do
		if kind ~= last then
			table.insert(from, kind)
		end
	end
	return from[random(#from)]
end

-- how many results each game gives for a rarity with this many squeezes
function Grip.count(economy: any, kind: string, squeezes: number): number
	local rules = economy.Qte[kind]
	return if rules then squeezes * rules.perSqueeze + rules.extra else squeezes
end

-- claw upgrades make every window this much wider
function Grip.grow(economy: any, level: number): number
	local windows = economy.Upgrades.claw.perfectWindow
	return windows[level + 1] / windows[1]
end

-- dots -----------------------------------------------------------------------------------

-- circles that never touch, each a fair reach from the one before
function Grip.dots(config: any, count: number, random: (number) -> number): { Point }
	local board = config.Board
	local function roll(range: number): number
		return math.round((random(2001) - 1001) / 1000 * range * 1000) / 1000
	end
	local out: { Point } = {}
	for i = 1, count do
		local best: Point, bestScore = { 0, 0 }, -math.huge
		for _ = 1, 60 do
			local spot = { roll(board.x), roll(board.y) }
			local gap = math.huge
			for _, other in out do
				gap = math.min(gap, math.sqrt((other[1] - spot[1]) ^ 2 + (other[2] - spot[2]) ^ 2))
			end
			-- far enough from all, and not a full board's jump from the last
			local before = out[i - 1]
			local jump = if before then math.sqrt((before[1] - spot[1]) ^ 2 + (before[2] - spot[2]) ^ 2) else 0
			local score = math.min(gap, config.DotGap) - math.max(0, jump - config.DotReach)
			if score > bestScore then
				best, bestScore = spot, score
			end
		end
		out[i] = best
	end
	return out
end

-- how well a circle was hit, from the seconds since the one before it. A slip is a wrong circle first.
function Grip.judgeDot(economy: any, seconds: number, level: number, slipped: boolean): string
	local rules, grow = economy.Qte.dots, Grip.grow(economy, level)
	if seconds <= rules.perfect * grow and not slipped then
		return "Perfect"
	elseif seconds <= rules.good * grow then
		return "Good"
	end
	return "Miss"
end

-- a circle left alone this long is lost and the next one opens
function Grip.dotLimit(economy: any, level: number): number
	return economy.Qte.dots.limit * Grip.grow(economy, level)
end

-- path ------------------------------------------------------------------------------------

local TAU = math.pi * 2
-- each runs from u = 0 to 1 and fits a board of 1 by 1
local SHAPES: { [string]: (number) -> (number, number) } = {
	loop = function(u)
		local a = math.rad(130) + u * math.rad(300)
		return math.cos(a) * 0.85, math.sin(a) * 0.95
	end,
	wave = function(u)
		return -1 + 2 * u, math.sin(u * TAU * 1.25) * 0.75
	end,
	spiral = function(u)
		local a, r = math.pi + u * TAU * 1.45, 1 - 0.62 * u
		return math.cos(a) * r, math.sin(a) * r
	end,
	eight = function(u)
		local a = math.pi * 0.5 + u * TAU * 0.92
		return math.sin(a * 2) * 0.62, math.cos(a) * 0.95
	end,
	heart = function(u)
		local a = u * TAU * 0.94
		return math.sin(a) ^ 3 * 0.95, -(13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a)) / 17
	end,
}
Grip.Shapes = { "loop", "wave", "spiral", "eight", "heart" }

-- lengths along a line of points, so both sides measure the same path
function Grip.measure(points: { Point }): Path
	local at, length = { 0 }, 0
	for i = 2, #points do
		length += math.sqrt((points[i][1] - points[i - 1][1]) ^ 2 + (points[i][2] - points[i - 1][2]) ^ 2)
		at[i] = length
	end
	return { points = points, at = at, length = length }
end

function Grip.path(config: any, shape: string, flip: boolean): { Point }
	local out = {}
	for i = 0, config.PathPoints do
		local x, y = SHAPES[shape](i / config.PathPoints)
		x *= config.PathWide * (if flip then -1 else 1)
		out[i + 1] = { math.round(x * 1000) / 1000, math.round(y * config.Board.y * 1000) / 1000 }
	end
	return out
end

-- the place on the path `along` studs from its start, and the way it runs there in radians
function Grip.along(path: Path, along: number): (number, number, number)
	along = math.clamp(along, 0, path.length)
	for i = 2, #path.points do
		if along <= path.at[i] or i == #path.points then
			local a, b = path.points[i - 1], path.points[i]
			local f = (along - path.at[i - 1]) / math.max(path.at[i] - path.at[i - 1], 1e-6)
			return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, math.atan2(b[2] - a[2], b[1] - a[1])
		end
	end
	return 0, 0, 0
end

-- the nearest place on the stretch of path from `low` to `high`, and how far off it is
local function nearest(path: Path, x: number, y: number, low: number, high: number): (number, number)
	local best, bestOff = low, math.huge
	for i = 2, #path.points do
		if path.at[i] >= low and path.at[i - 1] <= high then
			local a, b = path.points[i - 1], path.points[i]
			local dx, dy = b[1] - a[1], b[2] - a[2]
			local size = dx * dx + dy * dy
			local span = path.at[i] - path.at[i - 1]
			local f = if size > 0 then ((x - a[1]) * dx + (y - a[2]) * dy) / size else 0
			f = math.clamp(f, math.max(0, (low - path.at[i - 1]) / span), math.min(1, (high - path.at[i - 1]) / span))
			local off = math.sqrt((a[1] + dx * f - x) ^ 2 + (a[2] + dy * f - y) ^ 2)
			if off < bestOff then
				best, bestOff = path.at[i - 1] + span * f, off
			end
		end
	end
	return best, bestOff
end

-- how far along the path the fuse has burned
function Grip.fuse(economy: any, start: number, time: number): number
	local rules = economy.Qte.path
	return (time - start - rules.head) * rules.fuse
end

-- when the fuse reaches the end
function Grip.pathEnd(economy: any, path: Path, start: number): number
	return start + economy.Qte.path.head + path.length / economy.Qte.path.fuse
end

function Grip.trace(path: Path, count: number, start: number): Trace
	return { path = path, count = count, start = start, progress = 0, worst = 0, results = {}, burned = false }
end

function Grip.traced(trace: Trace): boolean
	return trace.burned or #trace.results >= trace.count
end

-- feeds in where the finger, pointer or stick is. The handle follows it along the path, while the
-- distance off the line decides the grade; too far off, the handle waits.
function Grip.follow(config: any, economy: any, trace: Trace, level: number, x: number, y: number, time: number)
	if Grip.traced(trace) then
		return
	end
	if Grip.fuse(economy, trace.start, time) >= math.max(trace.progress, 1e-3) then
		trace.burned = true
		return
	end
	local rules, grow = economy.Qte.path, Grip.grow(economy, level)
	local to, off = nearest(trace.path, x, y, math.max(0, trace.progress - config.PathBack), trace.progress + config.PathStep)
	if off > config.PathHold then
		-- only counts against a handle that is on its way, not a first press beside it
		if trace.progress > 0 then
			trace.worst = off
		end
		return
	end
	-- the first touch is allowed to be a little beside the start
	if trace.progress > 0.05 then
		trace.worst = math.max(trace.worst, off)
	end
	trace.progress = math.max(trace.progress, to)
	local stretch = trace.path.length / trace.count
	while #trace.results < trace.count and trace.progress >= stretch * (#trace.results + 1) - config.PathEnd do
		table.insert(trace.results, if trace.worst <= rules.perfect * grow then "Perfect" elseif trace.worst <= rules.good * grow then "Good" else "Miss")
		trace.worst = 0
	end
end

return Grip
