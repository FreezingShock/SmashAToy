--!strict
-- Pure claw machine rules, shared so the client can react at once with the same answer the
-- server will give. Positions are studs from the machine's centre.
local Traits = require(script.Parent.Traits)

local Claw = {}

export type Prize = {
	id: string,
	x: number,
	z: number,
	yaw: number,
	trait: string?,
	size: string?,
	rarity: number?, -- 1 (Common) to 7
	chance: number?, -- 0 to 1: how likely this new toy was, shown when it is won
	left: number?, -- plays it still waits, for one above the machine's rarity
	new: boolean?, -- one the player had not won yet when it was put there
}
export type Shape = { radius: number, height: number, scale: number }

-- how big a prize stands in the pit
function Claw.shape(config: any, toy: any, sizeId: string?): Shape
	local g = toy.grid
	local size = Traits.size(sizeId)
	local plain = config.ToySize / math.max(g[1], g[2], g[3])
	local scale = Traits.scale(g, plain, if size then size.shelf else 1, config.ToyMax, config.ToyMax)
	return { radius = math.max(g[1], g[3]) * scale / 2, height = g[2] * scale, scale = scale }
end

-- where a prize stands on a spot: a little off its middle, a little turned
function Claw.place(config: any, cell: number, id: string, random: (number) -> number, luck: Traits.Luck?): Prize
	local spot = config.Cells[cell]
	local function wobble(range: number): number
		return (random(201) - 101) / 100 * range
	end
	-- every toy rolls its trait and size in the open, so there is something to aim for
	local trait, size = Traits.roll(function()
		return (random(1000000) - 1) / 1000000
	end, luck)
	return {
		id = id,
		trait = trait,
		size = size,
		x = spot[1] + wobble(config.Jitter),
		z = spot[2] + wobble(config.Jitter),
		yaw = wobble(config.Turn),
	}
end

-- Draws a new toy for a spot (shared/Pool decides what the machine can hold)
export type Draw = (cell: number) -> Prize

-- a full pit, one toy per spot
function Claw.stock(config: any, draw: Draw): { Prize }
	local pit: { Prize } = {}
	for cell = 1, #config.Cells do
		pit[cell] = draw(cell)
	end
	return pit
end

