-- How fast the player's own screen runs: all but stopped for a moment as a toy is finished, then back up
-- to speed (client/FinalSmash). Screen only: the server's clock, and what anyone else sees, carry on.
local SlowMo = {}

SlowMo.Deep, SlowMo.Hold, SlowMo.Ease = 0.2, 1.1, 0.7 -- of full speed; seconds held there, then seconds back up
-- an everyday toy: only a catch in what flies. The player's own swing and the pickup are not touched.
SlowMo.ShortDeep, SlowMo.ShortHold, SlowMo.ShortEase = 0.35, 0.2, 0.15

local began, short = -math.huge, false

function SlowMo.start(brief: boolean?)
	began, short = os.clock(), brief == true
end

function SlowMo.stop()
	began = -math.huge
end

local function over(): number
	return if short then SlowMo.ShortHold + SlowMo.ShortEase else SlowMo.Hold + SlowMo.Ease
end

-- how fast what flies runs
function SlowMo.rate(): number
	local deep = if short then SlowMo.ShortDeep else SlowMo.Deep
	local hold = if short then SlowMo.ShortHold else SlowMo.Hold
	local t = os.clock() - began
	if t >= over() then
		return 1
	elseif t <= hold then
		return deep
	end
	local p = (t - hold) / (over() - hold)
	return deep + (1 - deep) * p * p
end

-- and the player's own swing
function SlowMo.body(): number
	return if short then 1 else SlowMo.rate()
end

-- seconds a pickup should wait, so the drops are seen first
function SlowMo.wait(): number
	return if short then 0 else math.max(0, began + over() - os.clock())
end

return SlowMo
