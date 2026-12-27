--!strict
-- Toy Drop, the peg board machine: a capsule bounces down eight rows of pegs into one of seven cups,
-- each with a toy on show. Pure rules, shared so the client can play a drop at once with the same
-- answer the server will give: the server sends every random number of a drop before it falls.
--
-- Places across the board are half cups: cup c (1 to 7) stands at column 2(c - 1), and every bounce
-- moves the capsule one column left or right. Row r (1 to 8) has pegs in every other column.
local Rules = require(script.Parent.Rules)
local Drift = require(script.Parent.Drift)
local Pool = require(script.Parent.Pool)
local Traits = require(script.Parent.Traits)

local Drop = {}

Drop.Cups = 7
Drop.Rows = 8
Drop.Edge = (Drop.Cups - 1) * 2 -- the last column; 0 and this one are the walls

export type Cup = { id: string, trait: string?, size: string?, star: boolean, rarity: number?, chance: number?, new: boolean?,
	-- once the dice have rolled: its trait came from them (it had `had`), the rarity it was before a rare roll, and by how many that raised it
	gift: boolean?, had: string?, was: number?, lifted: number? }
export type Card = Drift.Card
export type Lit = { [string]: boolean } -- gold pegs, by Drop.peg
export type Rolls = { cards: { Card }, bounces: { number }, grips: { number } }

-- the cups -----------------------------------------------------------------------------------------

-- the end cups are star cups: their toy always has a trait
function Drop.star(cup: number): boolean
	return cup == 1 or cup == Drop.Cups
end

local shares = 0
for _, trait in Traits.Always do
	shares += 1 / trait.oneIn
end

-- the chance of a trait in a star cup: the usual ones, scaled up until they fill 100%. A season's trait
-- is never one of them
function Drop.starChance(trait: Traits.Trait): number
	if trait.season then
		return 0
	end
	return 1 / trait.oneIn / shares
end

local function starTrait(roll: number): string
	for _, trait in Traits.Always do
		roll -= Drop.starChance(trait)
		if roll < 0 then
			return trait.id
		end
	end
	return Traits.Always[1].id
end

-- a toy for every cup, from the picks of the pool (Pool.picks). `random` returns 0 to 1, never 1.
-- `luck` is how many times more often the other cups have a trait
function Drop.fill(picks: { Pool.Pick }, random: () -> number, luck: number?): { Cup }
	local traitLuck = { trait = luck or 1, size = 1 }
	local cups: { Cup } = {}
	for cup = 1, Drop.Cups do
		local pick = picks[cup]
		local trait, size = Traits.roll(random, traitLuck)
		local star = Drop.star(cup)
		local share: number
		if star then
			trait = starTrait(random())
			share = Drop.starChance(Traits.get(trait) :: Traits.Trait)
		else
			share = Pool.traitShare(trait, traitLuck)
		end
		cups[cup] = { id = pick.id, trait = trait, size = size, star = star, rarity = pick.rarity, new = pick.new,
			chance = pick.share / 100 / pick.of * share * Pool.sizeShare(size) }
	end
	return cups
end

-- studs per voxel of a toy standing in a cup, and how tall that makes it
function Drop.size(config: any, toy: any, sizeId: string?): (number, number)
	local g, size = toy.grid, Traits.size(sizeId)
	local plain = config.ToySize / math.max(g[1], g[2], g[3])
	local scale = Traits.scale(g, plain, if size then size.shelf else 1, config.ToyWide, config.ToyTall)
	return scale, g[2] * scale
end

-- the pegs -----------------------------------------------------------------------------------------

function Drop.peg(row: number, column: number): string
	return `{row}_{column}`
end

-- whether a peg stands there. The walls do the bouncing in columns 0 and Edge.
function Drop.hasPeg(row: number, column: number): boolean
	return (row - 1) % 2 == column % 2 and column > 0 and column < Drop.Edge
end

