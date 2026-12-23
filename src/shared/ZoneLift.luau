--!strict
-- How a worker's own claw brings its next toy: down into the pit, up with the toy, across, and onto the
-- little pad, where the toy grows to full size. Pure; the server only waits for Seconds to pass, and
-- client/ZoneClaws draws it. Lengths are studs from the middle of the zone on the floor.
local ZoneLift = {}

ZoneLift.Pit = Vector3.new(-4.2, 0, -0.6) -- the middle of the pit
ZoneLift.Pad = Vector3.new(1.6, 0.8, -0.6) -- the middle of the pad's top
ZoneLift.Rail = 12 -- the claw's rail
ZoneLift.Small = 0.55 -- how big the toy is in the claw
ZoneLift.Seconds = 3.2

local HIGH = 9.6 -- the claw's head while it waits and travels
local DEEP = -3.4 -- the toy's floor at the bottom of the pit
local DOWN, GRAB, UP, OVER, LAND, FREE = 0.7, 0.95, 1.65, 2.3, 2.8, 3 -- when each step ends

export type Moment = {
	x: number, -- the claw and the toy, along the rail
	head: number, -- height of the claw's head
	open: number, -- its fingers, 0 to 1
	floor: number, -- height of the toy's floor
	scale: number, -- of the toy
	seen: boolean, -- false while the toy is still down in the dark
}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function between(from: number, to: number, t: number): number
	return from + (to - from) * t
end

-- `tall` is the toy's full height. Before 0 and after Seconds the claw waits over the pit.
function ZoneLift.at(t: number, tall: number): Moment
	local pit, pad = ZoneLift.Pit.X, ZoneLift.Pad.X
	local small = tall * ZoneLift.Small
	local gap = 0.7 -- from the top of the toy to the claw's head
	local low = DEEP + small + gap
	local carried = HIGH - small - gap -- the toy's floor while it hangs up at the rail
	if t <= 0 or t >= ZoneLift.Seconds then
		return { x = pit, head = HIGH, open = 1, floor = ZoneLift.Pad.Y, scale = 1, seen = t > 0 }
	elseif t < GRAB then
		local along = smooth(t / DOWN)
		return { x = pit, head = between(HIGH, low, along), open = 1 - smooth((t - DOWN) / (GRAB - DOWN)), floor = DEEP, scale = ZoneLift.Small, seen = false }
	elseif t < UP then
		local head = between(low, HIGH, smooth((t - GRAB) / (UP - GRAB)))
		return { x = pit, head = head, open = 0, floor = head - gap - small, scale = ZoneLift.Small, seen = true }
	elseif t < OVER then
		return { x = between(pit, pad, smooth((t - UP) / (OVER - UP))), head = HIGH, open = 0, floor = carried, scale = ZoneLift.Small, seen = true }
	elseif t < LAND then
		-- let go: it drops and grows, faster and faster
		local along = (t - OVER) / (LAND - OVER)
		return { x = pad, head = HIGH, open = smooth(along * 3), floor = between(carried, ZoneLift.Pad.Y, along * along), scale = between(ZoneLift.Small, 1, along), seen = true }
	end
	local back = smooth((t - LAND) / (ZoneLift.Seconds - LAND))
	-- a small squash as it lands
	local squash = 1 - 0.08 * math.sin(math.clamp((t - LAND) / (FREE - LAND), 0, 1) * math.pi)
	return { x = between(pad, pit, back), head = HIGH, open = 1, floor = ZoneLift.Pad.Y, scale = squash, seen = true }
end

return ZoneLift
