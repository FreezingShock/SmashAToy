--!strict
-- Pure: the free first toy. It takes about 7 hits, each taking a bigger chunk than the one before,
-- and once little is left a last hit blows the rest apart. The server's hits and the HITS LEFT on
-- screen both come from here. Numbers: Economy.Start.first.
local Shared = script.Parent
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)

local Starter = {}

-- until the first claw win, the only toy a player can have of this kind is the free one
function Starter.is(data: any, toy: string): boolean
	return toy == Economy.Start.toy and next(data.won) == nil
end

-- voxels one hit of `damage` takes with `left` ordinary voxels of `ordinary` still standing;
-- `total` counts the Core too, as in Rules.voxelsPerSwing
function Starter.voxels(damage: number, total: number, left: number, ordinary: number): number
	local first = Economy.Start.first
	local grown = 1 + first.ramp * (1 - left / math.max(1, ordinary))
	local n = Rules.voxelsPerSwing(damage * grown, first.toughness, total)
	return if left - n < first.finish * ordinary then left else n
end

-- hits still to go
function Starter.hits(damage: number, total: number, left: number, ordinary: number): number
	local hits = 0
	while left > 0 do
		left -= Starter.voxels(damage, total, left, ordinary)
		hits += 1
	end
	return hits
end

return Starter
