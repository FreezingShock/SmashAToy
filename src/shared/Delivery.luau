-- How a won toy gets from the reveal to its room, as pure numbers: which wins get the whole show and
-- where the shaft's wall is as it passes down the screen. Pure. Drawn by client/Delivery.luau.
local Chute = require(script.Parent.Chute)
local Config = require(script.Parent.Config)
local QueueLine = require(script.Parent.QueueLine)

local K = Config.Conveyor
local Delivery = {}

Delivery.Cover, Delivery.Clear = 0.2, 0.26 -- seconds the wall takes to cover the screen, and to leave it
Delivery.Dim = 0.15 -- seconds to go dark before going back to the machine

-- where the camera stands, from the middle of the pad on the floor, with the door on +Z. For the line it
-- follows the capsule up its chute (shared/Chute).
Delivery.Views = {
	pad = { eye = Vector3.new(-18, 8, 33), look = Vector3.new(0, 8.3, 0), fov = 46 },
}
Delivery.LineFov = 64
Delivery.Repeat = 2.2 -- how much faster the trip up the chute plays for a toy won before
Delivery.Quick = 1.7 -- and how much faster the claw sets one down on the empty pad

-- The view for a toy `tall` studs high in a claw of size `claw` (LineClaw's scale). On the pad, one that
-- the usual view would cut off is seen from further back, with room for the open claw and its top.
local PLAIN, TALLEST = 14, Config.MaxToyHeight
local ROOM = math.rad(4) -- kept free at the top, where a phone has its bar
function Delivery.view(place: string, tall: number, claw: number): { eye: Vector3, look: Vector3, fov: number }
	local view = Delivery.Views[place]
	local reach = 2.6 * claw -- how far its open arms come toward the camera, and how high over the toy
	local over = tall + 1.3 * claw
	local size = math.max(tall, claw * Config.Conveyor.ToySize) -- a claw is as big as the toy's longest side
	-- the angles above and below the horizon that have to be seen from `eye`, and how far off it is
	local function needs(eye: Vector3): (number, number, number)
		local away = Vector3.new(eye.X, 0, eye.Z).Magnitude
		local near = away - size * 0.4 -- the toy's front is closer than its middle
		return math.max(math.atan2(tall - eye.Y, near), math.atan2(over - eye.Y, away - reach)) + ROOM,
			math.atan2(eye.Y, near) + math.rad(2), away
	end
	local usual = math.rad(view.fov)
	if (needs(view.eye)) <= usual / 2 then
		return view
	end
	local eye = view.eye * (1 + 0.25 * math.clamp((size - PLAIN) / (TALLEST - PLAIN), 0, 1))
	local up, down, away = needs(eye)
	local fov = math.max(usual, up + down)
	return { eye = eye, look = Vector3.new(0, eye.Y + math.tan(up - fov / 2) * away, 0), fov = math.deg(fov) }
end

-- seconds the room is watched, from the moment the toy is let go
function Delivery.watch(place: string, full: boolean): number
	if place == "pad" then
		return if full then QueueLine.Lowered else (K.Lower + K.LetGo) / Delivery.Quick -- the claw goes off by itself
	end
	return Chute.Watch / (if full then 1 else Delivery.Repeat)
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
