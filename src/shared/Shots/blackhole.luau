--!strict
-- Pocket Black Hole: a seed is thrown to the toy and tears open. A ball of nothing with a ring of bent
-- light round it, a disc that runs from white-hot to blue, sparks racing round it and light pouring
-- out of its poles. Blocks are pulled off the toy, stretched, set alight and swallowed. Then it
-- falls in on itself and lets go of every color at once.
local Kit = require(script.Parent.Kit)

local rgb = Color3.fromRGB
local VOID, HOT = Color3.new(0, 0, 0), rgb(255, 240, 206)
-- the disc from the inside out, as gas that falls in really glows: hottest in the middle
local BANDS = Kit.faded({
	rgb(255, 250, 232), rgb(255, 226, 150), rgb(255, 176, 74), rgb(255, 116, 62), rgb(255, 76, 130), rgb(236, 74, 220), rgb(150, 88, 255), rgb(84, 130, 255), rgb(70, 214, 255),
})
-- CRYSTAL has no white-hot middle: there, all of it is light through a gem
local GEM = { rgb(255, 176, 40), rgb(255, 120, 20), rgb(255, 60, 60), rgb(255, 36, 170), rgb(200, 40, 240), rgb(144, 60, 255), rgb(60, 90, 255), rgb(0, 206, 255), rgb(0, 232, 140) }
local function bandsOf(shot: Kit.Shot): { Color3 }
	return if shot.tier == 4 then GEM else BANDS(shot)
end
local HELD = Vector3.new(0, 2.2, 0) -- the middle of the hole on its stick (Models/Tools)
local FLY = 0.24 -- share of the delay it is in the air
local CRUNCH = 0.2 -- seconds after the hit until it is a point
local SNAP = 1.15 -- and until the last spark is gone
local TILT = CFrame.Angles(math.rad(30), 0, math.rad(20))

local Blackhole = {}

local function size(shot: Kit.Shot): number
	return math.clamp(math.max(shot.half.X, shot.half.Z) * 0.75, 2.4, 6)
end

-- it opens in the air in front of the toy, clear of the pad, so that all of it is seen
local function heart(shot: Kit.Shot): Vector3
	local big = size(shot)
	local back = (shot.from - shot.to) * Vector3.new(1, 0, 1)
	local out = if back.Magnitude > 0.1 then back.Unit * math.min(big * 0.95, back.Magnitude * 0.5) else Vector3.zero
	return Vector3.new(shot.to.X, math.max(shot.to.Y + big * 0.12, shot.floor + big * 0.95), shot.to.Z) + out
end

function Blackhole.length(shot: Kit.Shot): number
	return shot.delay + SNAP
end

function Blackhole.at(shot: Kit.Shot, t: number): Vector3
	return if t < shot.delay * FLY then Kit.arc(shot.from, heart(shot), shot.delay * FLY, 40, t) else heart(shot)
end

-- the hole and everything that turns round it, `wide` across
local function hole(shot: Kit.Shot, t: number, put: Kit.Put, at: Vector3, wide: number, bright: number)
	local bands = bandsOf(shot)
	local center = CFrame.new(at)
	local tilt = center * TILT * CFrame.Angles(math.sin(t * 2.2) * 0.07, 0, math.cos(t * 1.7) * 0.07)
	local dim = 1 - bright
	put("void", "NeonBall", center, Vector3.one * wide, VOID)
	-- light bent round it: a thin white ring, and the far side of the disc seen over the top
	Kit.sheet(put, "photon", "Halo", at, wide * 1.3, HOT, dim)
	Kit.sheet(put, "photon2", "Halo", at, wide * 1.42, bands[4], 0.3 + dim)
	Kit.sheet(put, "lens", "Halo", at, wide * 1.72, bands[5], 0.4 + dim * 0.6)
	Kit.sheet(put, "haze", "Glow", at, wide * 4.6, bands[7], Kit.calm(shot, 0.6 + dim * 0.5))
	-- the disc
	local n = #bands
	for i, color in bands do
		local breathe = 1 + 0.02 * math.sin(t * 9 + i)
		Kit.flat(put, "band" .. i, "Ring", tilt, wide * (1.42 + (i - 1) * 0.31) * breathe, color, math.min(0.95, 0.12 + (i / n) ^ 2 * 0.35 + dim * 0.6))
	end
	-- hot lumps in it: the closer in, the faster round, and longer for it
	local lumps = Kit.count(shot, 20)
	for i = 1, lumps do
		local x = (i - 0.5) / lumps
		local r = wide * Kit.mix(0.74, 1.72, x)
		local a = i * 2.39996 - t * 15 / (r / wide) ^ 1.5
		local color = bands[math.clamp(1 + math.floor(x * n), 1, n)]
		put("lump" .. i, "Neon", tilt * CFrame.Angles(0, a, 0) * CFrame.new(r, 0.03 * wide * math.sin(i * 5 + t * 6), 0),
			Vector3.new(wide * 0.045, wide * 0.04, wide * Kit.mix(0.55, 0.2, x)), color, 0.05 + dim * 0.6)
	end
	-- arms of light winding in to the disc
	local arms = if t < shot.delay + 0.08 then Kit.count(shot, 7) else 0
	for i = 1, arms do
		local a, x = i / arms * math.pi * 2, (t * 1.7 + i * 0.37) % 1
		local function where(s: number): Vector3
			local r = wide * Kit.mix(3.3, 1.1, s)
			local turn = a - t * 2.2 - s * 2.4
			return tilt * Vector3.new(math.cos(turn) * r, wide * 0.35 * (1 - s) * math.sin(i * 2.1), -math.sin(turn) * r)
		end
		Kit.ray(put, "arm" .. i, where(math.max(0, x - 0.16)), where(math.min(1, x + 0.1)), wide * 0.26 * math.sin(math.pi * x), bands[n - i % 6], 0.1 + dim + 0.4 * (1 - x))
	end
	-- light out of the poles
	for i, s in { 1, -1 } do
		local long = wide * (1.9 + 0.25 * math.sin(t * 23 + i)) * bright
		local up = tilt.UpVector * s
		Kit.ray(put, "jet" .. i, at + up * wide * 0.3, at + up * long * 1.5, wide * 0.55, bands[7], 0.15 + dim)
		Kit.ray(put, "jetcore" .. i, at + up * wide * 0.35, at + up * long * 1.2, wide * 0.2, Kit.WHITE, 0.05 + dim)
	end
