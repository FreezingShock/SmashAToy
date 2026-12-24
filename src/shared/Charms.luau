--!strict
-- Charms: 28 little figures, four to a rarity, that turn up in the Cores of toys the player won.
-- Pure data and rules: what each is, the power it gives for good, and what a Core may hold. A full row
-- doubles its four powers. Their shapes are CharmModels.json, made by art/source/charms.py; drawn by
-- src/client/CharmArt.luau. Odds and coins: Economy.Charms. Ids are saved with the player (`charms`),
-- so never rename one.

local Models = require(script.Parent.CharmModels) :: any

local Charms = {}

Charms.WIDTH, Charms.HEIGHT, Charms.DEPTH = 14, 16, 12 -- voxels
Charms.Full = 2 -- times the powers of a full row

export type Charm = { id: string, name: string, rarity: string, perk: string, amount: number, line: string }
export type Row = { rarity: string, name: string, charms: { Charm } }
-- voxels from the left, the floor and the front (-Z)
export type Box = { x: number, y: number, z: number, w: number, h: number, d: number, color: { number }, neon: boolean }

-- What a power is called and looks like. The game reads them all through Prestige.perk, on top of what
-- the rebirth tree gives, so a perk here has to be one of the tree's.
export type Power = { label: string, icon: string, hue: string, line: string, seconds: boolean? }
Charms.Powers = {
	sales = { label = "Coins", icon = "coin", hue = "yellow", line = "more coins from every sale" },
	damage = { label = "Damage", icon = "power", hue = "red", line = "more damage with every weapon" },
	bag = { label = "Bag space", icon = "bag", hue = "violet", line = "more room in every bag" },
	reach = { label = "Pickup reach", icon = "magnet", hue = "cyan", line = "further pickup reach" },
	traits = { label = "Trait luck", icon = "luck", hue = "lime", line = "better odds of a trait" },
	sizes = { label = "Size luck", icon = "size_huge", hue = "lime", line = "better odds of a special size" },
	secondToy = { label = "Second toy", icon = "toys", hue = "pink", line = "chance to win a second toy" },
	crew = { label = "Worker speed", icon = "gear", hue = "orange", line = "faster workers" },
	frenzyFill = { label = "Frenzy fill", icon = "skill", hue = "pink", line = "faster Frenzy meter" },
	frenzyTime = { label = "Frenzy time", icon = "timer", hue = "cyan", line = "longer Frenzy", seconds = true },
	frenzyValue = { label = "Frenzy parts", icon = "shiny", hue = "yellow", line = "more for parts broken in a Frenzy" },
	gold = { label = "Gold arrows", icon = "gold_up", hue = "yellow", line = "more from gold arrows" },
	ticketTime = { label = "Free tickets", icon = "ticket", hue = "pink", line = "faster free tickets" },
	ticketKeep = { label = "Ticket back", icon = "ticket_gold", hue = "yellow", line = "chance to get a ticket back" },
	recharge = { label = "Recharge", icon = "speed", hue = "cyan", line = "quicker recharge on charged weapons" },
	core = { label = "Core value", icon = "core", hue = "violet", line = "more for every Core" },
	bigHit = { label = "Double hit", icon = "double", hue = "red", line = "chance for a double hit" },
} :: { [string]: Power }

local function row(rarity: string, name: string, list: { { any } }): Row
	local charms = {}
	for i, entry in list do
		charms[i] = { id = entry[1], name = entry[2], rarity = rarity, perk = entry[3], amount = entry[4], line = entry[5] }
	end
	return { rarity = rarity, name = name, charms = charms }
end

