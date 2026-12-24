--!strict
-- Pure rules of the cards that are rolled between the drop and the grab: arrows that push the claw, and
-- rarer ones that move the toys or change them. The server rolls the cards; the client shows them and works
-- out the same landing spot from the same numbers.
-- Places are studs from the machine's centre: x runs right, z runs toward the player.
local Claw = require(script.Parent.Claw)
local Traits = require(script.Parent.Traits)

local Drift = {}

export type Card = {
	id: string, -- of Economy.Drift.deck
	way: string?, -- the arrows: "up", "down", "left" or "right"
	x: number?, -- twister: where it leaves the claw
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
Drift.Grid = { 9, 7 } -- places a twister can throw the claw: across, deep
local PUSH: { [string]: { number } } = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
local STEPS = 10000 -- the chances are rolled in steps of 0.01%

local function pick(economy: any, at: number): string
	for _, entry in economy.Drift.deck do
		at -= entry.chance
		if at < -1e-9 then
			return entry.id
		end
	end
	return economy.Drift.deck[1].id
end

-- one card of this kind, with what it needs to know. `toys` is how many stand in the machine.
function Drift.card(config: any, id: string, toys: number, random: (number) -> number): Card
	local card: Card = { id = id }
	if id == "push" or id == "gold" or id == "big" then
		card.way = Drift.Ways[random(#Drift.Ways)]
	elseif id == "twister" then
		-- one of a grid of places, so shared/Landing can count every one of them
		local across, deep = table.unpack(Drift.Grid)
		card.x = ((random(across) - 1) / (across - 1) * 2 - 1) * config.Range.x
		card.z = ((random(deep) - 1) / (deep - 1) * 2 - 1) * config.Range.z
	elseif id == "scramble" then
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
	elseif id == "trait" then
		card.trait = Traits.sure(function()
			return (random(1000000) - 1) / 1000000
		end)
	end
	return card
end

function Drift.roll(config: any, economy: any, toys: number, random: (number) -> number): { Card }
	local out: { Card } = {}
	for i = 1, economy.Drift.cards do
		out[i] = Drift.card(config, pick(economy, (random(STEPS) - 1) / STEPS), toys, random)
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

-- how far one arrow pushes, in studs: more in rarer machines, less with claw upgrades
function Drift.push(economy: any, card: Card, tier: number, level: number): number
	local rules = economy.Drift
	if not card.way then
		return 0
	end
	local push = rules.push * (1 + rules.tierGrow * (tier - 1)) * (1 - rules.steady * level)
	return push * (if card.id == "gold" then rules.goldPush elseif card.id == "big" then rules.bigPush else 1)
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
function Drift.play(config: any, economy: any, cards: { Card }, count: number, tier: number, level: number, x: number, z: number,
	toys: { Claw.Prize }): State
	local state: State = { x = x, z = z, toys = toys, twin = false }
	for i = 1, count do
		local card = cards[i]
		local way = card.way and PUSH[card.way]
		if way then
			local push = Drift.push(economy, card, tier, level)
			state.x, state.z = Claw.limit(config, state.x + way[1] * push, state.z + way[2] * push)
		elseif card.id == "twister" then
			state.x, state.z = card.x :: number, card.z :: number
		elseif card.id == "magnet" then
			local prize = state.toys[Claw.nearest(state.toys, state.x, state.z)]
			state.x, state.z = prize.x, prize.z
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

-- what gold arrows multiply the toy's parts by. `more` is the share a gold arrow pays on top
function Drift.value(economy: any, cards: { Card }, more: number?): number
	local value = 1
	for _, card in cards do
		value += if card.id == "gold" then economy.Drift.goldValue * (1 + (more or 0)) else 0
	end
	return value
end

return Drift
