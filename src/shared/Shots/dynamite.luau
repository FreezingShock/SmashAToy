--!strict
-- Boom Bundle: tumbles through the air spitting sparks, knocks on the toy, drops, bounces, swells
-- and blows. The fuse gets shorter the whole way.
local Kit = require(script.Parent.Kit)
local Parts = require(script.Parent.Parent.Models.Tools.dynamite) :: any

local FLIGHT = 0.42 -- share of the delay spent in the air before it touches the toy
local GRAVITY = 70
local MIDDLE = Vector3.new(0, 0, 0.18)
local SCALE = 1.35
local RADIUS = 7
local TIP = Vector3.new(0.24, 1.6, 0.15)

local Dynamite = {}

-- where the bundle is, and how far it has turned
local function flight(shot: Kit.Shot, t: number): (Vector3, number)
	local lands = shot.delay * FLIGHT
	if t < lands then
		return Kit.arc(shot.from, shot.to, lands, GRAVITY, t), t * 13
	end
	-- it comes back off the toy toward the thrower, and bounces on the pad if it gets there
	local since = t - lands
	local away = (shot.from - shot.to) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
	local rest = shot.floor + 0.75
	local y, up, clock = shot.to.Y, 9, since
	for _ = 1, 4 do
		local hang = (up + math.sqrt(up * up + 2 * GRAVITY * math.max(0, y - rest))) / GRAVITY
		if clock < hang then
			y = y + up * clock - GRAVITY * clock * clock / 2
			break
		end
		clock -= hang
		up = (GRAVITY * hang - up) * 0.42
		y = rest
	end
	local slow = 1 - math.exp(-since * 3)
	return Vector3.new(shot.to.X, y, shot.to.Z) + away * 2.6 * slow, lands * 13 + 5 * slow
end

local function bundle(shot: Kit.Shot, t: number): CFrame
	local at, turn = flight(shot, t)
	local face = Kit.aim(shot.from * Vector3.new(1, 0, 1), shot.to * Vector3.new(1, 0, 1))
	return CFrame.new(at) * face.Rotation * CFrame.Angles(-turn, 0, turn * 0.12)
end

-- between where it lies and where the toy breaks
local function boom(shot: Kit.Shot): Vector3
	return flight(shot, shot.delay):Lerp(shot.to, 0.6)
end

function Dynamite.at(shot: Kit.Shot, t: number): Vector3
	return (flight(shot, math.min(t, shot.delay)))
end

function Dynamite.length(shot: Kit.Shot): number
	return shot.delay + Kit.BlastTime
end

function Dynamite.frame(shot: Kit.Shot, t: number, put: Kit.Put)
	if t < shot.delay then
		local x = t / shot.delay
		-- it throbs faster and faster at the end
		local throb = Kit.ramp(x, 0.6, 1)
		local scale = SCALE * (1 + 0.16 * throb * (0.5 + 0.5 * math.sin(throb * throb * 40)))
		local cf = bundle(shot, t)
		Kit.model(put, "stick", Parts, nil, MIDDLE, cf, scale)
		put("spark", "NeonBall", cf * CFrame.new((TIP * Vector3.new(1, 1 - 0.3 * x, 1) - MIDDLE) * scale),
			Vector3.one * (0.55 + 0.2 * math.sin(t * 60)), Color3.fromRGB(255, 226, 120))
	end
	Kit.blast(put, shot, t - shot.delay, boom(shot), RADIUS)
end

function Dynamite.cues(shot: Kit.Shot): { Kit.Cue }
	local knock = shot.delay * FLIGHT
	local cues: { Kit.Cue } = {
		{ at = 0, kind = "follow", name = "fuse", id = "spark", life = shot.delay },
		{ at = 0, kind = "sound", name = "dynamite_throw" },
		{ at = knock, kind = "sound", name = "dynamite_stick" },
		{ at = knock, kind = "effect", name = "poof", position = shot.to, scale = 0.6, amount = 0.6 },
	}
	-- ticks that close up toward the bang
	for i = 1, 5 do
		table.insert(cues, { at = Kit.mix(knock, shot.delay, 1 - (1 - i / 6) ^ 1.6), kind = "sound", name = "dynamite_fuse", pitch = 1 + i * 0.11, step = i })
	end
	Kit.blastCues(cues, shot.delay, boom(shot), 1)
	return cues
end

return Dynamite
