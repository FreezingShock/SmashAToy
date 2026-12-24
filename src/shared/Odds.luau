--!strict
-- The chances behind the toys in a claw machine, as exact percentages that add up to 100.
-- Roblox requires them on show before a play that can be paid for with bought coins, rounded no
-- shorter than four places past the first digit that is not zero, with Odds.Note beside them.
local Cannon = require(script.Parent.Cannon)
local DiceKinds = require(script.Parent.DiceKinds)
local Drop = require(script.Parent.Drop)
local Drift = require(script.Parent.Drift)
local Economy = require(script.Parent.Economy)
local Pool = require(script.Parent.Pool)
local Rarity = require(script.Parent.Rarity)
local Traits = require(script.Parent.Traits)

local Odds = {}

Odds.Note = "Chances are rounded, so the ones shown may not add up to exactly 100%."

export type Line = { id: string?, name: string, percent: number, oneIn: number?, value: number?, color: { number }? }

-- the chance of each rarity from a machine of a level, or of its golden play
function Odds.rarities(tier: number, stage: number, golden: boolean?, lucky: boolean?, rebirths: number?): { Line }
	local out = {}
	for rarity, percent in Pool.odds(Economy, tier, stage, { golden = golden, luck = lucky, rebirths = rebirths }) do
		if percent > 0 then
			local name = Rarity.All[rarity]
			table.insert(out, { name = name, percent = percent, oneIn = math.floor(1000 / percent + 0.5) / 10, color = Rarity.Info[name].trim })
		end
	end
	return out
end

-- every toy a machine of a level can put out, with its chance: `names` are the toys of each rarity
function Odds.pool(names: { { string } }, tier: number, stage: number, lucky: boolean?): { { rarity: string, lines: { Line } } }
	local out = {}
	for rarity, percent in Pool.odds(Economy, tier, stage, { luck = lucky }) do
		if percent > 0 then
			local lines = {}
			for i, name in names[rarity] do
				lines[i] = { name = name, percent = percent / #names[rarity] }
			end
			table.insert(out, { rarity = Rarity.All[rarity], lines = lines })
		end
	end
	return out
end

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

local function faceLine(id: string, chance: number): Line
	local roll = DiceKinds.roll(id) :: DiceKinds.Roll
	return { id = id, name = roll.name, percent = chance * 100, oneIn = math.floor(10 / chance + 0.5) / 10, value = nil, color = roll.color }
end

-- each face one die of a set can show, with its chance
function Odds.cards(set: Drift.Set): { Line }
	local out = {}
	for i, one in Drift.chances(Economy, set) do
		out[i] = faceLine(one.id, one.chance)
	end
	return out
end

-- the rare rolls again, for a whole play: the chance that at least one of the dice shows it
function Odds.rolls(set: Drift.Set): { Line }
	local out = {}
	for i, rare in Economy.Drift.rare do
		out[i] = faceLine(rare.id, Drift.often(Economy, set, rare.id))
	end
	return out
end

-- the traits a rare roll can bring
function Odds.rollTraits(set: Drift.Set, id: string): { Line }
	local out = {}
	for i, one in Drift.traits(Economy, set, id) do
		out[i] = { id = one.trait.id, name = one.trait.name, percent = one.share * 100, oneIn = math.floor(10 / one.share + 0.5) / 10, value = one.trait.value, color = one.trait.color }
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
