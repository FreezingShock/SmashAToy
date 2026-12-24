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

-- Toys above the machine's rarity stand on the spots the claw lands on least (config.HardCells), as far
-- as there are spots for them.
function Claw.arrange(config: any, pit: { Prize }, own: number, random: (number) -> number)
	local free: { number } = {}
	for _, cell in config.HardCells do
		if (pit[cell].rarity or 1) <= own then
			table.insert(free, cell)
		end
	end
	for i, prize in pit do
		if #free > 0 and (prize.rarity or 1) > own and not table.find(config.HardCells, i) then
			swap(pit, i, table.remove(free, random(#free)) :: number)
		end
	end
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

-- What the claw comes up with when it is let go here: the toy under it, or one so close to it that it
-- slides over. Nil only over the shaft.
function Claw.catch(config: any, pit: { Prize }, shapes: { Shape }, x: number, z: number): number?
	local index = Claw.touch(config, pit, shapes, x, z)
	if index then
		return index
	end
	local best: number?, least = nil, config.TouchRadius + config.Assist
	for i, prize in pit do
		local off = math.sqrt((prize.x - x) ^ 2 + (prize.z - z) ^ 2) - shapes[i].radius
		if off < least then
			best, least = i, off
		end
	end
	return best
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

-- how far the claw has to be let down to touch a toy of this height without hitting the floor
function Claw.reach(config: any, height: number): number
	local toToy = config.Hub - config.PalmBelow - (config.Floor + height)
	local toFloor = config.Hub - config.TipBelow - config.Floor - 0.05
	return math.min(toToy, toFloor)
end

function Claw.aim(economy: any, distance: number, level: number): string
	local grow = economy.Upgrades.claw.reach[level + 1]
	if distance <= economy.Qte.aimPerfect * grow then
		return "Perfect"
	elseif distance <= economy.Qte.aimGood * grow then
		return "Good"
	end
	return "Miss"
end

return Claw