-- Common to Divine
Charms.Rows = {
	row("Common", "Pocket Finds", {
		{ "lost_button", "Lost Button", "bag", 0.03, "Ran off a coat years ago and never looked back." },
		{ "lucky_die", "Lucky Die", "traits", 0.03, "Has only ever rolled sixes. Please do not ask how." },
		{ "marble", "Marble", "reach", 0.04, "There is a whole galaxy in there, and it rolls." },
		{ "spare_key", "Spare Key", "sales", 0.01, "Fits a door nobody has found yet." },
	}),
	row("Uncommon", "Snack Bar", {
		{ "cherry_pair", "Cherry Pair", "secondToy", 0.01, "Never seen apart. They bring a friend, too." },
		{ "pizza_slice", "Pizza Slice", "crew", 0.03, "Workers move faster when lunch is watching." },
		{ "popcorn_tub", "Popcorn Tub", "bag", 0.05, "Always full, however much you take." },
		{ "fizz_cup", "Fizz Cup", "frenzyFill", 0.04, "Shaken once in 1987. Still fizzing." },
	}),
	row("Rare", "Arcade Bits", {
		{ "joystick", "Joystick", "gold", 0.05, "Knows every combo and will not stop telling you." },
		{ "prize_token", "Prize Token", "sales", 0.02, "Worth one prize. It thinks it is the prize." },
		{ "tiny_cabinet", "Tiny Cabinet", "ticketTime", 0.05, "Plays itself at night and keeps the tickets." },
		{ "headphones", "Headphones", "frenzyTime", 0.5, "The song always lasts a little longer in here." },
	}),
	row("Epic", "Workshop", {
		{ "mini_mallet", "Mini Mallet", "damage", 0.04, "Rang the bell so hard it became a legend." },
		{ "magnet", "Magnet", "reach", 0.1, "Very attractive. Its words." },
		{ "boom_ball", "Boom Ball", "frenzyValue", 0.06, "Friendly until somebody finds the matches." },
		{ "zap_bolt", "Zap Bolt", "recharge", 0.03, "Struck the same place twice, on purpose." },
	}),
	row("Legendary", "Treasure", {
		{ "tiny_crown", "Tiny Crown", "sales", 0.04, "For very small kings and very big egos." },
		{ "gem_ring", "Gem Ring", "core", 0.06, "The gem is bigger than the ring. That is the point." },
		{ "trophy", "Trophy", "ticketKeep", 0.03, "First place in a contest it held for itself." },
		{ "star_blade", "Star Blade", "damage", 0.06, "The stone would like it to stay, thank you." },
	}),
	row("Mythic", "Spell Shelf", {
		{ "love_potion", "Love Potion", "crew", 0.08, "One sniff and everybody loves their job." },
		{ "glow_shroom", "Glow Shroom", "sizes", 0.08, "Eat one side to grow. Nobody knows which." },
		{ "crystal_ball", "Crystal Ball", "traits", 0.08, "It sees something shiny in your future." },
		{ "moon_wand", "Moon Wand", "bigHit", 0.02, "Swing it at midnight. Or whenever, really." },
	}),
	row("Divine", "Sky Box", {
		{ "wish_star", "Wish Star", "secondToy", 0.03, "You already know what to do." },
		{ "ring_planet", "Ring Planet", "bag", 0.15, "Room for everything, and a moon." },
		{ "pocket_rocket", "Pocket Rocket", "damage", 0.1, "Three, two, one, everything breaks." },
		{ "halo_cloud", "Halo Cloud", "sales", 0.08, "Rains gold, but only on nice people." },
	}),
} :: { Row }

local byId: { [string]: Charm } = {}
local byPerk: { [string]: { Charm } } = {}
local rowOf: { [string]: Row } = {}
Charms.Total = 0
for _, info in Charms.Rows do
	rowOf[info.rarity] = info
	for _, charm in info.charms do
		byId[charm.id] = charm
		byPerk[charm.perk] = byPerk[charm.perk] or {}
		table.insert(byPerk[charm.perk], charm)
		Charms.Total += 1
	end
end

function Charms.get(id: string): Charm?
	return byId[id]
end

function Charms.row(rarity: string): Row?
	return rowOf[rarity]
end

-- how many of a row the player has; of all of them without a rarity
function Charms.count(have: { [string]: boolean }, rarity: string?): number
	local found = 0
	for id, charm in byId do
		if have[id] == true and (not rarity or charm.rarity == rarity) then
			found += 1
		end
	end
	return found
end

-- The charm a Core of this rarity holds: always one the player misses, so a full row holds none.
-- `roll` says whether there is one and `pick` which, both 0 to 1.
function Charms.roll(have: { [string]: boolean }, rarity: string, chance: number, roll: number, pick: number): Charm?
	local info = rowOf[rarity]
	if not info or roll >= chance then
		return nil
	end
	local missing = {}
	for _, charm in info.charms do
		if have[charm.id] ~= true then
			table.insert(missing, charm)
		end
	end
	return missing[math.min(math.floor(pick * #missing) + 1, #missing)]
end

-- whether the player has all of a rarity's row
function Charms.full(have: { [string]: boolean }, rarity: string): boolean
	local info = rowOf[rarity]
	return info ~= nil and Charms.count(have, rarity) == #info.charms
end

-- what one charm gives this player: twice its amount once its row is full, 0 while it is missing
function Charms.gives(have: { [string]: boolean }, charm: Charm): number
	if have[charm.id] ~= true then
		return 0
	end
	return charm.amount * (if Charms.full(have, charm.rarity) then Charms.Full else 1)
end

-- What all the charms a player has add to one perk. `have` may be missing: other players' states leave it out.
function Charms.perk(have: { [string]: boolean }?, perk: string): number
	local total = 0
	if have and byPerk[perk] then
		for _, charm in byPerk[perk] do
			total += Charms.gives(have, charm)
		end
	end
	return total
end

-- an amount as the screens write it: "+4%" or "+0.5s"
function Charms.says(perk: string, amount: number): string
	if Charms.Powers[perk].seconds then
		return `+{math.round(amount * 10) / 10}s`
	end
	return `+{math.round(amount * 1000) / 10}%`
end

local made: { [string]: { Box } } = {}

-- A charm's shape as few boxes as it takes, or with `flat` only its outline, all in one color.
function Charms.boxes(id: string, flat: boolean?): { Box }
	local key = if flat then id .. " flat" else id
	if not made[key] then
		local model = Models[id]
		local out: { Box } = {}
		for i, box in if flat then model.shape else model.boxes do
			local color = if flat then { 0, 0, 0 } else model.palette[box[7]]
			out[i] = { x = box[1], y = box[2], z = box[3], w = box[4], h = box[5], d = box[6], color = color, neon = color[4] == 1 }
		end
		made[key] = out
	end
	return made[key]
end

return Charms
