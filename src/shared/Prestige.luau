--!strict
-- Rebirth: what it asks for, what it pays, and the tree of upgrades its Stars buy. Pure numbers and
-- names; Rules.rebirth does the reset. How it all works: docs/areas/rebirth.md
--
-- `data` below is the save or the client's copy of the state: both have rebirths, run, stars and tree.

local Charms = require(script.Parent.Charms)

local Prestige = {}

-- rebirthing ------------------------------------------------------------------------------------

Prestige.Tier = 7 -- the machine a run has to reach: Divine
-- coins to earn in one run, for the first rebirth on; after the last, each asks `Growth` times more
Prestige.Goals = { 1000e6, 1100e6, 1500e6, 2100e6, 2800e6, 3600e6 }
Prestige.Growth = 1.2
Prestige.SaleBonus = 0.25 -- on every sale, for each rebirth; added up, never multiplied together

-- coins this run has to earn before the next rebirth
function Prestige.goal(rebirths: number): number
	local goals = Prestige.Goals
	local listed = goals[rebirths + 1]
	if listed then
		return listed
	end
	-- to three figures, so a sign can show it
	local raw = goals[#goals] * Prestige.Growth ^ (rebirths + 1 - #goals)
	local step = 10 ^ (math.floor(math.log10(raw)) - 2)
	return math.floor(raw / step + 0.5) * step
end

-- The Stars a rebirth pays now. Staying to earn up to twice the goal pays up to half as many again.
function Prestige.reward(rebirths: number, run: number): number
	local base = 3 + 2 * rebirths
	local over = math.clamp(run / Prestige.goal(rebirths) - 1, 0, 1)
	return base + math.floor(base / 2 * over + 1e-6)
end

-- whether a rebirth can happen now, and if not, what is missing: the machine or the coins
function Prestige.ready(data: any): (boolean, string?)
	if data.tier < Prestige.Tier then
		return false, "machine"
	elseif data.run < Prestige.goal(data.rebirths) then
		return false, "coins"
	end
	return true, nil
end

-- the tree --------------------------------------------------------------------------------------

-- One upgrade. `from` is what has to be owned first (all of them); `x` and `y` place it in the sky,
-- in columns and rows from the middle; `perk` and `amount` are what the game reads.
export type Node = {
	id: string,
	name: string,
	line: string, -- what it does, for the card
	icon: string,
	arm: string, -- its color: "core", "smash" or "fortune"
	cost: number,
	x: number,
	y: number,
	from: { string },
	perk: string,
	amount: number,
	big: boolean?, -- the first one and the two at the ends
}

Prestige.Arms = {
	core = { face = "yellow", color = Color3.fromRGB(255, 226, 138) },
	smash = { face = "pink", color = Color3.fromRGB(255, 94, 214) },
	fortune = { face = "cyan", color = Color3.fromRGB(84, 214, 255) },
}

-- Every node does something no other one does. To add one: a row here, its perk where the game uses it
-- (grep for `Prestige.perk(`), and a check in tests/rebirth.luau, which fails for a perk nobody reads.
Prestige.Tree = {
	{ id = "big_bang", name = "Big Bang", line = "+50% coins from every sale", icon = "star", arm = "core", cost = 1, x = 0, y = 0, from = {}, perk = "sales", amount = 0.5, big = true },

	-- smashing, to the left
	{ id = "meteor_arm", name = "Meteor Arm", line = "All weapons hit 50% harder", icon = "power", arm = "smash", cost = 2, x = -1.15, y = 0.15, from = { "big_bang" }, perk = "damage", amount = 0.5 },
	{ id = "supernova", name = "Supernova", line = "The Frenzy meter fills 40% faster", icon = "skill", arm = "smash", cost = 3, x = -2.05, y = 1.55, from = { "meteor_arm" }, perk = "frenzyFill", amount = 0.4 },
	{ id = "gravity_well", name = "Gravity Well", line = "Pick up parts from 60% further away", icon = "magnet", arm = "smash", cost = 3, x = -2.15, y = -1.4, from = { "meteor_arm" }, perk = "reach", amount = 0.6 },
	{ id = "long_burn", name = "Long Burn", line = "Every Frenzy lasts 4 seconds longer", icon = "timer", arm = "smash", cost = 5, x = -2.95, y = 2.7, from = { "supernova" }, perk = "frenzyTime", amount = 4 },
	{ id = "aftershock", name = "Aftershock", line = "+10% chance for any hit to land twice as hard", icon = "double", arm = "smash", cost = 5, x = -3.25, y = 0.95, from = { "supernova" }, perk = "bigHit", amount = 0.1 },
	{ id = "heavy_cores", name = "Heavy Cores", line = "Cores are worth 50% more", icon = "core", arm = "smash", cost = 5, x = -3.3, y = -0.75, from = { "gravity_well" }, perk = "core", amount = 0.5 },
	{ id = "pocket_space", name = "Pocket Space", line = "Every bag holds twice as much", icon = "bag", arm = "smash", cost = 5, x = -3.05, y = -2.6, from = { "gravity_well" }, perk = "bag", amount = 1 },
	{ id = "solar_flare", name = "Solar Flare", line = "Parts broken off in a Frenzy are worth 50% more", icon = "shiny", arm = "smash", cost = 8, x = -4.15, y = 2.95, from = { "long_burn" }, perk = "frenzyValue", amount = 0.5 },
	{ id = "light_speed", name = "Light Speed", line = "Charged weapons are ready again 25% sooner", icon = "speed", arm = "smash", cost = 8, x = -4.45, y = 1.2, from = { "aftershock" }, perk = "recharge", amount = 0.25 },
	{ id = "twin_core", name = "Twin Core", line = "1 in 5 Cores pays double", icon = "gem", arm = "smash", cost = 8, x = -4.4, y = -0.95, from = { "heavy_cores" }, perk = "twinCore", amount = 0.2 },
	{ id = "event_horizon", name = "Event Horizon", line = "Parts left on your pad for 5 seconds fly into the bag", icon = "blackhole", arm = "smash", cost = 8, x = -4.2, y = -2.85, from = { "pocket_space" }, perk = "autoCollect", amount = 5 },
	{ id = "cosmic_overload", name = "Cosmic Overload", line = "Your first hit on every toy is 10 times as strong", icon = "rocket", arm = "smash", cost = 15, x = -5.45, y = 0.1, from = { "light_speed", "twin_core" }, perk = "firstHit", amount = 10, big = true },

	-- toys and money, to the right
	{ id = "lucky_star", name = "Lucky Star", line = "Traits show up 50% more often", icon = "luck", arm = "fortune", cost = 2, x = 1.15, y = -0.15, from = { "big_bang" }, perk = "traits", amount = 0.5 },
	{ id = "second_orbit", name = "Second Orbit", line = "A toy you did not pick pays 10% more when the light lands on it", icon = "claw", arm = "fortune", cost = 3, x = 2.15, y = 1.4, from = { "lucky_star" }, perk = "forgive", amount = 1 },
	{ id = "ticket_comet", name = "Ticket Comet", line = "Free tickets arrive twice as fast", icon = "ticket", arm = "fortune", cost = 3, x = 2.05, y = -1.55, from = { "lucky_star" }, perk = "ticketTime", amount = 1 },
	{ id = "double_grab", name = "Double Grab", line = "1 in 10 wins brings a second toy", icon = "toys", arm = "fortune", cost = 5, x = 3.05, y = 2.6, from = { "second_orbit" }, perk = "secondToy", amount = 0.1 },
	{ id = "giant_growth", name = "Giant Growth", line = "Special sizes show up 50% more often", icon = "size_huge", arm = "fortune", cost = 5, x = 3.3, y = 0.75, from = { "second_orbit" }, perk = "sizes", amount = 0.5 },
	{ id = "head_start", name = "Head Start", line = "Every new run starts with the Uncommon machine", icon = "unlock", arm = "fortune", cost = 5, x = 3.25, y = -0.95, from = { "ticket_comet" }, perk = "startTier", amount = 1 },
	{ id = "lucky_ticket", name = "Lucky Ticket", line = "1 in 4 tickets is handed straight back", icon = "ticket_gold", arm = "fortune", cost = 5, x = 2.95, y = -2.7, from = { "ticket_comet" }, perk = "ticketKeep", amount = 0.25 },
	{ id = "golden_hour", name = "Golden Hour", line = "Gold dice pay twice as much", icon = "gold_up", arm = "fortune", cost = 8, x = 4.2, y = 2.85, from = { "double_grab" }, perk = "gold", amount = 1 },
	{ id = "comet_crew", name = "Comet Crew", line = "Workers work 30% faster", icon = "gear", arm = "fortune", cost = 8, x = 4.4, y = 0.95, from = { "giant_growth" }, perk = "crew", amount = 0.3 },
	{ id = "old_contracts", name = "Old Contracts", line = "Claw machine upgrades cost 15% less", icon = "blueprint", arm = "fortune", cost = 8, x = 4.45, y = -1.2, from = { "head_start" }, perk = "clawCost", amount = 0.15 },
	{ id = "muscle_memory", name = "Muscle Memory", line = "Weapons keep half their levels when you rebirth", icon = "fists", arm = "fortune", cost = 8, x = 4.15, y = -2.95, from = { "lucky_ticket" }, perk = "keepWeapons", amount = 0.5 },
	{ id = "wish", name = "Make a Wish", line = "Every 10th toy you win is sure to have a trait", icon = "trait_galaxy", arm = "fortune", cost = 15, x = 5.45, y = -0.1, from = { "comet_crew", "old_contracts" }, perk = "wish", amount = 10, big = true },
} :: { Node }

local byId: { [string]: Node } = {}
local byPerk: { [string]: Node } = {}
for _, node in Prestige.Tree do
	byId[node.id] = node
	byPerk[node.perk] = node
end

function Prestige.get(id: string?): Node?
	return if id then byId[id] else nil
end

function Prestige.owns(data: any, id: string): boolean
	return data.tree[id] == true
end

-- the amount of an upgrade the player owns, or 0, with what their charms add to it
function Prestige.perk(data: any, perk: string): number
	local node = byPerk[perk]
	local tree = data.tree
	return (if node and tree and tree[node.id] then node.amount else 0) + Charms.perk(data.charms, perk)
end

-- "owned", "open" (its turn has come; the Stars may still be missing) or "locked"
function Prestige.stateOf(data: any, node: Node): string
	if data.tree[node.id] then
		return "owned"
	end
	for _, id in node.from do
		if not data.tree[id] then
			return "locked"
		end
	end
	return "open"
end

-- Buys one upgrade with Stars, or changes nothing.
function Prestige.buy(data: any, id: any): boolean
	local node = if type(id) == "string" then byId[id] else nil
	if not node or Prestige.stateOf(data, node) ~= "open" or data.stars < node.cost then
		return false
	end
	data.stars -= node.cost
	data.tree[node.id] = true
	return true
end

-- the cheapest upgrade the Stars reach, for a hint that there is something to buy
function Prestige.nextUp(data: any): Node?
	local best: Node? = nil
	for _, node in Prestige.Tree do
		if node.cost <= data.stars and (not best or node.cost < best.cost) and Prestige.stateOf(data, node) == "open" then
			best = node
		end
	end
	return best
end

-- what sales are multiplied by for rebirthing: the bonus of each rebirth, and Big Bang
function Prestige.sales(data: any): number
	return 1 + Prestige.SaleBonus * (data.rebirths or 0) + Prestige.perk(data, "sales")
end

return Prestige
