-- The parts bags. Bags.List are the 17 bought with coins, smallest first: bag number n is level n-1 of the bag
-- upgrade, so prices and sizes stay in Economy.luau. Every bag bought is kept and can be worn again. New ones go at
-- the end: a save holds the number. Bags.Special come with something else; their numbers start at 101, so the list
-- can grow. What each looks like is in Models/Packs/<id>.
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
	from: string?, -- special ones: "vip", "member" or "pass"
	pass: string?, -- the shop's pass that brings it
	endless: boolean?, -- never fills up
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
	{ id = "arcade", name = "Pocket Arcade", about = "Insert parts to continue", reach = 10,
		color = { 58, 48, 140 }, trim = { 255, 92, 190 } },
	{ id = "dragon", name = "Dragon Hoard", about = "It is not stealing if a dragon does it", reach = 10.5,
		color = { 214, 38, 62 }, trim = { 255, 168, 64 } },
	{ id = "geode", name = "Crystal Geode", about = "Dull outside, dazzling inside", reach = 11,
		color = { 178, 110, 255 }, trim = { 96, 240, 255 } },
	{ id = "robot", name = "Robo Hauler", about = "Carries everything and never complains", reach = 11.5,
		color = { 214, 224, 240 }, trim = { 255, 146, 44 } },
	{ id = "reactor", name = "Core Reactor", about = "Warm on cold days. Best not to ask why.", reach = 12,
		color = { 120, 230, 70 }, trim = { 62, 70, 104 } },
	{ id = "starforge", name = "Star Forge", about = "A small sun, made to measure", reach = 17,
		color = { 255, 190, 40 }, trim = { 96, 50, 200 } },
}

local SPECIAL = {
	{ id = "vip", name = "Velvet Vault", about = "A quarter bigger than your best bag, always", reach = 14, from = "vip", pass = "vip",
		color = { 150, 50, 220 }, trim = { 255, 200, 48 } },
	{ id = "prism", name = "Prism Pack", about = "Always 15% bigger than your best bag", reach = 14, from = "member",
		color = { 120, 220, 255 }, trim = { 255, 130, 230 } },
	{ id = "blackhole", name = "Infinite Black Hole", about = "It never fills up. Nobody has found the bottom.", reach = 20, from = "pass",
		pass = "unlimited_bag", endless = true, color = { 120, 50, 230 }, trim = { 255, 70, 200 } },
}

Bags.List = {} :: { Bag }
for i, entry in LIST do
	local bag = table.clone(entry) :: any
	bag.index = i
	bag.capacity = Economy.Upgrades.bag.capacity[i]
	bag.cost = if i == 1 then 0 else Economy.Upgrades.bag.cost[i - 1]
	Bags.List[i] = bag
end

Bags.FirstSpecial = 101
Bags.Special = {} :: { Bag }
Bags.All = table.clone(Bags.List)
for i, entry in SPECIAL do
	local bag = table.clone(entry) :: any
	bag.index = Bags.FirstSpecial + i - 1
	bag.cost = 0
	bag.capacity = Economy.SpecialBags.endless -- the others follow the best bag bought: Rules.bagRoom
	Bags.Special[i] = bag
	table.insert(Bags.All, bag)
end

-- the bag with a number, of either kind
function Bags.get(index: number): Bag
	return Bags.List[index] or Bags.Special[index - Bags.FirstSpecial + 1]
end

return Bags