-- `count` more gold pegs among those not lit yet, never in the first row, where the aim alone would hit them
function Drop.light(count: number, lit: Lit, random: () -> number): { string }
	local free = {}
	for row = 2, Drop.Rows do
		for column = 1, Drop.Edge - 1 do
			if Drop.hasPeg(row, column) and not lit[Drop.peg(row, column)] then
				table.insert(free, Drop.peg(row, column))
			end
		end
	end
	local out = {}
	for _ = 1, math.min(count, #free) do
		table.insert(out, table.remove(free, math.floor(random() * #free) + 1) :: string)
	end
	return out
end

-- the dice ------------------------------------------------------------------------------------------
-- The player's dice roll between the chute and the fall (Drift, deck "drop"); a rolled die is a card.

-- everything random about one drop after its dice, which learn here which pegs they light
function Drop.roll(economy: any, lit: Lit, cards: { Card }, random: () -> number): Rolls
	local all = table.clone(lit)
	for _, card in cards do
		if card.id == "pegs" then
			local pegs = Drop.light(economy.Drop.dicePegs, all, random)
			card.pegs = pegs
			for _, peg in pegs do
				all[peg] = true
			end
		end
	end
	local bounces, grips = {}, {}
	for row = 1, Drop.Rows do
		bounces[row], grips[row] = random(), random()
	end
	return { cards = cards, bounces = bounces, grips = grips }
end

-- which way a card leans the wind: -1, 0 or 1
function Drop.wind(card: Card): number
	return if card.id == "gust_left" then -1 elseif card.id == "gust_right" then 1 else 0
end

-- the cup that the toy of each cup goes to, or nil when a card moves none
function Drop.moves(card: Card): { number }?
	if card.id == "scramble" then
		return card.order
	elseif card.id ~= "shift" then
		return nil
	end
	local out = {}
	for cup = 1, Drop.Cups do
		out[cup] = (cup - 1 + (if card.way == "left" then -1 else 1)) % Drop.Cups + 1
	end
	return out
end

-- The board once its dice have hit: where the toys are, how hard the wind leans, which pegs are gold. What a
-- rare roll makes of the toys comes after this (Drift.turn).
function Drop.deal(economy: any, cups: { Cup }, lit: Lit, cards: { Card }): ({ Cup }, number, Lit)
	local lean, pegs = 0, table.clone(lit)
	for _, card in cards do
		lean += Drop.wind(card) * economy.Drop.gust
		local moves = Drop.moves(card)
		if moves then
			local after = {}
			for cup, to in moves do
				after[to] = cups[cup]
			end
			cups = after
		elseif card.id == "trait" then
			cups = Drift.gift(cups, card.trait :: string)
		end
		for _, peg in card.pegs or {} do
			pegs[peg] = true
		end
	end
	return cups, lean, pegs
end

-- the fall -----------------------------------------------------------------------------------------

-- the chance that a bounce goes right
function Drop.right(lean: number): number
	return math.clamp(0.5 + lean, 0.1, 0.9)
end

-- the column after a bounce; `way` is a nudge that worked
function Drop.step(column: number, lean: number, roll: number, way: number?): number
	if column <= 0 then
		return 1
	elseif column >= Drop.Edge then
		return Drop.Edge - 1
	end
	return column + (way or (if roll < Drop.right(lean) then 1 else -1))
end

-- How a nudge `early` seconds before a bounce went. A perfect one always works, a good one most times.
-- "Miss" is one that was used up for nothing.
function Drop.judge(economy: any, early: number, grip: number): string
	local rules = economy.Drop
	if early >= 0 and early <= rules.perfect then
		return "Perfect"
	elseif early >= 0 and early <= rules.good and grip < rules.goodChance then
		return "Good"
	end
	return "Miss"
end

-- pushes in one drop: the usual ones, and one for each die that says so, up to one a row
function Drop.pushes(economy: any, cards: { Card }): number
	return math.min(Drop.Rows, economy.Drop.nudges + Drift.count(cards, "nudge"))
end

-- the cup whose toy comes along on a Twin Grab: the next one
function Drop.beside(cup: number): number
	return if cup == Drop.Cups then cup - 1 else cup + 1
end

-- A nudge for every row, as sent by the client: 0 for none, otherwise how early it was, right positive
-- and left negative. Anything that is not such a list is no nudges. More than `most` are not counted.
function Drop.nudges(given: any, most: number): { number }
	local out, left = table.create(Drop.Rows, 0), most
	if type(given) == "table" then
		for row = 1, Drop.Rows do
			local early = given[row]
			if type(early) == "number" and early == early and early ~= 0 and math.abs(early) < 60 and left > 0 then
				out[row] = early
				left -= 1
			end
		end
	end
	return out
end

-- the way a nudge pushes the capsule, or nil
function Drop.push(economy: any, early: number, grip: number): number?
	if early == 0 or Drop.judge(economy, math.abs(early), grip) == "Miss" then
		return nil
	end
	return if early > 0 then 1 else -1
end

-- the column at every row, and last the one it lands in
function Drop.path(economy: any, start: number, lean: number, rolls: Rolls, nudges: { number }): { number }
	local column = start
	local out = { column }
	for row = 1, Drop.Rows do
		column = Drop.step(column, lean, rolls.bounces[row], Drop.push(economy, nudges[row], rolls.grips[row]))
		out[row + 1] = column
	end
	return out
end

function Drop.cupAt(column: number): number
	return column // 2 + 1
end

-- how many gold pegs a path bounced off
function Drop.touched(path: { number }, lit: Lit): number
	local count = 0
	for row = 1, Drop.Rows do
		count += if lit[Drop.peg(row, path[row])] then 1 else 0
	end
	return count
end

-- the exact chance of every cup for a capsule about to bounce in `column` of `row`, nudges aside
function Drop.odds(column: number, row: number, lean: number): { number }
	local at: { number } = table.create(Drop.Edge + 1, 0)
	at[column + 1] = 1
	local right = Drop.right(lean)
	for _ = row, Drop.Rows do
		local after = table.create(Drop.Edge + 1, 0)
		for i, share in at do
			local here = i - 1
			if share == 0 then
				continue
			elseif here == 0 then
				after[2] += share
			elseif here == Drop.Edge then
				after[Drop.Edge] += share
			else
				after[i + 1] += share * right
				after[i - 1] += share * (1 - right)
			end
		end
		at = after
	end
	local out = {}
	for cup = 1, Drop.Cups do
		out[cup] = at[(cup - 1) * 2 + 1]
	end
	return out
end

-- where the chute hangs `seconds` after it started: it sweeps from side to side, a little slower at the
-- ends. In columns, not rounded.
function Drop.chute(economy: any, seconds: number): number
	local first, last = economy.Drop.chute[1], economy.Drop.chute[2]
	return (first + last) / 2 - (last - first) / 2 * math.cos(seconds / economy.Drop.sweep * math.pi)
end

-- the hole a chute lets go over: the nearest one that is over a peg of the first row
function Drop.hole(economy: any, column: number): number
	local first, last = economy.Drop.chute[1], economy.Drop.chute[2]
	return math.clamp(math.floor((column - first) / 2 + 0.5) * 2 + first, first, last)
end

-- what the gold pegs make a toy worth
function Drop.gold(economy: any, touched: number): number
	return 1 + touched * economy.Drop.pegValue
end

function Drop.litPegs(economy: any, stage: number): number
	return economy.Drop.litPegs[math.clamp(stage, 1, #economy.Drop.litPegs)]
end

-- capsules ------------------------------------------------------------------------------------------

-- the player broke a toy apart; returns whether that made a capsule
function Drop.smashed(data: any, economy: any): boolean
	data.dropSmashed += 1
	if data.dropSmashed < economy.Drop.every then
		return false
	end
	data.dropSmashed = 0
	data.capsules = math.min(data.capsules + 1, economy.Drop.max)
	return true
end

-- the upgrade path -----------------------------------------------------------------------------------
-- The same path as the claw's (three stages, then the next rarity) with its own prices, and no further
-- than the claw machine has come. It is handed to the claw's own path rules in Rules.luau.

local ladders: { [number]: any } = {}

local function price(economy: any, cost: number): number
	return if cost == 0 then 0 else math.max(10, math.floor(cost * economy.Drop.priceShare / 5 + 0.5) * 5)
end

function Drop.economy(economy: any, clawTier: number): any
	if not ladders[clawTier] then
		local tiers = {}
		for tier = 1, clawTier do
			local info = economy.ToyTiers[tier]
			tiers[tier] = { rarity = info.rarity, unlockCost = price(economy, info.unlockCost),
				stageCost = { price(economy, info.stageCost[1]), price(economy, info.stageCost[2]) } }
		end
		ladders[clawTier] = { ToyTiers = tiers, StageValue = economy.StageValue }
	end
	return ladders[clawTier]
end

-- the drop machine's place on its path, in the words the claw's rules use
function Drop.view(data: any): any
	return { tier = data.dropTier, clawStage = data.dropStage, coins = data.coins }
end

function Drop.upgradePath(data: any, economy: any): { Rules.ClawStop }
	return Rules.clawPath(Drop.view(data), Drop.economy(economy, data.tier))
end

-- the furthest step the coins reach, if any
function Drop.upgradeReach(data: any, economy: any): Rules.ClawStop?
	return Rules.clawReach(Drop.view(data), Drop.economy(economy, data.tier))
end

-- buys every step up to `index` at the sum of their prices, or nothing at all
function Drop.upgradeTo(data: any, economy: any, index: number): Rules.ClawStop?
	local view = Drop.view(data)
	local stop = Rules.upgradeClawTo(view, Drop.economy(economy, data.tier), index)
	if stop then
		data.coins, data.dropTier, data.dropStage = view.coins, view.tier, view.clawStage
	end
	return stop
end

return Drop
