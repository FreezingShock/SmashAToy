-- How a won toy gets from the reveal to its room, as pure numbers: which wins get the whole show and
-- where the shaft's wall is as it passes down the screen. Pure. Drawn by client/Delivery.luau.
local Config = require(script.Parent.Config)
local QueueLine = require(script.Parent.QueueLine)

local K = Config.Conveyor
local Delivery = {}

Delivery.Cover, Delivery.Clear = 0.2, 0.26 -- seconds the wall takes to cover the screen, and to leave it
Delivery.Dim = 0.15 -- seconds to go dark before going back to the machine

-- where the camera stands, from the middle of the pad on the floor, with the door on +Z
Delivery.Views = {
	line = { eye = Vector3.new(-34, 8.5, -2), look = Vector3.new(-26, 8.6, -25), fov = 47 },
	pad = { eye = Vector3.new(-18, 8, 33), look = Vector3.new(0, 8.3, 0), fov = 46 },
}

-- The view for a toy `tall` studs high. On the pad a big one is seen from further back, wide enough for
-- its top and the claw over it, with some room to spare for a phone's top bar.
local PLAIN, TALLEST = 14, Config.MaxToyHeight -- up to PLAIN the usual view has room
function Delivery.view(place: string, tall: number): { eye: Vector3, look: Vector3, fov: number }
	local view = Delivery.Views[place]
	local big = math.clamp((tall - PLAIN) / (TALLEST - PLAIN), 0, 1)
	if place ~= "pad" or big == 0 then
		return view
	end
	local eye = view.eye * (1 + 0.25 * big)
	local away = Vector3.new(eye.X, 0, eye.Z).Magnitude
	local near = away - tall * 0.4 -- its front is closer than its middle
	local up = math.max(math.atan2(tall - eye.Y, near), math.atan2(tall * 1.5 - eye.Y, away)) + math.rad(5)
	local down = math.atan2(eye.Y, near) + math.rad(2)
	local fov = math.max(view.fov, math.deg(up + down))
	-- too small a toy to need all of it: only as far from the usual view as it is big
	local pitch = math.tan((up - down) / 2) * away * big
	return { eye = eye, look = Vector3.new(0, eye.Y + pitch, 0), fov = view.fov + (fov - view.fov) * big }
end

-- seconds the room is watched, from the moment the toy is let go
function Delivery.watch(place: string, full: boolean): number
	if place == "pad" then
		return if full then QueueLine.Lowered else QueueLine.Arrival - K.Carry
	end
	return if full then K.Open + K.Pull + 0.9 else QueueLine.HatchSeconds
end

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
