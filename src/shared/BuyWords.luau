--!strict
-- What a coin button says: what you get, never the price (that sits beside it with the coin).
-- "BUY 1 LEVEL", "BUY 1 TIER", "BUY 2 TIERS + 1 STAGE". Pure.
-- A weapon, gear or worker climbs levels in tiers (Shared/Tiers). A claw machine or Toy Drop climbs
-- stages, and each new rarity is a new tier. Once a purchase reaches a new tier it counts the tiers
-- it reaches, then the levels or stages past the start of the last one.
local Tiers = require(script.Parent.Tiers)

local BuyWords = {}

local function count(n: number, unit: string): string
	return `{n} {unit}{if n == 1 then "" else "S"}`
end

function BuyWords.say(tiers: number, rest: number, unit: string): string
	local parts = {}
	if tiers > 0 then
		table.insert(parts, count(tiers, "TIER"))
	end
	if rest > 0 or tiers == 0 then
		table.insert(parts, count(rest, unit))
	end
	return "BUY " .. table.concat(parts, " + ")
end

-- from one level to another, of `max`
function BuyWords.levels(from: number, to: number, max: number): string
	local reached = Tiers.of(to, max)
	local tiers = reached - Tiers.of(from, max)
	return BuyWords.say(tiers, if tiers > 0 then to - Tiers.start(reached, max) else to - from, "LEVEL")
end

-- from one place on a claw's or Toy Drop's path to another (Rules.clawIndex), `stages` to a rarity
function BuyWords.stages(from: number, to: number, stages: number): string
	local tiers = (to - 1) // stages - (from - 1) // stages
	return BuyWords.say(tiers, if tiers > 0 then (to - 1) % stages else to - from, "STAGE")
end

-- A purchase that goes to the very top and passes a tier says so. The tiers and the rest would read
-- the same from two different starts ("6 TIERS + 2 STAGES" from the first stage or the second).
function BuyWords.upTo(words: string, top: boolean): string
	return if top and string.find(words, "TIER") then "BUY ALL" else words
end

return BuyWords
