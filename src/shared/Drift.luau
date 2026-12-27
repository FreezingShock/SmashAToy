--!strict
-- Pure rules of the dice rolled between the pick and the grab: faces that move the claw, hold it or change
-- what the toy is worth, stars that move the toys or change them, and rare rolls that change what is won. A
-- rolled face is a "card". The server rolls; the client shows them and works out the same landing spot from
-- the same numbers. Names of kinds and faces are in DiceKinds, chances in Economy.Drift.
-- Places are studs from the machine's centre: x runs right, z runs toward the player.
local Claw = require(script.Parent.Claw)
local DiceKinds = require(script.Parent.DiceKinds)
local Rarity = require(script.Parent.Rarity)
local Traits = require(script.Parent.Traits)

local Drift = {}

export type Card = {
	-- "push", "none" (hold), "chip", "gold", "pull", "star", a star special ("trait", "twin", "scramble") or a
	-- rare roll by its id in DiceKinds
	-- or an ordinary roll of Toy Drop or the Toy Cannon by its id there ("gust_left", "pegs", "extra")
	id: string,
	way: string?, -- push: "up", "left" or "right"; shift: "left" or "right"
	pegs: { string }?, -- pegs: the ones it lights (Drop.roll)
	star: boolean?, -- it shows the star face
	x: number?, -- pull: the place it pulls toward, the picked toy
	z: number?,
	order: { number }?, -- scramble: toy i goes to where toy order[i] stood
	trait: string?, -- trait: what every toy gets; enchant, bigbang, divine: what the won toy gets
	tier: number?, -- rankup, mythic, divine: the rarity the toy ends on, once it is known (Drift.become)
	kept: boolean?, -- and it was that rare already, so its worth goes up instead
}
-- a player's dice: `kind` is the best one owned, which sets the luck; `worn` the one on show, which sets the
-- trait they favor
export type Set = { kind: number, worn: number, count: number }
-- the machine once some cards have hit
export type State = {
	x: number, -- where the claw hangs
	z: number,
	toys: { Claw.Prize }, -- toy i is always the same toy, wherever it stands by now
	twin: boolean, -- the claw brings a second toy
}

Drift.Divine = table.find(Rarity.Order, "Divine") :: number -- what a rank up stops at and a DIVINE ROLL gives
Drift.Ways = { "up", "left", "right" }
local PUSH: { [string]: { number } } = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }

