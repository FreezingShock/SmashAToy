--!strict
-- Pure rules of the five dice rolled between the pick and the grab: faces that move the claw, hold it or
-- pay more, and stars that move the toys or change them. A rolled face is a "card". The server rolls; the
-- client shows them and works out the same landing spot from the same numbers.
-- Places are studs from the machine's centre: x runs right, z runs toward the player.
local Claw = require(script.Parent.Claw)
local Traits = require(script.Parent.Traits)

local Drift = {}

export type Card = {
	id: string, -- "push", "none" (hold), "gold", "pull", "star", or a star special: "trait", "twin", "scramble"
	way: string?, -- push: "up", "down", "left" or "right"
	die: string?, -- which kind of die rolled it
	star: boolean?, -- it shows the star face
	x: number?, -- pull: the place it pulls toward, the picked toy
	z: number?,
	order: { number }?, -- scramble: toy i goes to where toy order[i] stood
	trait: string?, -- trait: what every toy gets
}
-- the machine once some cards have hit
export type State = {
	x: number, -- where the claw hangs
	z: number,
	toys: { Claw.Prize }, -- toy i is always the same toy, wherever it stands by now
	twin: boolean, -- the claw brings a second toy
}

Drift.Ways = { "up", "down", "left", "right" }
local PUSH: { [string]: { number } } = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }

-- which kind each of the five dice is at this upgrade level (0 to 15): they go up one die at a time
function Drift.dice(economy: any, level: number): { any }
	local rules, out = economy.Drift, {}
	for i = 1, rules.cards do
		local tier = 1 + math.floor((level + rules.cards - i) / rules.cards)
		out[i] = rules.dice[math.clamp(tier, 1, #rules.dice)]
	end
	return out
end

-- the card a face makes. `stars` counts the star faces so far in this play, this one included: three set a
-- trait on every toy or bring a twin (`first` says which), four scramble, five do the other one too.
function Drift.card(config: any, face: string, toys: number, random: (number) -> number, stars: number, first: string, pick: { x: number, z: number }): Card
	local card: Card = { id = "none" }
	if PUSH[face] then
		card.id, card.way = "push", face
	elseif face == "gold" then
		card.id = "gold"
	elseif face == "pull" then
		card.id, card.x, card.z = "pull", pick.x, pick.z
	elseif face == "star" then
		card.star = true
		card.id = if stars == 3 then first
			elseif stars == 4 then "scramble"
			elseif stars == 5 then (if first == "trait" then "twin" else "trait")
			else "star"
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

-- one throw of the player's five dice
function Drift.roll(config: any, economy: any, toys: number, random: (number) -> number, level: number, pick: { x: number, z: number }): { Card }
	local out: { Card } = {}
	local stars, first = 0, if random(2) == 1 then "trait" else "twin"
	for i, die in Drift.dice(economy, level) do
		local face = die.faces[random(#die.faces)]
		stars += if face == "star" then 1 else 0
		out[i] = Drift.card(config, face, toys, random, stars, first, pick)
		out[i].die = die.id
	end
	return out
end

-- seconds from the hit before a card, or from the wait, to this card's own
function Drift.gap(config: any, card: Card): number
	return if card.id == "none" then config.Drift.Blank else config.Drift.Gap
end

-- how long a card's effect plays before the next one may come
function Drift.show(config: any, card: Card): number
	return config.Drift.Show[card.id] or 0
end

-- when each card reaches the claw, for cards that start spinning at `start`
function Drift.hits(config: any, cards: { Card }, start: number): { number }
	local pace = config.Drift
	local at = start + pace.Spin + pace.LockGap * (#cards - 1) + pace.Wait
	local out = {}
	for i, card in cards do
		at += Drift.gap(config, card)
		out[i] = at
		at += Drift.show(config, card)
	end
	return out
end

-- every toy with this trait, unless its own is worth more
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
function Drift.play(config: any, economy: any, cards: { Card }, count: number, x: number, z: number, toys: { Claw.Prize }): State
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

-- what gold faces multiply the toy's parts by. `more` is the share a gold face pays on top
function Drift.value(economy: any, cards: { Card }, more: number?): number
	local value = 1
	for _, card in cards do
		value += if card.id == "gold" then economy.Drift.goldValue * (1 + (more or 0)) else 0
	end
	return value
end

return Drift
