-- The motion of the proximity prompts, as plain math. A pose is an offset in pixels, a scale and
-- a tilt in degrees. `p` runs from 0 (not there) to 1 (settled).
local PromptAnim = {}

export type Pose = { x: number, y: number, scale: number, rot: number }

local function pose(x: number, y: number, scale: number, rot: number): Pose
	return { x = x, y = y, scale = math.max(0, scale), rot = rot }
end

-- overshoots, then settles
local function backOut(t: number): number
	local u = t - 1
	return 1 + 2.7 * u * u * u + 1.7 * u * u
end

-- winds up a little before leaving
local function backIn(t: number): number
	return 2.7 * t * t * t - 1.7 * t * t
end

-- coming into range
local ENTER: { [string]: (number) -> Pose } = {
	pop = function(p)
		return pose(0, 0, backOut(p), 0)
	end,
	-- lowered like the claw, still swinging as it arrives
	drop = function(p)
		return pose(0, -90 * (1 - backOut(p)), math.min(1, p * 3), 14 * (1 - p) * math.sin(p * 9))
	end,
	-- a third of a turn: more than that moved its corners 40 pixels a frame, which reads as stutter at 60 fps
	spin = function(p)
		return pose(0, 0, backOut(p), 120 * (1 - p) ^ 2)
	end,
}

-- walking away: `g` runs from 0 (settled) to 1 (gone)
local EXIT: { [string]: (number) -> Pose } = {
	pop = function(g)
		return pose(0, -12 * g, 1 - backIn(g), 0)
	end,
	-- yanked back up by the cable
	drop = function(g)
		return pose(0, -100 * backIn(g), 1 - g * g * g, -10 * g * math.sin(g * 8))
	end,
	spin = function(g)
		return pose(0, 0, 1 - backIn(g), -90 * g * g)
	end,
}

PromptAnim.Names = { "pop", "drop", "spin" }

function PromptAnim.enter(name: string, p: number): Pose
	p = math.clamp(p, 0, 1)
	if p >= 1 then
		return pose(0, 0, 1, 0)
	end
	return (ENTER[name] or ENTER.pop)(p)
end

function PromptAnim.exit(name: string, p: number): Pose
	p = math.clamp(p, 0, 1)
	if p <= 0 then
		return pose(0, 0, 0, 0)
	end
	return (EXIT[name] or EXIT.pop)(1 - p)
end

-- small movement while it waits for you
function PromptAnim.idle(name: string, t: number): Pose
	if name == "swing" then
		return pose(math.sin(t * 2) * 3, 0, 1, math.sin(t * 2) * 2.5)
	end
	return pose(0, math.sin(t * 2.6) * 4, 1, 0)
end

return PromptAnim