-- how lucky a set is, 0 to 1
function Drift.luck(economy: any, set: Set): number
	return math.clamp((set.kind - 1) / (#DiceKinds.List - 1), 0, 1)
end

local function mix(range: { number }, luck: number): number
	return range[1] + (range[2] - range[1]) * luck
end

export type Chance = { id: string, chance: number }

-- The chance of each face when one die of this set is rolled, adding up to 1. `machine` is "claw" (when left
-- out), "drop" or "cannon": the same luck everywhere, and ordinary faces that fit the machine.
function Drift.chances(economy: any, set: Set, machine: string?): { Chance }
	local rules, luck = economy.Drift, Drift.luck(economy, set)
	local deck = rules.decks[machine or "claw"]
	local out: { Chance } = {}
	local left = 1
	local function add(id: string, chance: number)
		table.insert(out, { id = id, chance = chance })
		left -= chance
	end
	for _, group in { "bad", "gold", "pull" } do
		for _, face in deck[group] do
			add(face[1], mix(rules[group], luck) * face[2])
		end
	end
	add("star", rules.star)
	local ups = if deck.ups then mix(deck.ups, luck) else 1
	for _, rare in rules.rare do
		-- from one to the other by the same factor for every bit of luck
		add(rare.id, (if table.find(rules.ups, rare.id) then ups else 1) / (rare.from * (rare.to / rare.from) ^ luck))
	end
	table.insert(out, #deck.bad + 1, { id = "hold", chance = left })
	return out
end

function Drift.chance(economy: any, set: Set, id: string, machine: string?): number
	for _, one in Drift.chances(economy, set, machine) do
		if one.id == id then
			return one.chance
		end
	end
	return 0
end

-- the chance that at least one die of a play shows this face
function Drift.often(economy: any, set: Set, id: string, machine: string?): number
	local chance = Drift.chance(economy, set, id, machine)
	-- the same as 1 - (1 - chance) ^ count, without losing the smallest ones to rounding
	return if chance < 1e-6 then chance * set.count else 1 - (1 - chance) ^ set.count
end

-- the traits an enchantment, a Big Bang or a divine roll can bring, each with its share
function Drift.traits(economy: any, set: Set, id: string): { { trait: Traits.Trait, share: number } }
	local list = Traits.Always
	local first = if id == "bigbang" then #list - 4 elseif id == "divine" then #list // 2 + 1 else 1
	local own = DiceKinds.get(set.worn).trait
	local out, all = {}, 0
	for i = first, #list do
		local weight = (if id == "bigbang" then 1 else 1 / list[i].oneIn)
			* (if id == "enchant" and list[i].id == own then economy.Drift.favor else 1)
		table.insert(out, { trait = list[i], share = weight })
		all += weight
	end
	for _, one in out do
		one.share /= all
	end
	return out
end

local function fraction(random: (number) -> number): number
	-- two draws, so that a chance of one in millions still comes out true
	return ((random(1000000) - 1) + (random(1000000) - 1) / 1000000) / 1000000
end

-- the card a face makes. `stars` counts the star faces so far in this play, this one included: three set a
-- trait on every toy or bring a twin (`first` says which), four scramble, five do the other one too.
function Drift.card(
	config: any,
	face: string,
	toys: number,
	random: (number) -> number,
	stars: number,
	first: string,
	pick: { x: number, z: number }?
): Card
	local card: Card = { id = "none" }
	local roll = DiceKinds.roll(face)
	if roll and roll.rank or face == "chip" then
		card.id = face
	elseif PUSH[face] then
		card.id, card.way = "push", face
	elseif face == "gold" then
		card.id = "gold"
	elseif face == "pull" and pick then
		card.id, card.x, card.z = "pull", pick.x, pick.z
	elseif face == "shift" then
		card.id, card.way = "shift", if random(2) == 1 then "left" else "right"
	elseif face == "star" then
		card.star = true
		card.id = if stars == 3
			then first
			elseif stars == 4 then "scramble"
			elseif stars == 5 then (if first == "trait" then "twin" else "trait")
			else "star"
	elseif roll and face ~= "hold" then
		card.id = face -- one of Toy Drop's or the Toy Cannon's
	end
	if card.id == "scramble" then
		local order = {}
		for i = 1, toys do
			order[i] = i
		end
		-- every toy moves: each trades with one before it, so none can keep its place
		for i = toys, 2, -1 do
			local j = random(i - 1)
			order[i], order[j] = order[j], order[i]
		end
		card.order = order
	elseif card.id == "trait" then
		card.trait = Traits.sure(function()
			return (random(1000000) - 1) / 1000000
		end)
	end
	return card
end

-- One throw of the player's dice at a machine with so many toys; only the claw has a `pick`. The rare rolls come last, the rarest at the very end: they never move the
-- claw, so the order changes nothing but the suspense.
function Drift.roll(
	config: any,
	economy: any,
	toys: number,
	random: (number) -> number,
	set: Set,
	pick: { x: number, z: number }?,
	machine: string?
): { Card }
	local plain: { Card }, rare: { Card } = {}, {}
	local chances = Drift.chances(economy, set, machine)
	local stars, first = 0, if random(2) == 1 then "trait" else "twin"
	for _ = 1, set.count do
		local face, at = "hold", fraction(random)
		for _, one in chances do
			at -= one.chance
			if at < 0 then
				face = one.id
				break
			end
		end
		stars += if face == "star" then 1 else 0
		local card = Drift.card(config, face, toys, random, stars, first, pick)
		if card.id == "enchant" or card.id == "bigbang" or card.id == "divine" then
			local roll = fraction(random)
			for _, one in Drift.traits(economy, set, card.id) do
				card.trait = one.trait.id
				roll -= one.share
				if roll < 0 then
					break
				end
			end
		end
		table.insert(if Drift.rank(card) > 0 then rare else plain, card)
	end
	table.sort(rare, function(a, b)
		return Drift.rank(a) < Drift.rank(b)
	end)
	return table.move(rare, 1, #rare, #plain + 1, plain)
end

-- the faces that move the claw or the toys, bring another toy or take from its worth
local UNSTEADY = {
	push = true,
	pull = true,
	shift = true,
	scramble = true,
	twin = true,
	chip = true,
	rankup = true,
	mythic = true,
	divine = true,
}

-- A first play wins the toy that is lit: every face that would win a different one comes up gold instead,
-- which adds to it.
function Drift.steady(cards: { Card }): { Card }
	local out = {}
	for i, card in cards do
		out[i] = if UNSTEADY[card.id] then { id = "gold", star = card.star } :: Card else card
	end
	return out
end

-- 0 for an everyday card, then higher the rarer the roll
function Drift.rank(card: Card): number
	local roll = DiceKinds.roll(card.id)
	return roll and roll.rank or 0
end

-- the rarest roll among some cards, 0 for none
function Drift.top(cards: { Card }): number
	local top = 0
	for _, card in cards do
		top = math.max(top, Drift.rank(card))
	end
	return top
end

local BIGGER = { tiny = "huge", small = "large", large = "huge", huge = "colossal", colossal = "colossal" }

-- What the claw's toy, of rarity `tier`, turns into once the rare rolls are through. `pick` gives a random toy
-- of a rarity. Writes on each card that changes the rarity which one it ends on. `lifted` counts the rarities.
function Drift.become(
	cards: { Card },
	prize: { id: string, trait: string?, size: string? },
	tier: number,
	pick: (tier: number) -> string
): { id: string, trait: string?, size: string?, tier: number, lifted: number }
	local out = { id = prize.id, trait = prize.trait, size = prize.size, tier = tier, lifted = 0 }
	local top, mythic = Drift.Divine, Drift.Divine - 1
	for _, card in cards do
		local to = if card.id == "rankup"
			then math.min(out.tier + 1, top)
			elseif card.id == "mythic" then mythic
			elseif card.id == "divine" then top
			else nil
		if to then
			card.kept = out.tier >= to
			out.tier = math.max(out.tier, to)
			card.tier = out.tier
		end
		if card.id == "grow" or card.id == "divine" then
			out.size = if out.size then BIGGER[out.size] or out.size else "large"
		elseif card.id == "bigbang" then
			out.size = "colossal"
		end
		if card.trait and card.id ~= "trait" and Traits.value(card.trait) > Traits.value(out.trait) then
			out.trait = card.trait
		end
	end
	out.lifted = out.tier - tier
	if out.lifted > 0 then
		out.id = pick(out.tier)
	end
	return out
end

-- the rare rolls that make another toy of the one that is won
local TURNS = { grow = true, enchant = true, rankup = true, mythic = true, bigbang = true, divine = true }

-- the last card that does so, or nil
function Drift.turnsAt(cards: { Card }): number?
	local at = nil
	for i, card in cards do
		at = if TURNS[card.id] then i else at
	end
	return at
end

-- Every toy of a machine as the rare rolls leave it, for Toy Drop and the Toy Cannon, where the dice roll
-- before anyone knows which toy is won. `was` keeps the rarity each one had. Divine and Mythic write on their
-- card what everything became; a rank up is a different rarity for each toy, so its card names none.
function Drift.turn(cards: { Card }, toys: { any }, pick: (tier: number) -> string): { any }
	local out = {}
	for i, toy in toys do
		local into = Drift.become(cards, toy, toy.rarity or 1, pick)
		local new = table.clone(toy)
		new.new = if into.id == toy.id then toy.new else nil
		new.id, new.size, new.rarity, new.was, new.lifted = into.id, into.size, into.tier, toy.rarity or 1, into.lifted
		if new.trait ~= into.trait then
			new.trait, new.gift = into.trait, true
		end
		out[i] = new
	end
	for _, card in cards do
		card.kept = nil
		card.tier = if card.id == "mythic" then Drift.Divine - 1 elseif card.id == "divine" then Drift.Divine else nil
	end
	return out
end

-- a second toy comes along
function Drift.twin(cards: { Card }): boolean
	for _, card in cards do
		if card.id == "twin" then
			return true
		end
	end
	return false
end

-- how many of the dice show this
function Drift.count(cards: { Card }, id: string): number
	local count = 0
	for _, card in cards do
		count += if card.id == id then 1 else 0
	end
	return count
end

-- seconds from the hit before a card, or from the wait, to this card's own, in a throw of `count` dice
function Drift.gap(config: any, card: Card, count: number): number
	return config.Drift.Rush / count + (config.Drift.Tease[Drift.rank(card)] or 0)
end

-- how long a card's effect plays before the next one may come
function Drift.show(config: any, card: Card): number
	return config.Drift.Show[card.id] or 0
end

-- when each card reaches the claw, for dice thrown at `start`
function Drift.hits(config: any, cards: { Card }, start: number): { number }
	local pace = config.Drift
	local at = start + pace.Spin + pace.Stop + pace.Wait
	local out = {}
	for i, card in cards do
		at += Drift.gap(config, card, #cards)
		out[i] = at
		at += Drift.show(config, card)
	end
	return out
end

-- every toy with this trait, unless its own is worth more. At the machines without a claw a toy that takes it
-- is marked: `gift`, and `had` for the trait it stood there with
function Drift.gift(toys: { any }, trait: string): { any }
	local out = Drift.dress(toys :: any, trait) :: { any }
	for i, toy in out do
		if toy ~= toys[i] then
			toy.gift, toy.had = true, toys[i].trait
		end
	end
	return out
end

function Drift.dress(toys: { Claw.Prize }, trait: string): { Claw.Prize }
	local out = {}
	for i, prize in toys do
		out[i] = prize
		if Traits.value(trait) > Traits.value(prize.trait) then
			out[i] = table.clone(prize)
			out[i].trait = trait
		end
	end
	return out
end

function Drift.scramble(toys: { Claw.Prize }, order: { number }): { Claw.Prize }
	local out = {}
	for i, prize in toys do
		local spot = toys[order[i] or i]
		local moved = table.clone(prize)
		moved.x, moved.z, moved.yaw = spot.x, spot.z, spot.yaw
		out[i] = moved
	end
	return out
end

-- the machine once the first `count` cards have hit, for a claw let go at x, z. The rails stop it at the edges.
function Drift.play(
	config: any,
	economy: any,
	cards: { Card },
	count: number,
	x: number,
	z: number,
	toys: { Claw.Prize }
): State
	local state: State = { x = x, z = z, toys = toys, twin = false }
	local step = economy.Drift.step
	for i = 1, count do
		local card = cards[i]
		local way = card.way and PUSH[card.way]
		if way then
			state.x, state.z = Claw.limit(config, state.x + way[1] * step, state.z + way[2] * step)
		elseif card.id == "pull" then
			local dx, dz = (card.x :: number) - state.x, (card.z :: number) - state.z
			local far = math.sqrt(dx * dx + dz * dz)
			local part = if far <= step * 1.1 then 1 else step / far
			state.x, state.z = state.x + dx * part, state.z + dz * part
		elseif card.id == "scramble" then
			state.toys = Drift.scramble(state.toys, card.order :: { number })
		elseif card.id == "trait" then
			state.toys = Drift.dress(state.toys, card.trait :: string)
		elseif card.id == "twin" then
			state.twin = true
		end
		-- no card leaves the claw hanging over the prize hole
		state.x, state.z = Claw.offHole(config, state.x, state.z)
	end
	return state
end

-- the toy that comes along with toy `index`: the one standing nearest to it
function Drift.beside(toys: { Claw.Prize }, index: number): number
	local best, least = index, math.huge
	for i, prize in toys do
		local off = (prize.x - toys[index].x) ^ 2 + (prize.z - toys[index].z) ^ 2
		if i ~= index and off < least then
			best, least = i, off
		end
	end
	return best
end

-- What the dice multiply the toy's parts by, for a toy that was of rarity `tier`. `more` is the share a gold
-- face pays on top.
function Drift.value(economy: any, cards: { Card }, more: number?, tier: number?): number
	local rules = economy.Drift
	local value, times = 1, 1
	local at = tier or 1
	for _, card in cards do
		if card.id == "gold" then
			value += rules.goldValue * (1 + (more or 0))
		elseif card.id == "sweet" then
			value += rules.sweetValue
		elseif card.id == "chip" then
			value -= rules.chipValue
		elseif card.id == "jackpot" then
			times *= 10
		elseif card.id == "vault" then
			times *= 100
		elseif card.id == "rankup" then
			times *= if at >= Drift.Divine then rules.divineValue else 1
			at = math.max(at, math.min(at + 1, Drift.Divine))
		elseif card.id == "mythic" then
			times *= if at >= Drift.Divine - 1 then rules.divineValue else 1
			at = math.max(at, Drift.Divine - 1)
		elseif card.id == "divine" then
			times *= rules.divineValue
			at = math.max(at, Drift.Divine)
		end
	end
	return math.min(math.max(value, rules.floor) * times, rules.cap)
end

return Drift
