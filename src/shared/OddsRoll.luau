--!strict
-- Pure: how "1 in N" counts up. The exponent climbs at an even speed, so 1 to 10 gets as long as a million to
-- ten million and no stage is skipped, then it eases into the number. src/client/OddsPlate.luau draws it.
local Pool = require(script.Parent.Pool)

local OddsRoll = {}

local SOFT = 0.62 -- the share of the time after which it starts to ease in
local BASE, DECADE, RUNG, LONGEST = 0.5, 0.2, 0.07, 3.4 -- seconds: any, each ten times rarer, each rarity, the most

-- the number it lands on: the one the words say, written out
function OddsRoll.goal(chance: number): number
	return Pool.rounded(chance)
end

function OddsRoll.seconds(goal: number, tier: number): number
	return math.min(LONGEST, BASE + DECADE * math.log10(math.max(goal, 1)) + RUNG * tier)
end

-- how much of the way up it is, 0 to 1, after the share `t` of the time
function OddsRoll.share(t: number): number
	if t >= 1 then
		return 1
	end
	local speed = 2 / (1 + SOFT)
	return if t <= SOFT then speed * t else 1 - speed * (1 - t) ^ 2 / (2 * (1 - SOFT))
end

function OddsRoll.value(goal: number, t: number): number
	return if t >= 1 then goal else goal ^ OddsRoll.share(t)
end

-- the rarity the plate wears on the way: every one below the toy's own in turn, and its own only as it lands
function OddsRoll.rung(tier: number, t: number): number
	if t >= 1 or tier <= 1 then
		return tier
	end
	return math.min(tier - 1, 1 + math.floor(OddsRoll.share(t) * (tier - 1)))
end

-- how many wheels a number needs
function OddsRoll.wheels(value: number): number
	return #string.format("%.0f", math.floor(value))
end

-- What wheel `place` (0 for the last digit) shows: its digit, the next one, and how far it has rolled to it.
-- A wheel in front of the number is blank (nil). `loose` 0 stands every wheel square on its digit.
function OddsRoll.wheel(value: number, place: number, loose: number): (number?, number, number)
	local unit = 10 ^ place
	local turns = math.floor(value / unit)
	local past = (value % unit) / unit
	-- the last wheel always rolls; one before it only while those behind it come round
	local roll = (if place == 0 then past else math.max(0, past * 10 - 9)) * loose
	local digit = turns % 10
	return if turns == 0 and place > 0 then nil else digit, (digit + 1) % 10, roll
end

return OddsRoll
