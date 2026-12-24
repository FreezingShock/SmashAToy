--!strict
-- The chances behind the toys in a claw machine, as exact percentages that add up to 100.
-- Roblox requires them on show before a play that can be paid for with bought coins, rounded no
-- shorter than four places past the first digit that is not zero, with Odds.Note beside them.
local Cannon = require(script.Parent.Cannon)
local Drop = require(script.Parent.Drop)
local Economy = require(script.Parent.Economy)
local Traits = require(script.Parent.Traits)

local Odds = {}

Odds.Note = "Chances are rounded, so the ones shown may not add up to exactly 100%."

export type Line = { id: string?, name: string, percent: number, oneIn: number?, value: number?, color: { number }? }

-- every toy of a rarity is equally likely to be put on an empty spot
function Odds.toys(names: { string }): { Line }
	local out = {}
	for i, name in names do
		out[i] = { name = name, percent = 100 / #names, oneIn = #names }
	end
	return out
end

-- `luck` times as often as usual
local function extras(list: { any }, none: string, luck: number): { Line }
	local out: { Line }, left = {}, 100
	for _, entry in list do
		left -= luck * 100 / entry.oneIn
		table.insert(out, { id = entry.id, name = entry.name, percent = luck * 100 / entry.oneIn, oneIn = math.floor(entry.oneIn / luck * 10 + 0.5) / 10, value = entry.value, color = entry.color })
	end
	table.insert(out, 1, { name = none, percent = left, value = 1 })
	return out
end

-- `luck` is what this player has right now: Roblox wants the true chance on show, not the usual one
function Odds.traits(luck: number?): { Line }
	return extras(Traits.List, "No trait", luck or 1)
end

function Odds.sizes(luck: number?): { Line }
	return extras(Traits.Sizes, "Normal size", luck or 1)
end

-- each of the cards rolled before the claw goes down. A gold arrow raises the toy's worth. A trait for all
-- picks its trait with the chances of `starTraits`; the rest change where the claw lands, or bring a second toy.
function Odds.cards(): { Line }
	local rules, out = Economy.Drift, {}
	for _, card in rules.deck do
		local gold = card.id == "gold"
		table.insert(out, { name = card.name, percent = card.chance * 100, value = if gold then 1 + rules.goldValue else 1,
			color = if gold then { 255, 217, 46 } else nil })
	end
	return out
end

-- Toy Drop: each of its cards, and the trait of a toy in a star cup, which always has one
function Odds.dropCards(): { Line }
	local out = {}
	for _, card in Economy.Drop.deck do
		table.insert(out, { name = card.name, percent = card.chance * 100, color = if card.id == "gold" then { 255, 217, 46 } else nil })
	end
	return out
end

-- every trait, for a toy that has one `share` of the time
local function traitLines(share: number): { Line }
	local out = {}
	for _, trait in Traits.List do
		local chance = Drop.starChance(trait) * share
		table.insert(out, { id = trait.id, name = trait.name, percent = chance * 100, oneIn = math.floor(1 / chance * 10 + 0.5) / 10, value = trait.value, color = trait.color })
	end
	return out
end

function Odds.starTraits(): { Line }
	return traitLines(1)
end

-- the Toy Cannon: the trait of a toy in one of its rows
function Odds.rowTraits(row: number, luck: number?): { Line }
	return traitLines(Cannon.traitChance(Economy, row, luck))
end

-- As short as Roblox allows: four decimal places past the first digit that is not zero.
-- 10%, 14.286%, 1.6667%, 0.033333%
function Odds.text(percent: number): string
	local places = math.max(0, 4 - math.floor(math.log10(percent)))
	local text = string.format(`%.{places}f`, percent)
	if places > 0 then
		text = string.gsub(string.gsub(text, "0+$", ""), "%.$", "")
	end
	return text .. "%"
end

return Odds
