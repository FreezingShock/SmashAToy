--!strict
-- How likely a picked toy is to end as each toy in the claw machine, counted from the same rules that play
-- the rolls (Drift.play and Claw.settle), so the odds shown can never drift from the game. Exact, apart from
-- a scramble landing the claw where two toys overlap. Pure: no Instances.
-- A play is a list of rolls; each roll is a list of moves with their chances. Today every roll is the card
-- deck (Landing.deck). Dice give each roll its own faces.
local Claw = require(script.Parent.Claw)
local Drift = require(script.Parent.Drift)

local Landing = {}

export type Move = {
	chance: number,
	card: Drift.Card?, -- what it does to the claw; nil throws it anywhere, forgetting the rolls before
	scramble: boolean?, -- and the toys trade places
}
type State = { x: number, z: number, mixes: number, weight: number }
type States = { [number]: State }

-- one roll of the card deck
function Landing.deck(economy: any): { Move }
	local out: { Move } = {}
	local still = 0 -- the cards that leave the claw and the toys where they are
	for _, entry in economy.Drift.deck do
		local id = entry.id
		if id == "push" or id == "gold" or id == "big" then
			for _, way in Drift.Ways do
				table.insert(out, { chance = entry.chance / #Drift.Ways, card = { id = id, way = way } })
			end
		elseif id == "magnet" then
			table.insert(out, { chance = entry.chance, card = { id = id } })
		elseif id == "twister" then
			table.insert(out, { chance = entry.chance })
		elseif id == "scramble" then
			table.insert(out, { chance = entry.chance, card = { id = "none" }, scramble = true })
		else
			still += entry.chance
		end
	end
	table.insert(out, { chance = still, card = { id = "none" } })
	return out
end

local function add(states: States, x: number, z: number, mixes: number, weight: number)
	local key = (math.floor(x * 1000 + 20000.5) * 100000 + math.floor(z * 1000 + 20000.5)) * 16 + mixes
	local state = states[key]
	if state then
		state.weight += weight
	else
		states[key] = { x = x, z = z, mixes = mixes, weight = weight }
	end
end

-- Returns a function: the chance of each toy (by its index in `pit`, adding up to 1) for a picked toy.
-- `rolls` is one list of moves per roll; `shapes` runs parallel to `pit`. `pause` is called now and then,
-- for a caller that must not freeze a frame.
function Landing.prepare(config: any, economy: any, rolls: { { Move } }, pit: { Claw.Prize }, shapes: { Claw.Shape },
	tier: number, level: number, pause: (() -> ())?): (number) -> { number }
	local work = 0
	-- one card's move, by the same pieces Drift.play uses (tests/landing holds the two together)
	local function moved(card: Drift.Card, x: number, z: number): (number, number)
		local way = card.way
		if way then
			local push = Drift.push(economy, card, tier, level)
			x, z = Claw.limit(config, x + (if way == "left" then -push elseif way == "right" then push else 0),
				z + (if way == "up" then -push elseif way == "down" then push else 0))
		elseif card.id == "magnet" then
			local prize = pit[Claw.nearest(pit, x, z)]
			x, z = prize.x, prize.z
		end
		return Claw.offHole(config, x, z)
	end
	local function advance(from: States, moves: { Move }): States
		local out: States = {}
		for _, state in from do
			for _, move in moves do
				local card = move.card
				if card and move.chance > 0 then
					local x, z = moved(card, state.x, state.z)
					add(out, x, z, state.mixes + (if move.scramble then 1 else 0), state.weight * move.chance)
				end
			end
			work += 1
			if pause and work % 500 == 0 then
				pause()
			end
		end
		return out
	end

	-- A throw forgets where the claw was, so everything after one is the same whatever was picked. Only the
	-- number of scrambles before it has to be carried over.
	local across, deep = table.unpack(Drift.Grid)
	local places = across * deep
	local thrown: States = {}
	local mixed: { [number]: number } = { [0] = 1 } -- chance of this many scrambles so far
	for _, moves in rolls do
		thrown = advance(thrown, moves)
		local throw, scramble = 0, 0
		for _, move in moves do
			if not move.card then
				throw += move.chance
			elseif move.scramble then
				scramble += move.chance
			end
		end
		if throw > 0 then
			for mixes, chance in mixed do
				for i = 0, across - 1 do
					for j = 0, deep - 1 do
						local x = (i / (across - 1) * 2 - 1) * config.Range.x
						local z = (j / (deep - 1) * 2 - 1) * config.Range.z
						local next = Drift.play(config, economy, { { id = "twister", x = x, z = z } }, 1, tier, level, 0, 0, pit)
						add(thrown, next.x, next.z, mixes, chance * throw / places)
					end
				end
			end
		end
		local after = {}
		for mixes, chance in mixed do
			after[mixes] = (after[mixes] or 0) + chance * (1 - scramble)
			after[mixes + 1] = (after[mixes + 1] or 0) + chance * scramble
		end
		mixed = after
	end

	-- the chance the toy at a spot is still the one that stood there, after this many scrambles (every toy
	-- moves in each, so it can only come back with a later one)
	local n = #pit
	local same: { number } = { [0] = 1 }
	for i = 1, #rolls do
		same[i] = (1 - same[i - 1]) / math.max(1, n - 1)
	end
	local function settle(states: States, into: { number })
		for _, state in states do
			local spot = Claw.settle(config, pit, shapes, state.x, state.z)
			local stayed = same[state.mixes]
			for i = 1, n do
				into[i] += state.weight * (if i == spot then stayed else (1 - stayed) / (n - 1))
			end
		end
	end
	local shared = table.create(n, 0)
	settle(thrown, shared)

	return function(picked: number): { number }
		local states: States = {}
		add(states, pit[picked].x, pit[picked].z, 0, 1)
		for _, moves in rolls do
			states = advance(states, moves)
		end
		local out = table.clone(shared)
		settle(states, out)
		return out
	end
end

-- the chance at least one of `rolls` rolls is the card `id`
function Landing.any(economy: any, id: string): number
	local chance = 0
	for _, entry in economy.Drift.deck do
		if entry.id == id then
			chance += entry.chance
		end
	end
	return 1 - (1 - chance) ^ economy.Drift.cards
end

return Landing