end

function Blackhole.frame(shot: Kit.Shot, t: number, put: Kit.Put)
	local d, big = shot.delay, size(shot)
	local bands = bandsOf(shot)
	local main, second = Kit.tints(shot, bands[7], bands[9], HOT)
	local opens, middle = d * FLY, heart(shot)
	if t < opens then
		-- the hole off its stick, already pulling light in, with a tail of colors
		local at = Blackhole.at(shot, t)
		local parts, face = Kit.parts("blackhole", shot), Kit.aim(shot.from * Vector3.new(1, 0, 1), shot.to * Vector3.new(1, 0, 1)).Rotation
		Kit.model(put, "orb", parts, "orb", HELD, CFrame.new(at) * face, 1)
		Kit.model(put, "ring", parts, "ring", HELD, CFrame.new(at) * face * CFrame.Angles(0, t * 14, 0), 1)
		Kit.sheet(put, "haze", "Glow", at, 4.4, main, 0.45)
		for i = 1, 6 do
			local a, b = t - (i - 1) * 0.022, t - i * 0.022
			if b > 0 then
				Kit.ray(put, "tail" .. i, Blackhole.at(shot, b), Blackhole.at(shot, a), 1.3 * (1 - i / 8), bands[i + 3], 0.1 + i * 0.1)
			end
		end
		return
	end
	local since = t - d
	local open = Kit.out(Kit.ramp(t, opens, d * 0.62))
	-- it tears open past its size and settles, and swells before it falls in on itself
	open *= 1 + 0.3 * math.sin(math.pi * Kit.ramp(t, opens, d * 0.7))
	local shut = if since < 0 then 1 else math.max(0, 1 + 0.35 * math.sin(math.min(1, since / 0.1) * math.pi) - Kit.ramp(since, 0.07, CRUNCH) ^ 2)
	local wide = big * open * shut
	if wide > 0.06 then
		hole(shot, t, put, middle, wide, math.min(1, open))
		-- waves of space falling in along the pad
		for i = 1, if since < 0.1 then 2 else 0 do
			local x = (t * 2.6 + i / 2) % 1
			Kit.flat(put, "fall" .. i, "Ring", CFrame.new(middle.X, shot.floor + 0.2 + i * 0.05, middle.Z), big * 6 * (1 - x) ^ 1.3, if i == 1 then main else second, 1 - 0.75 * math.sin(x * math.pi))
		end
	end
	-- the rip that opens it
	local rip = Kit.ramp(t, opens, opens + 0.3)
	if rip > 0 and rip < 1 then
		Kit.sheet(put, "rip", "Flare", middle, big * 3.2 * (1 - rip * 0.4), main:Lerp(Kit.WHITE, 0.5), Kit.calm(shot, 0.2 + 0.8 * rip))
		Kit.sheet(put, "ripring", "Wave", middle, big * 5 * Kit.out(rip), main, rip)
	end
	-- blocks torn off the toy: faster, longer and hotter the closer they get
	local bits = shot.bits
	local n = if #bits > 0 then Kit.count(shot, 26) else 0
	for i = 1, n do
		local bit = bits[(i - 1) % #bits + 1]
		local born = Kit.mix(opens, d * 0.9, (i - 1) / n)
		local x = (t - born) / (d * 0.46)
		if x > 0 and x < 1 and since < CRUNCH then
			local from = CFrame.new(middle)
			local away = from:PointToObjectSpace(bit.at)
			away = if away.Magnitude < 1 then Kit.direction(i, n) * big else away
			local function where(s: number): Vector3
				return from * CFrame.Angles(0, -s * s * 8, 0) * (away * (1 - math.min(1, s) ^ 2.4))
			end
			local at = where(x)
			local s = 0.95 * (1 - 0.72 * x)
			local heat = Kit.ramp(x, 0.45, 0.9)
			put("bit" .. i, if heat > 0.35 then "Neon" else "Plastic", Kit.aim(at, where(x + 0.03)), Vector3.new(s, s, s * (1 + 4.5 * x * x)), bit.color:Lerp(bands[2 + i % 4], heat))
		end
	end
	if since < 0.12 then
		return
	end
	-- it lets go: a star, rings of every color one after the other, and sparks that hang and fade
	local after = since - CRUNCH + 0.04
	local x = Kit.ramp(after, 0, 0.34)
	if x > 0 and x < 1 then
		Kit.sheet(put, "nova", "Flare", middle, big * (1.4 + 4.4 * Kit.out(x)), bands[5], Kit.calm(shot, 0.1 + 0.9 * x))
		Kit.sheet(put, "novaglow", "Flash", middle, big * (2.6 + 5 * Kit.out(x)), bands[7], Kit.calm(shot, 0.45 + 0.55 * x))
		put("novaheart", "NeonBall", CFrame.new(middle), Vector3.one * big * (0.25 + 0.35 * Kit.out(x)), Kit.WHITE, Kit.mix(if shot.calm then 0.8 else 0, 1, x))
	end
	Kit.spikes(put, shot, "burst", after, middle, big * 1.6, 9, 0.42, bands[3], bands[6], TILT)
	for i = 1, 6 do
		local y = Kit.ramp(after, (i - 1) * 0.045, 0.5 + (i - 1) * 0.045)
		if y > 0 and y < 1 then
			local wideNow = big * (0.6 + 6.4 * Kit.out(y))
			local color = bands[1 + i]
			if i % 2 == 0 then
				Kit.sheet(put, "wave" .. i, "Wave", middle, wideNow, color, 0.05 + 0.95 * y ^ 1.4)
			else
				Kit.flat(put, "wave" .. i, "Ring", CFrame.new(middle) * TILT, wideNow * 1.25, color, 0.05 + 0.95 * y ^ 1.4)
			end
		end
	end
	local sparks = Kit.count(shot, 34)
	for i = 1, sparks do
		local life = 0.6 + 0.32 * Kit.rand(shot.seed, i)
		local y = Kit.ramp(after, 0, life)
		if y > 0 and y < 1 then
			local way = TILT * Kit.direction(i, sparks)
			local far = big * (1.6 + 2.6 * Kit.rand(shot.seed, i + 40)) * Kit.out(y)
			-- they still turn with the disc as they fly
			local spot = middle + CFrame.Angles(0, -1.6 * Kit.out(y), 0) * (way * far) - Vector3.new(0, 1.5 * y * y, 0)
			local s = big * 0.1 * (1 - y ^ 2) * (0.6 + 0.7 * Kit.rand(shot.seed, i + 80))
			put("spark" .. i, "Neon", Kit.aim(spot, spot + way) * CFrame.Angles(0, 0, i), Vector3.new(math.max(s, 0.05), math.max(s, 0.05), math.max(s * (1 + 5 * (1 - y)), 0.05)), bands[i % #bands + 1])
		end
	end
end

function Blackhole.cues(shot: Kit.Shot): { Kit.Cue }
	local bands = bandsOf(shot)
	local d = shot.delay
	local opens, middle = d * FLY, heart(shot)
	local big = size(shot) / 3
	local cues: { Kit.Cue } = {
		{ at = 0, kind = "sound", name = "blackhole_throw" },
		{ at = opens, kind = "effect", name = "void_open", position = middle, color = bands[7], accent = bands[5] },
		{ at = opens, kind = "follow", name = "void_pull", id = "void", life = d - opens, scale = big },
		{ at = opens, kind = "light", position = middle, color = bands[7], range = 24, bright = 1.6, life = d - opens },
		{ at = opens, kind = "shake", amount = 0.4 },
		{ at = d + 0.16, kind = "effect", name = "void_snap", position = middle, scale = big, color = bands[6], accent = bands[9] },
		{ at = d + 0.16, kind = "light", position = middle, color = bands[6], range = 30, bright = 3, life = 0.6 },
		{ at = d + 0.16, kind = "sound", name = "blackhole_snap" },
		{ at = d + 0.16, kind = "shake", amount = 1.2 },
	}
	-- a drone that climbs until it shuts
	for i = 0, 7 do
		table.insert(cues, { at = Kit.mix(opens, d, i / 8), kind = "sound", name = "blackhole_hum", pitch = 1 + i * 0.17, step = i + 1 })
	end
	return Kit.color(cues, bands[7], bands[5])
end

return Blackhole
