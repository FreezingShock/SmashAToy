-- Feeds the smash meter under the toy's health bar (Hud.meter), and keeps the frenzy countdown.
local Coop = require(script.Parent.Coop)
local Hud = require(script.Parent.Hud)
local Settings = require(script.Parent.Settings)

local Meter = {}

local BRIEF = 15 -- longer than any earned frenzy

local meter, full, ends, seconds = 0, 100, 0, 1

function Meter.set(data: { meter: number, full: number, seconds: number })
	meter, full = data.meter, data.full
	if data.seconds > 0 then
		ends, seconds = os.clock() + data.seconds, data.seconds
	end
end

-- the player is at another pad now, whose meter may be in the middle of a frenzy of `whole` seconds
function Meter.move(data: { meter: number, full: number, seconds: number, whole: number })
	meter, full = data.meter, data.full
	ends, seconds = os.clock() + data.seconds, math.max(data.whole, 0.1)
end

-- the last seconds, or one so short that nothing should cover it. A bought Frenzy lasts minutes.
function Meter.brief(): boolean
	local left = ends - os.clock()
	return left > 0 and left < BRIEF
end

function Meter.frenzied(): boolean
	return os.clock() < ends
end

-- every frame: the HUD is rebuilt when the screen changes, so the row has to be filled again
function Meter.update()
	local left = ends - os.clock()
	if left > 0 then
		Hud.meter(math.clamp(left / seconds, 0, 1), left, Settings.on("calm"), Coop.smashers() > 1)
	else
		-- shown empty too, so nothing under it jumps at the first hit
		Hud.meter(math.clamp(meter / full, 0, 1))
	end
end

return Meter
