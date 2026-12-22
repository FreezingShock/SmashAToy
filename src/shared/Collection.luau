--!strict
-- The toy collection cabinet in a room: where each toy stands and what a find on it pays. Pure, so
-- the server (which builds the shelves) and the client (which stands the toys on them) agree.
local Economy = require(script.Parent.Economy)
local Traits = require(script.Parent.Traits)

local Collection = {}

Collection.ACROSS = 11 -- slots in the widest shelf
Collection.PITCH = 4.3 -- studs from one slot to the next
Collection.BASE = 1.5 -- y of the bottom shelf's top
Collection.RISE = 3.55 -- from one shelf to the next
Collection.STEP = 0.55 -- each shelf sits this much further back than the one under it
Collection.DEPTH = 2.6 -- of a shelf
Collection.FRONT = 1.1 -- z of the bottom shelf's middle, in the cabinet's frame (front is +Z)

export type Group = { tier: number, first: number, count: number } -- slots of one rarity on a shelf
export type Shelf = { groups: { Group }, count: number }

-- Shelves from the bottom up: one rarity each, except that the few rarest share one. `counts[tier]`
-- is how many toys that rarity has. `first` counts slots along the shelf from 1.
function Collection.shelves(counts: { number }): { Shelf }
	local shelves: { Shelf } = {}
	for tier, total in counts do
		local left = total
		while left > 0 do
			local shelf = shelves[#shelves]
			if not shelf or shelf.count + left > Collection.ACROSS then
				shelf = { groups = {}, count = 0 }
				table.insert(shelves, shelf)
			end
			local take = math.min(left, Collection.ACROSS - shelf.count)
			table.insert(shelf.groups, { tier = tier, first = shelf.count + 1, count = take })
			shelf.count += take
			left -= take
		end
	end
	return shelves
end

-- where slot `i` of a shelf holding `count` stands: x along the shelf, y of its top, z of its middle
function Collection.slot(row: number, i: number, count: number): (number, number, number)
	return (i - (count + 1) / 2) * Collection.PITCH,
		Collection.BASE + (row - 1) * Collection.RISE,
		Collection.FRONT - (row - 1) * Collection.STEP
end

-- the coins a whole toy of this rarity pays in parts, with its trait and size, before any bonus
function Collection.value(tier: number, trait: string?, size: string?): number
	return math.floor(Economy.ToyTiers[tier].value * Economy.Worth * Traits.value(trait, size) + 0.5)
end

return Collection
