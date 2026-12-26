--!strict
-- Pure: the two paced toys, the free first one (about 7 hits) and the first Common won from the claw
-- (about 5). Each hit takes a bigger chunk than the one before, and once little is left a last hit
-- blows the rest apart. The server's hits and the HITS LEFT on screen both come from here.
-- Numbers: Economy.Start.first and Economy.Start.prize.
local Shared = script.Parent
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)

local Starter = {}

-- Which pacing the toy going onto the pad gets: "first", "prize", or nil for an ordinary toy.
function Starter.pace(data: any, toy: { id: string, rarity: string }): string?
	-- until the first claw win, the only toy a player can have of this kind is the free one
	if toy.id == Economy.Start.toy and next(data.won) == nil then
		return "first"
	end
	-- one win ever, so this is it
	local id, count = next(data.won)
	if toy.rarity == "Common" and count == 1 and next(data.won, id) == nil then
		return "prize"
	end
	return nil
end

-- voxels one hit of `damage` takes with `left` ordinary voxels of `ordinary` still standing;
-- `total` counts the Core too, as in Rules.voxelsPerSwing
function Starter.voxels(pace: string, damage: number, total: number, left: number, ordinary: number): number
	local set = (Economy.Start :: any)[pace]
	local grown = 1 + set.ramp * (1 - left / math.max(1, ordinary))
	local n = Rules.voxelsPerSwing(damage * grown, set.toughness, total)
	return if left - n < set.finish * ordinary then left else n
end

-- hits still to go
function Starter.hits(pace: string, damage: number, total: number, left: number, ordinary: number): number
	local hits = 0
	while left > 0 do
		left -= Starter.voxels(pace, damage, total, left, ordinary)
		hits += 1
	end
	return hits
end

return Starter
