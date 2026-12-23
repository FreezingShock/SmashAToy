--!strict
-- Pure rules of the arrows that push the claw around between the drop and the grab. The server rolls
-- the cards; the client shows them and works out the same landing spot from the same numbers.
-- Places are studs from the machine's centre: x runs right, z runs toward the player.
local Claw = require(script.Parent.Claw)
local Grip = require(script.Parent.Grip)

local Drift = {}

export type Card = { way: string, gold: boolean } -- way: "up", "down", "left", "right" or "none"
export type Results = { [number]: string } -- "Perfect" or "Good" for each arrow that was braced

Drift.Ways = { "up", "down", "left", "right" }
local PUSH: { [string]: { number } } = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
local STEPS = 10000 -- the chances are rolled in steps of 0.01%

function Drift.roll(economy: any, random: (number) -> number): { Card }
	local rules = economy.Drift
	local out: { Card } = {}
	for i = 1, rules.cards do
		local at = (random(STEPS) - 1) / STEPS
		if at < rules.blank then
			out[i] = { way = "none", gold = false }
		else
			out[i] = { way = Drift.Ways[random(#Drift.Ways)], gold = at < rules.blank + rules.gold }
		end
	end
	return out
end

-- when each card reaches the claw, for cards that start spinning at `start`
function Drift.hits(config: any, cards: { Card }, start: number): { number }
	local pace = config.Drift
	local at = start + pace.Spin + pace.LockGap * (#cards - 1) + pace.Wait
	local out = {}
	for i, card in cards do
		at += if card.way == "none" then pace.Blank else pace.Gap
		out[i] = at
	end
	return out
end

-- how far one arrow pushes, in studs: more in rarer machines and for gold, less with claw upgrades
function Drift.push(economy: any, card: Card, tier: number, level: number, result: string?): number
	local rules = economy.Drift
	if card.way == "none" then
		return 0
	end
	local push = rules.push * (1 + rules.tierGrow * (tier - 1)) * (1 - rules.steady * level)
	return push * (if card.gold then rules.goldPush else 1) * (1 - (rules.brace[result or ""] or 0))
end

-- a press `offset` seconds from the hit
function Drift.judge(economy: any, offset: number, level: number): string?
	local rules, grow = economy.Drift, Grip.grow(economy, level)
	local off = math.abs(offset)
	return if off <= rules.perfect * grow then "Perfect" elseif off <= rules.good * grow then "Good" else nil
end

-- where the claw hangs once the first `count` cards have hit it. The rails stop it at the edges.
function Drift.land(config: any, economy: any, cards: { Card }, results: Results, count: number, tier: number, level: number,
	x: number, z: number): (number, number)
	for i = 1, count do
		local way = PUSH[cards[i].way]
		if way then
			local push = Drift.push(economy, cards[i], tier, level, results[i])
			x, z = Claw.limit(config, x + way[1] * push, z + way[2] * push)
		end
	end
	return x, z
end

-- what gold arrows multiply the toy's parts by, braced or not. `more` is the share a gold arrow pays on top
function Drift.value(economy: any, cards: { Card }, more: number?): number
	local value = 1
	for _, card in cards do
		value += if card.gold then economy.Drift.goldValue * (1 + (more or 0)) else 0
	end
	return value
end

return Drift
