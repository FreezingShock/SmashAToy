--!strict
-- The chances behind the toys in a claw machine, as exact percentages that add up to 100.
-- Roblox requires them on show before a play that can be paid for with bought coins, rounded no
-- shorter than four places past the first digit that is not zero, with Odds.Note beside them.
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

local function extras(list: { any }, none: string): { Line }
	local out: { Line }, left = {}, 100
	for _, entry in list do
		left -= 100 / entry.oneIn
		table.insert(out, { id = entry.id, name = entry.name, percent = 100 / entry.oneIn, oneIn = entry.oneIn, value = entry.value, color = entry.color })
	end
	table.insert(out, 1, { name = none, percent = left, value = 1 })
	return out
end

function Odds.traits(): { Line }
	return extras(Traits.List, "No trait")
end

function Odds.sizes(): { Line }
	return extras(Traits.Sizes, "Normal size")
end

-- 10%, 14.28571%, 0.033333%
function Odds.text(percent: number): string
	local places = math.max(5, 4 - math.floor(math.log10(percent)))
	local text = string.format(`%.{places}f`, percent)
	return (string.gsub(string.gsub(text, "0+$", ""), "%.$", "")) .. "%"
end

return Odds
