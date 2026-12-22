-- Feeds the smash meter's row in the toy's health bar (Hud.meter), and keeps the frenzy countdown.
local Theme = require(script.Parent.Theme)
local C = Theme.Colors
local Hud = require(script.Parent.Hud)
local Settings = require(script.Parent.Settings)

local Meter = {}

local meter, full, ends, seconds = 0, 100, 0, 1

function Meter.set(data: { meter: number, full: number, seconds: number })
	meter, full = data.meter, data.full
	if data.seconds > 0 then
		ends, seconds = os.clock() + data.seconds, data.seconds
	end
end

function Meter.frenzied(): boolean
	return os.clock() < ends
end

-- every frame: the HUD is rebuilt when the screen changes, so the row has to be filled again
function Meter.update()
	local left = ends - os.clock()
	if left > 0 then
		local color = if Settings.on("calm") then C.gold else Color3.fromHSV((os.clock() * 0.8) % 1, 0.75, 1)
		Hud.meter(math.clamp(left / seconds, 0, 1), `FRENZY! {math.ceil(left)}s`, color)
	elseif meter > 0 then
		Hud.meter(math.clamp(meter / full, 0, 1))
	else
		Hud.meter(nil)
	end
end

return Meter