-- Puts a new toy where toy `index` was won, takes away those above the machine's rarity `own` that have
-- waited their plays, and swaps `fresh` plain toys for new ones so there is always something new to spot.
-- A toy with a trait or size, the one not won yet and one above the machine's rarity stay.
function Claw.refill(config: any, pit: { Prize }, index: number, draw: Draw, random: (number) -> number, fresh: number, own: number)
	pit[index] = draw(index)
	for i, prize in pit do
		if i ~= index and prize.left then
			prize.left -= 1
			if prize.left <= 0 then
				pit[i] = draw(i)
			end
		end
	end
	for _ = 1, fresh do
		local plain = {}
		for i, prize in pit do
			if i ~= index and not prize.trait and not prize.size and not prize.new and (prize.rarity or 1) <= own then
				table.insert(plain, i)
			end
		end
		if #plain > 0 then
			local i = plain[random(#plain)]
			pit[i] = draw(i)
		end
	end
end

-- two toys trade places. Toy i still stands on spot i.
local function swap(pit: { Prize }, i: number, j: number)
	local a, b = table.clone(pit[i]), table.clone(pit[j])
	a.x, a.z, a.yaw, b.x, b.z, b.yaw = b.x, b.z, b.yaw, a.x, a.z, a.yaw
	pit[i], pit[j] = b, a
end

-- the same toys on different spots, so no two plays look alike. Toy i still stands on spot i.
function Claw.shuffle(pit: { Prize }, random: (number) -> number)
	for i = #pit, 2, -1 do
		local j = random(i)
		if i ~= j then
			swap(pit, i, j)
		end
	end
end

function Claw.limit(config: any, x: number, z: number): (number, number)
	return math.clamp(x, -config.Range.x, config.Range.x), math.clamp(z, -config.Range.z, config.Range.z)
end

-- a place beside the prize hole for one over it: the nearest edge that the rails reach
function Claw.offHole(config: any, x: number, z: number): (number, number)
	local hole, range = config.Hole, config.Range
	local left, right = hole.x - hole.w / 2, hole.x + hole.w / 2
	local back, front = hole.z - hole.d / 2, hole.z + hole.d / 2
	if x <= left or x >= right or z <= back or z >= front then
		return x, z
	end
	local bestX, bestZ, least = x, z, math.huge
	for _, edge in { { left, z }, { right, z }, { x, back }, { x, front } } do
		local off = math.abs(edge[1] - x) + math.abs(edge[2] - z)
		if off < least and math.abs(edge[1]) <= range.x and math.abs(edge[2]) <= range.z then
			bestX, bestZ, least = edge[1], edge[2], off
		end
	end
	return bestX, bestZ
end

-- The toy a claw coming straight down meets first (the tallest under it), and how far off its
-- centre the claw is. Nil over the shaft or a gap. `shapes` runs parallel to `pit`.
function Claw.touch(config: any, pit: { Prize }, shapes: { Shape }, x: number, z: number): (number?, number)
	local best: number?, bestHeight, bestDistance = nil, 0, math.huge
	for i, prize in pit do
		local shape = shapes[i]
		local distance = math.sqrt((prize.x - x) ^ 2 + (prize.z - z) ^ 2)
		if shape and distance <= shape.radius + config.TouchRadius then
			local higher = shape.height > bestHeight + 0.05
			local same = math.abs(shape.height - bestHeight) <= 0.05
			if higher or (same and distance < bestDistance) then
				best, bestHeight, bestDistance = i, shape.height, distance
			end
		end
	end
	return best, bestDistance
end

function Claw.nearest(pit: { Prize }, x: number, z: number): number
	local best, bestDistance = 1, math.huge
	for i, prize in pit do
		local distance = (prize.x - x) ^ 2 + (prize.z - z) ^ 2
		if distance < bestDistance then
			best, bestDistance = i, distance
		end
	end
	return best
end

-- What a claw that always comes down on something takes: the toy under it, or the nearest one when
-- it hangs over a gap. The last value says whether it had to slide over to it.
function Claw.settle(config: any, pit: { Prize }, shapes: { Shape }, x: number, z: number): (number, number, boolean)
	local index, distance = Claw.touch(config, pit, shapes, x, z)
	if index then
		return index, distance, false
	end
	local near = Claw.nearest(pit, x, z)
	return near, math.sqrt((pit[near].x - x) ^ 2 + (pit[near].z - z) ^ 2), true
end

-- The toy lit before the player has called one, in a machine of rarity `own`: the one that pays the most.
function Claw.favorite(economy: any, pit: { Prize }, own: number): number
	local best, most = 1, -1
	for i, prize in pit do
		local worth = economy.toy(prize.rarity or own).value * Traits.value(prize.trait, prize.size)
		if worth > most then
			best, most = i, worth
		end
	end
	return best
end

local NEXT_TO = 3.3 -- studs between the middles of two spots that count as next to each other: a row, a column or a corner

-- the spots next to each spot
local beside: { [any]: { { number } } } = setmetatable({}, { __mode = "k" }) :: any
function Claw.beside(config: any): { { number } }
	local cells = config.Cells
	if not beside[cells] then
		local all = {}
		for i, a in cells do
			all[i] = {}
			for j, b in cells do
				if i ~= j and math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) < NEXT_TO then
					table.insert(all[i], j)
				end
			end
		end
		beside[cells] = all
	end
	return beside[cells]
end

-- how many hops each spot is from spot `from`
function Claw.steps(config: any, from: number): { number }
	local next_, out, open = Claw.beside(config), table.create(#config.Cells, 0), { from }
	local seen = { [from] = true }
	while #open > 0 do
		local at = table.remove(open, 1) :: number
		for _, to in next_[at] do
			if not seen[to] then
				seen[to] = true
				out[to] = out[at] + 1
				table.insert(open, to)
			end
		end
	end
	return out
end

-- How likely the light stops on each toy, adding up to 1, when toy `called` is called. It scatters from there, so
-- the toys next to it share the most of what is left, those further off less and less. `luck` is the dice's, 0 to 1.
-- The server rolls these and the screen shows them.
function Claw.call(config: any, economy: any, pit: { Prize }, own: number, called: number, luck: number): { number }
	local rules, steps = economy.Call, Claw.steps(config, called)
	local function rare(prize: Prize): boolean
		return (prize.rarity or 1) > own
	end
	local mine = (rules.first + (rules.best - rules.first) * luck) * (if rare(pit[called]) then rules.rare else 1)
	local all, out = 0, {}
	for i, prize in pit do
		out[i] = if i == called then 0 else rules.far ^ (steps[i] - 1) * (if rare(prize) then rules.stray else 1)
		all += out[i]
	end
	for i in out do
		out[i] = if i == called then mine else out[i] / all * (1 - mine)
	end
	return out
end

-- The light's way from toy `from` to toy `to` in so many hops, each to a toy next to the last one. Every way there is
-- can come up; going straight back is rarer, so that it wanders.
function Claw.wander(config: any, from: number, to: number, hops: number, random: (number) -> number): { number }
	local next_ = Claw.beside(config)
	-- how many ways lead from each spot to `to` in 0, 1, 2... hops
	local ways: { { number } } = { table.create(#next_, 0) }
	ways[1][to] = 1
	for k = 2, hops do
		ways[k] = table.create(#next_, 0)
		for i, list in next_ do
			for _, j in list do
				ways[k][i] += ways[k - 1][j]
			end
		end
	end
	local out, at, last = {}, from, 0
	for step = 1, hops do
		local left, all = ways[hops - step + 1], 0
		local function weight(j: number): number
			return left[j] * (if j == last then 0.2 else 1)
		end
		for _, j in next_[at] do
			all += weight(j)
		end
		local roll, going = (random(1000000) - 1) / 1000000 * all, at
		for _, j in next_[at] do
			local w = weight(j)
			if w > 0 then
				going = j
				roll -= w
				if roll < 0 then
					break
				end
			end
		end
		out[step], last, at = going, at, going
	end
	return out
end

-- the toy a roll from 0 up to 1 lands on
function Claw.lit(shares: { number }, roll: number): number
	for i, share in shares do
		roll -= share
		if roll < 0 then
			return i
		end
	end
	return #shares
end

-- When the light hops, in seconds from its first one: quick at first, then slower and slower to the last one.
function Claw.hops(config: any): { number }
	local chase, out = config.Chase, {}
	for i = 1, chase.Hops do
		out[i] = chase.Time * (i / chase.Hops) ^ chase.Slow
	end
	return out
end

-- seconds from GRAB until the toy hangs before the camera and the dice fall
function Claw.before(config: any): number
	local chase = config.Chase
	return chase.Scatter + chase.Time + chase.Hold + chase.Slam + chase.Lift
end

-- The toy one step from toy `from` toward dx, dz (one of them 1 or -1), for keys and a gamepad. Stays
-- where it is at the edge.
function Claw.step(pit: { Prize }, from: number, dx: number, dz: number): number
	local best, least = from, math.huge
	local at = pit[from]
	for i, prize in pit do
		local x, z = prize.x - at.x, prize.z - at.z
		local ahead, aside = x * dx + z * dz, math.abs(x * dz) + math.abs(z * dx)
		-- further ahead than to the side, or it is not that way
		if i ~= from and ahead > 0.6 and aside < ahead * 2.5 then
			local score = ahead + aside * 2
			if score < least then
				best, least = i, score
			end
		end
	end
	return best
end

-- seconds the claw takes from where it waits to a toy at x, z
function Claw.travel(config: any, x: number, z: number): number
	local far = math.sqrt((x - config.Start.x) ^ 2 + (z - config.Start.z) ^ 2)
	return math.max(config.Travel.Least, far / config.Travel.Speed)
end

-- how far the claw has to be let down to touch a toy of this height without hitting the floor
function Claw.reach(config: any, height: number): number
	local toToy = config.Hub - config.PalmBelow - (config.Floor + height)
	local toFloor = config.Hub - config.TipBelow - config.Floor - 0.05
	return math.min(toToy, toFloor)
end

return Claw
