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

local function bounceOut(t: number): number
	if t < 1 / 2.75 then
		return 7.5625 * t * t
	elseif t < 2 / 2.75 then
		t -= 1.5 / 2.75
		return 7.5625 * t * t + 0.75
	elseif t < 2.5 / 2.75 then
		t -= 2.25 / 2.75
		return 7.5625 * t * t + 0.9375
	end
	t -= 2.625 / 2.75
	return 7.5625 * t * t + 0.984375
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
	-- flipped up like a coin
	toss = function(p)
		return pose(0, 60 * (1 - p) - 45 * math.sin(p * math.pi), math.min(1, backOut(p)), -360 * (1 - p) ^ 2)
	end,
	rise = function(p)
		return pose(0, 70 * (1 - backOut(p)), math.min(1, p * 2.5), 0)
	end,
	spin = function(p)
		return pose(0, 0, backOut(p), 200 * (1 - p) ^ 2)
	end,
	slide = function(p)
		return pose(-110 * (1 - backOut(p)), 0, math.min(1, p * 2), -10 * (1 - p))
	end,
	-- a can landing in the tray
	bounce = function(p)
		return pose(0, -70 * (1 - bounceOut(p)), math.min(1, p * 4), 0)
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
	toss = function(g)
		return pose(30 * g, 80 * backIn(g), 1 - g * g, 180 * g * g)
	end,
	rise = function(g)
		return pose(0, 70 * backIn(g), 1 - g * g, 0)
	end,
	spin = function(g)
		return pose(0, 0, 1 - backIn(g), -220 * g * g)
	end,
	slide = function(g)
		return pose(120 * backIn(g), 0, 1 - g * g * g, 10 * g)
	end,
	bounce = function(g)
		return pose(0, -34 * math.sin(math.min(1, g * 2) * math.pi) + 40 * g * g, 1 - g * g, 8 * g)
	end,
}

PromptAnim.Names = { "pop", "drop", "toss", "rise", "spin", "slide", "bounce" }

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
	elseif name == "pulse" then
		return pose(0, 0, 1 + 0.035 * math.sin(t * 5), 0)
	elseif name == "wiggle" then
		-- a short shake every couple of seconds
		local beat = t % 2.2
		return pose(0, 0, 1, if beat < 0.45 then math.sin(beat * 28) * 4 * (1 - beat / 0.45) else 0)
	elseif name == "none" then
		return pose(0, 0, 1, 0)
	end
	return pose(0, math.sin(t * 2.6) * 4, 1, 0)
end

return PromptAnim
