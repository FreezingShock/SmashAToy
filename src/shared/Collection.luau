--!strict
-- The toy collection cabinet in a room: where each toy stands and what a find on it pays. Pure, so
-- the server (which builds the shelves) and the client (which stands the toys on them) agree.
local Economy = require(script.Parent.Economy)
local Traits = require(script.Parent.Traits)

local Collection = {}

Collection.ACROSS = 11 -- most toys on a shelf
Collection.ROWS = 5 -- most shelves on a page
Collection.WIDTH = 47.3 -- studs of shelf the toys share
Collection.PITCH_MAX = 7 -- the furthest apart a short shelf spreads them
Collection.BASE = 2.6 -- y of the bottom shelf's top; the page bar is on the plinth under it
Collection.HEIGHT = 16.6 -- from there to the cornice, shared between the page's shelves
Collection.RISE_MAX = 5.6 -- so a page of two shelves does not leave them floating apart
Collection.SIDE_MAX = 4.5 -- studs, the longest side of a plain toy however roomy the page
Collection.STEP = 0.55 -- each shelf sits this much further back than the one under it
Collection.DEPTH = 2.6 -- of a shelf
Collection.FRONT = 1.1 -- z of the bottom shelf's middle, in the cabinet's frame (front is +Z)
Collection.RARE = 5 -- the tier that starts a page of its own: Legendary and up have their own wall
Collection.BEYOND = #Economy.ToyTiers + 1 -- and so do the rarities past Divine, after those

export type Shelf = { tier: number, first: number, count: number } -- `first` is the toy's place in its rarity
export type Page = { Shelf }

-- The cabinet's pages, shelves from the bottom up. A shelf holds one rarity; a rarity with more toys
-- than fit on one takes several, spread evenly, and stays on one page if a page can hold it. However
-- many toys there are, there are enough pages. `counts[tier]` is how many toys that rarity has.
function Collection.pages(counts: { number }): { Page }
	local pages: { Page } = {}
	local page: Page? = nil
	for tier, total in counts do
		if total == 0 then
			continue
		end
		local rows = math.ceil(total / Collection.ACROSS)
		local first = 1
		for row = 1, rows do
			local rowsLeft = rows - row + 1
			-- start a page where the rare wall begins, when this one is full, or to keep a rarity together
			local together = row == 1 and page ~= nil and rows <= Collection.ROWS and #page + rows > Collection.ROWS
			local rare = row == 1 and page ~= nil and ((tier >= Collection.RARE and page[1].tier < Collection.RARE)
				or (tier >= Collection.BEYOND and page[1].tier < Collection.BEYOND))
			if not page or #page >= Collection.ROWS or together or rare then
				page = {}
				table.insert(pages, page :: Page)
			end
			local take = math.ceil((total - first + 1) / rowsLeft)
			table.insert(page :: Page, { tier = tier, first = first, count = take })
			first += take
		end
	end
	return pages
end

-- from one shelf to the next on a page of `rows`
function Collection.rise(rows: number): number
	return math.min(Collection.RISE_MAX, Collection.HEIGHT / rows)
end

-- from one toy to the next on a shelf of `count`
function Collection.pitch(count: number): number
	return math.min(Collection.PITCH_MAX, Collection.WIDTH / count)
end

-- the longest side of a plain toy there: bigger on a page with room to spare
function Collection.side(rows: number, count: number): number
	return math.min(Collection.SIDE_MAX, Collection.rise(rows) - 1.15, Collection.pitch(count) - 0.9)
end

-- where toy `i` of a shelf holding `count` stands on a page of `rows`: x along the shelf, y of its
-- top, z of its middle
function Collection.slot(row: number, rows: number, i: number, count: number): (number, number, number)
	return (i - (count + 1) / 2) * Collection.pitch(count),
		Collection.BASE + (row - 1) * Collection.rise(rows),
		Collection.FRONT - (row - 1) * Collection.STEP
end

-- the coins a whole toy of this rarity pays in parts, with its trait and size, before any bonus
function Collection.value(tier: number, trait: string?, size: string?): number
	return math.floor(Economy.toy(tier).value * Economy.Worth * Traits.value(trait, size) + 0.5)
end

return Collection
