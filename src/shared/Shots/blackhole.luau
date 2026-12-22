--!strict
-- Pocket Black Hole: a dark ball is thrown to the toy and opens. Rings spin up, blocks are dragged
-- off in spirals and swallowed, then it snaps shut.
local Kit = require(script.Parent.Kit)

local VOID, VIOLET, PINK = Color3.fromRGB(10, 6, 24), Color3.fromRGB(150, 84, 255), Color3.fromRGB(255, 110, 230)
local FLY = 0.24 -- share of the delay it is in the air
local SNAP = 0.45 -- seconds after the hit
local TILT = CFrame.Angles(math.rad(24), 0, math.rad(14))

local Blackhole = {}

local function size(shot: Kit.Shot): number
	return math.clamp(math.max(shot.half.X, shot.half.Z) * 0.75, 2.4, 6)
end

function Blackhole.length(shot: Kit.Shot): number
	return shot.delay + SNAP
end

function Blackhole.frame(shot: Kit.Shot, t: number, put: Kit.Put)
	local d, big = shot.delay, size(shot)
	local opens = d * FLY
	if t < opens then
		local at = Kit.arc(shot.from, shot.to, opens, 40, t)
		put("void", "Ball", CFrame.new(at), Vector3.one, VOID)
		put("halo", "NeonBall", CFrame.new(at), Vector3.one * 1.35, VIOLET, 0.65)
		return
	end
	local since = t - d
	local open = Kit.out(Kit.ramp(t, opens, d * 0.75))
	-- the last breath: it swells, then falls in on itself
	local shut = if since < 0 then 1 else math.max(0, 1 + 0.25 * math.sin(math.min(1, since / 0.12) * math.pi) - Kit.ramp(since, 0.1, 0.24))
	local wide = big * open * shut
	local center = CFrame.new(shot.to)
	if wide > 0.05 then
		local wobble = 1 + 0.03 * math.sin(t * 30)
		put("void", "Ball", center, Vector3.one * wide * wobble, VOID)
		put("halo", "NeonBall", center, Vector3.one * wide * 1.18, VIOLET, 0.86)
		put("halo2", "NeonBall", center, Vector3.one * wide * 1.5, VIOLET, 0.94)
		-- two rings of glowing blocks, turning at different speeds
		for ring = 1, 2 do
			local n = Kit.count(shot, if ring == 1 then 16 else 22)
			local r = wide * (if ring == 1 then 0.95 else 1.4)
			for i = 1, n do
				local a = i / n * math.pi * 2 + t * (if ring == 1 then 9 else 5.5)
				local thin = 0.35 + 0.65 * (((i * 5) % n) / n)
				put("ring" .. ring .. "_" .. i, "Neon", center * TILT * CFrame.Angles(0, -a, 0) * CFrame.new(r, 0, 0),
					Vector3.new(wide * 0.13 * thin, 0.12, r * 6.6 / n), if ring == 1 then PINK:Lerp(Color3.new(1, 1, 1), thin * 0.4) else VIOLET, 0.1 + 0.45 * (1 - thin))
			end
		end
	end
	-- blocks torn off the toy, faster and longer the closer they get
	local bits = shot.bits
	local n = if #bits > 0 then Kit.count(shot, 26) else 0
	for i = 1, n do
		local bit = bits[(i - 1) % #bits + 1]
		local born = Kit.mix(opens, d * 0.86, (i - 1) / n)
		local x = (t - born) / (d * 0.42)
		if x > 0 and x < 1 then
			local away = center:PointToObjectSpace(bit.at)
			away = if away.Magnitude < 1 then Kit.direction(i, n) * big else away
			local pull = 1 - x ^ 2.4
			local at = (center * CFrame.Angles(0, -x * x * 7, 0) * (away * pull))
			local next = (center * CFrame.Angles(0, -(x + 0.03) ^ 2 * 7, 0) * (away * (1 - math.min(1, x + 0.03) ^ 2.4)))
			local s = 0.95 * (1 - 0.7 * x)
			put("bit" .. i, "Plastic", Kit.aim(at, next), Vector3.new(s, s, s * (1 + 2.6 * x * x)), bit.color)
		end
	end
	if since > 0.16 and since < SNAP then
		local x = Kit.ramp(since, 0.16, SNAP)
		put("snap", "NeonBall", center, Vector3.one * big * (0.3 + 2.2 * Kit.out(x)), PINK, Kit.mix(if shot.calm then 0.85 else 0.5, 1, x))
	end
end

function Blackhole.cues(shot: Kit.Shot): { Kit.Cue }
	local d = shot.delay
	local opens = d * FLY
	local cues: { Kit.Cue } = {
		{ at = 0, kind = "sound", name = "ping", pitch = 0.9 },
		{ at = opens, kind = "effect", name = "void_open", position = shot.to },
		{ at = opens, kind = "follow", name = "void_pull", id = "void", life = d - opens, scale = size(shot) / 3 },
		{ at = d, kind = "shake", amount = 1.2 },
		{ at = d + 0.16, kind = "effect", name = "void_snap", position = shot.to, scale = size(shot) / 3 },
		{ at = d + 0.16, kind = "light", position = shot.to, color = VIOLET, range = 26, bright = 4, life = 0.4 },
		{ at = d + 0.16, kind = "sound", name = "smash", pitch = 0.18 },
	}
	-- a drone that climbs until it shuts
	for i = 0, 7 do
		table.insert(cues, { at = Kit.mix(opens, d, i / 8), kind = "sound", name = "ping", pitch = 0.3 + i * 0.05 })
	end
	return cues
end

return Blackhole
