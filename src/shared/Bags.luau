-- The parts bags, smallest first. Bag number n is bought as level n-1 of the bag upgrade, so
-- prices and sizes stay in Economy.luau. Every bag bought is kept and can be worn again.
--   reach  how close a loose part must be to jump into the bag, in studs
--   color, trim  the pack on the player's back and its picture in the menus
-- The magnet bags reach much further than the bigger bag that follows them, so there is a
-- reason to swap back.

local Economy = require(script.Parent.Economy)

local Bags = {}

export type Bag = {
	index: number,
	id: string,
	name: string,
	about: string,
	reach: number,
	color: { number },
	trim: { number },
	capacity: number,
	cost: number,
}

local LIST = {
	{ id = "sack", name = "Paper Sack", about = "It holds things. Mostly.", reach = 6,
		color = { 196, 152, 96 }, trim = { 140, 104, 62 } },
	{ id = "lunchbox", name = "Lunchbox", about = "Snacks out, parts in", reach = 6.5,
		color = { 235, 72, 82 }, trim = { 255, 205, 60 } },
	{ id = "schoolbag", name = "School Pack", about = "Room for homework you will not do", reach = 7,
		color = { 60, 130, 246 }, trim = { 255, 205, 60 } },
	{ id = "magnet", name = "Magnet Satchel", about = "Loose parts leap in from far off", reach = 11,
		color = { 226, 58, 70 }, trim = { 214, 222, 235 } },
	{ id = "toolbox", name = "Toolbox Tote", about = "Clanks with every step", reach = 7.5,
		color = { 255, 150, 40 }, trim = { 70, 74, 92 } },
	{ id = "duffel", name = "Big Duffel", about = "Stretchy, roomy, a bit lumpy", reach = 8,
		color = { 70, 190, 120 }, trim = { 30, 70, 60 } },
	{ id = "vacuum", name = "Vacuum Pack", about = "Slurps up parts all around you", reach = 13,
		color = { 150, 92, 240 }, trim = { 90, 235, 255 } },
	{ id = "camper", name = "Camper Pack", about = "Bring the whole pile home", reach = 8.5,
		color = { 46, 150, 140 }, trim = { 255, 120, 70 } },
	{ id = "chest", name = "Treasure Trunk", about = "Feels rich even when it is full of feet", reach = 9,
		color = { 150, 90, 50 }, trim = { 255, 196, 50 } },
	{ id = "jetpack", name = "Rocket Hauler", about = "Does not fly. Holds loads.", reach = 9.5,
		color = { 214, 222, 235 }, trim = { 255, 90, 60 } },
	{ id = "galaxy", name = "Galaxy Pack", about = "A tiny universe with a zip", reach = 15,
		color = { 52, 36, 110 }, trim = { 255, 85, 255 } },
}

Bags.List = {} :: { Bag }
for i, entry in LIST do
	local bag = table.clone(entry) :: any
	bag.index = i
	bag.capacity = Economy.Upgrades.bag.capacity[i]
	bag.cost = if i == 1 then 0 else Economy.Upgrades.bag.cost[i - 1]
	Bags.List[i] = bag
end

return Bags
