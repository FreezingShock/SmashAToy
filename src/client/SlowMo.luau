-- How fast the player's own screen runs: all but stopped for a moment as a toy is finished, then back up
-- to speed (client/FinalSmash). Screen only: the server's clock, and what anyone else sees, carry on.
local SlowMo = {}

SlowMo.Deep = 0.2 -- of full speed
SlowMo.Hold, SlowMo.Ease = 1.1, 0.7 -- seconds held there, then seconds back to full speed

local began = -math.huge

function SlowMo.start()
	began = os.clock()
end

function SlowMo.stop()
	began = -math.huge
end

-- seconds until it is back to full speed
function SlowMo.left(): number
	return math.max(0, began + SlowMo.Hold + SlowMo.Ease - os.clock())
end

function SlowMo.rate(): number
	local t = os.clock() - began
	if t >= SlowMo.Hold + SlowMo.Ease then
		return 1
	elseif t <= SlowMo.Hold then
		return SlowMo.Deep
	end
	local p = (t - SlowMo.Hold) / SlowMo.Ease
	return SlowMo.Deep + (1 - SlowMo.Deep) * p * p
end

return SlowMo
