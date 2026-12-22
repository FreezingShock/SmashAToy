-- Tells effects when to go easy on the device: true while the game runs slowly, or when the
-- player has turned particles down. It switches with a margin, so it does not flicker.
local Settings = require(script.Parent.Settings)

local Pace = {}

local SLOW, FINE = 1 / 38, 1 / 52 -- seconds per frame that turn it on and off again
local FOLLOW = 0.03 -- how quickly the average moves; about a second

local average = 1 / 60
local slow = false

function Pace.update(dt: number)
	average += (math.min(dt, 0.1) - average) * FOLLOW -- one long hitch is not a slow device
	if average > SLOW then
		slow = true
	elseif average < FINE then
		slow = false
	end
end

function Pace.light(): boolean
	return slow or Settings.get("particles") < 0.5
end

return Pace
