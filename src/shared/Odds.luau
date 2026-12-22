--!strict
-- The chances behind the toys in a claw machine, as percentages that add up to exactly 100.
-- Roblox requires them on show before a play that can be paid for with bought coins.
local Economy = require(script.Parent.Economy)
local Traits = require(script.Parent.Traits)

local Odds = {}

export type Line = { id: string?, name: string, percent: number, oneIn: number?, value: number?, color: { number }? }

local STEPS = 1000 -- steps in one percent: shown to three decimals

-- rounds every share, then gives what rounding lost to the ones that lost most
local function settle(lines: { Line }): { Line }
	local total, order = 0, {}
	local lost = {}
	for i, line in lines do
		local exact = line.percent * STEPS
		local floor = math.floor(exact + 1e-6)
		lost[i] = exact - floor
		line.percent = floor
		total += floor
		order[i] = i
	end
	table.sort(order, function(a, b)
		return if lost[a] == lost[b] then a < b else lost[a] > lost[b]
	end)
	for i = 1, 100 * STEPS - total do
		lines[order[(i - 1) % #order + 1]].percent += 1
	end
	for _, line in lines do
		line.percent /= STEPS
	end
	return lines
end

-- every toy of a rarity is equally likely to be put on an empty spot
function Odds.toys(names: { string }): { Line }
	local out = {}
	for i, name in names do
		out[i] = { name = name, percent = 100 / #names, oneIn = #names }
	end
	return settle(out)
end

local function extras(list: { any }, none: string): { Line }
	local out: { Line }, left = {}, 100
	for _, entry in list do
		left -= 100 / entry.oneIn
		table.insert(out, { id = entry.id, name = entry.name, percent = 100 / entry.oneIn, oneIn = entry.oneIn, value = entry.value, color = entry.color })
	end
	table.insert(out, 1, { name = none, percent = left, value = 1 })
	return settle(out)
end

function Odds.traits(): { Line }
	return extras(Traits.List, "No trait")
end

function Odds.sizes(): { Line }
	return extras(Traits.Sizes, "Normal size")
end

-- each of the four arrow cards that push the claw before it goes down. A gold one raises the toy's worth.
-- The arrows change where the claw lands, not the chances of the toys, traits and sizes above.
function Odds.arrows(): { Line }
	local rules = Economy.Drift
	return settle({
		{ name = "X, no push", percent = rules.blank * 100, value = 1 },
		{ name = "Arrow", percent = (1 - rules.blank - rules.gold) * 100, value = 1 },
		{ name = "Gold arrow", percent = rules.gold * 100, value = 1 + rules.goldValue, color = { 255, 217, 46 } },
	})
end

-- 10%, 14.286%, 0.033%
function Odds.text(percent: number): string
	local text = string.format("%.3f", percent)
	return (string.gsub(string.gsub(text, "0+$", ""), "%.$", "")) .. "%"
end

return Odds
