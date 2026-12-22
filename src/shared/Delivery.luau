-- How a won toy gets from the reveal to its room, as pure numbers: which wins get the whole show and
-- where the shaft's wall is as it passes down the screen. Drawn by client/Delivery.luau.
local Delivery = {}

Delivery.FullFrom = 4 -- Epic: wins from this rarity up always get the whole show (Nate)

-- Nate: the whole show for the first win of a toy and for Epic or rarer, a short one for the rest
function Delivery.full(tier: number, won: number?): boolean
	return won == 1 or tier >= Delivery.FullFrom
end

-- The wall covers the screen while `f` goes 0 to 1 and leaves it from 1 to 2. Always downward, so the
-- view seems to climb the shaft without the camera moving. Returns its top edge, in screens.
Delivery.WallHigh = 1.3
function Delivery.wall(f: number): number
	local spare = Delivery.WallHigh - 1 -- it is taller than the screen, so it covers for a moment
	if f <= 1 then
		return -Delivery.WallHigh + math.max(f, 0) * (Delivery.WallHigh - spare)
	end
	return -spare + math.min(f - 1, 1) * (1 + spare)
end

return Delivery
