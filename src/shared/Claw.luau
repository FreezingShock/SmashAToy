--!strict
-- Pure claw machine rules, shared so the client can react at once with the same answer the
-- server will give. Positions are studs from the machine's centre.
local Traits = require(script.Parent.Traits)

local Claw = {}

export type Prize = { id: string, x: number, z: number, yaw: number, trait: string?, size: string? }
export type Shape = { radius: number, height: number, scale: number }

-- how big a prize stands in the pit
function Claw.shape(config: any, toy: any, sizeId: string?): Shape
	local g = toy.grid
	local size = Traits.size(sizeId)
	local plain = config.ToySize / math.max(g[1], g[2], g[3])
	local scale = Traits.scale(g, plain, if size then size.shelf else 1, config.ToyMax, config.ToyMax)
	return { radius = math.max(g[1], g[3]) * scale / 2, height = g[2] * scale, scale = scale }
end

-- Which toy goes on an empty spot: one that is missing from the pit if there is any, so every
-- toy of the rarity can always be seen and won, otherwise any of them with equal odds.
local function choose(pit: { Prize }, pool: { string }, random: (number) -> number): string
	local present: { [string]: boolean } = {}
	for _, prize in pit do
		present[prize.id] = true
	end
	local missing = {}
	for _, id in pool do
		if not present[id] then
			table.insert(missing, id)
		end
	end
	local from = if #missing > 0 then missing else pool
	return from[random(#from)]
end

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

-- a full pit, one toy per spot, in a random order
function Claw.stock(config: any, pool: { string }, random: (number) -> number, luck: Traits.Luck?): { Prize }
	local pit: { Prize } = {}
	for _ = 1, #config.Cells do
		table.insert(pit, { id = choose(pit, pool, random), x = 0, z = 0, yaw = 0 })
	end
	for i = #pit, 2, -1 do
		local j = random(i)
		pit[i], pit[j] = pit[j], pit[i]
	end
	for i, prize in pit do
		pit[i] = Claw.place(config, i, prize.id, random, luck)
	end
	return pit
end

local function replace(config: any, pit: { Prize }, index: number, pool: { string }, random: (number) -> number, luck: Traits.Luck?)
	local rest = table.clone(pit)
	table.remove(rest, index)
	pit[index] = Claw.place(config, index, choose(rest, pool, random), random, luck)
end

-- Puts a new toy where toy `index` was won, and swaps `fresh` plain toys for new ones so there is
-- always something new to spot. A toy with a trait or size stays until it is won.
function Claw.refill(config: any, pit: { Prize }, index: number, pool: { string }, random: (number) -> number, fresh: number, luck: Traits.Luck?)
	replace(config, pit, index, pool, random, luck)
	for _ = 1, fresh do
		local plain = {}
		for i, prize in pit do
			if i ~= index and not prize.trait and not prize.size then
				table.insert(plain, i)
			end
		end
		if #plain > 0 then
			replace(config, pit, plain[random(#plain)], pool, random, luck)
		end
	end
end

-- the same toys on different spots, so no two plays look alike. Toy i still stands on spot i.
function Claw.shuffle(pit: { Prize }, random: (number) -> number)
	for i = #pit, 2, -1 do
		local j = random(i)
		if i ~= j then
			local a, b = table.clone(pit[i]), table.clone(pit[j])
			a.x, a.z, a.yaw, b.x, b.z, b.yaw = b.x, b.z, b.yaw, a.x, a.z, a.yaw
			pit[i], pit[j] = b, a
		end
	end
end

function Claw.limit(config: any, x: number, z: number): (number, number)
	return math.clamp(x, -config.Range.x, config.Range.x), math.clamp(z, -config.Range.z, config.Range.z)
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
	local windows = economy.Upgrades.claw.perfectWindow
	local grow = windows[level + 1] / windows[1]
	if distance <= economy.Qte.aimPerfect * grow then
		return "Perfect"
	elseif distance <= economy.Qte.aimGood * grow then
		return "Good"
	end
	return "Miss"
end

-- when each squeeze should land, for a claw let go at `start`
function Claw.targets(config: any, start: number, count: number): { number }
	local out = {}
	for i = 1, count do
		out[i] = start + config.DropTime + config.FirstSqueeze + (i - 1) * config.SqueezeGap
	end
	return out
end

return Claw
