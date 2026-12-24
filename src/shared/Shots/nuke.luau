--!strict
-- Mini Nuke: tossed up out of sight while a target closes in on the pad, then it drops nose first and
-- a mushroom cloud of blocks climbs over the toy.
local Kit = require(script.Parent.Kit)

local MIDDLE = Vector3.new(0, 1.9, 0)
local UP, FALL = 0.2, 0.52 -- shares of the delay: gone from sight, and coming down
local HIGH = 60
local SCALE = 3
local CLOUD = 2.9 -- seconds the cloud lasts
local RED = Color3.fromRGB(255, 60, 60)
local GREYED = Kit.grey(RED)
local rgb = Color3.fromRGB

local Nuke = {}

-- it lands on the middle of the toy: the blast is far bigger than any aim
local function ground(shot: Kit.Shot): Vector3
	return Vector3.new(shot.center.X, shot.floor, shot.center.Z)
end

local function tall(shot: Kit.Shot): number
	return math.clamp(shot.half.Y * 2 + 9, 15, 26)
end

-- tossed up, out of sight, and down onto the toy
function Nuke.at(shot: Kit.Shot, t: number): Vector3
	local d = shot.delay
	local low = Vector3.new(shot.center.X, shot.center.Y + shot.half.Y, shot.center.Z)
	local high = low + Vector3.new(0, HIGH, 0)
	if t < d * UP then
		return shot.from:Lerp(high, (t / (d * UP)) ^ 2)
	end
	return low:Lerp(high, 1 - Kit.ramp(t, d * FALL, d) ^ 1.7)
end

function Nuke.length(shot: Kit.Shot): number
	return shot.delay + CLOUD
end

-- Nate wants this blast as bright as it is, so at CRYSTAL it keeps the pale colors the others gave up (Kit.tints)
local function cloud(shot: Kit.Shot, t: number, put: Kit.Put)
	local base = ground(shot)
	local high, tier = tall(shot), shot.tier or 0
	local main, second, hot = Kit.tints(shot, rgb(255, 170, 60), rgb(255, 84, 46), rgb(255, 248, 214))
	local fade = 1 - Kit.ramp(t, CLOUD * 0.62, CLOUD) ^ 1.4
	local low = CFrame.new(base + Vector3.new(0, 0.3, 0))
	-- the flash, twice, as a real one: white, a breath, then the fire
	local flash = Kit.ramp(t, 0, 0.5)
	if flash < 1 then
		local blink = if shot.calm then 0 else 0.35 * math.max(0, math.sin(flash * math.pi * 3))
		Kit.sheet(put, "flash", "Flash", base + Vector3.new(0, 4, 0), 20 + 36 * Kit.out(flash), second, Kit.calm(shot, math.min(1, 0.05 + 0.95 * flash + blink)))
		Kit.sheet(put, "star", "Flare", base + Vector3.new(0, 4, 0), 16 + 30 * Kit.out(flash), hot, Kit.calm(shot, flash))
		put("dome", "NeonBall", CFrame.new(base + Vector3.new(0, 2, 0)), Vector3.one * (6 + 30 * Kit.out(flash)), main, Kit.mix(if shot.calm then 0.88 else 0.72, 1, flash))
	end
	local rise = Kit.out(Kit.ramp(t, 0, 1.15))
	local top = base + Vector3.new(0, high * rise, 0)
	-- fire light inside the cloud, dying down
	local heat = 1 - Kit.ramp(t, 0.3, CLOUD * 0.85)
	local throb = if shot.calm then 0 else 0.06 * math.sin(t * 17)
	Kit.sheet(put, "capglow", "Flash", top, 34 * rise, second, Kit.calm(shot, 1 - 0.55 * heat + throb))
	Kit.sheet(put, "capcore", "Flash", top - Vector3.new(0, 2.5, 0), 17 * rise, main, Kit.calm(shot, 1 - 0.6 * heat + throb))
	Kit.sheet(put, "footglow", "Glow", base + Vector3.new(0, 2, 0), 20, main, Kit.calm(shot, 1 - 0.7 * heat))
	Kit.flat(put, "scorch", "Pool", low, 34, second, Kit.calm(shot, 1 - 0.75 * heat))
	-- a pillar of fire up the middle, and it goes off twice more up there
	Kit.ray(put, "pillar", base - Vector3.new(0, 3, 0), top + Vector3.new(0, 3, 0), 11 * rise, second, Kit.calm(shot, 1 - 0.75 * heat))
	Kit.ray(put, "pillarcore", base - Vector3.new(0, 2, 0), top, 5 * rise, hot, Kit.calm(shot, 1 - 0.7 * heat))
	Kit.spikes(put, shot, "spike", t, base + Vector3.new(0, 4, 0), 15, 10, 0.42, main, second)
	for i = 1, Kit.count(shot, 3) do
		local x = Kit.ramp(t, 0.45 + i * 0.24, 0.85 + i * 0.24)
		if x > 0 and x < 1 then
			local a = i * 2.1 + shot.seed
			local spot = top + Vector3.new(math.cos(a) * 6, 1, math.sin(a) * 6)
			Kit.sheet(put, "again" .. i, "Flash", spot, 11 + 9 * Kit.out(x), if i == 2 then second else main, Kit.calm(shot, 0.15 + 0.85 * x))
			if shot.detail > 0.6 then
				Kit.sheet(put, "againstar" .. i, "Flare", spot, 7 + 10 * Kit.out(x), hot, Kit.calm(shot, 0.1 + 0.9 * x))
			end
			Kit.sheet(put, "againring" .. i, "Wave", spot, 4 + 20 * Kit.out(x), if i == 2 then main else second, 0.1 + 0.9 * x)
		end
	end
	-- the stem, always climbing, wide at the foot
	local stem = Kit.count(shot, 18)
	for i = 1, stem do
		local x = (i / stem + t * 0.55) % 1
		local a = i * 2.4 + t * 2.2 + x * 2
		local r = 1.3 + 2.6 * (1 - x) ^ 3
		local color, look = Kit.fire(math.clamp(0.06 + t * 0.16 + (x - 0.5) * 0.2 + 0.12 * Kit.rand(shot.seed, i + 5), 0, 0.98), tier, true)
		put("stem" .. i, look, CFrame.new(base + Vector3.new(math.cos(a) * r, x * high * rise, math.sin(a) * r)) * Kit.tumble(shot.seed, i, t * 0.4),
			Vector3.one * math.max(0.05, 3 * math.min(1, t * 8) * fade), color)
	end
	-- the cap: blocks rolling up the middle, over the top and down the outside, hot where they come up
	local cap = Kit.count(shot, 36)
	local ring, thick = 5.8 * rise, 3 * rise
	for i = 1, cap do
		local a = i * 2.39996 + t * 0.35
		local roll = i * 1.7 - t * 3.6
		local r = ring + math.cos(roll) * thick
		local cool = math.clamp(0.02 + t * 0.15 + 0.3 * (0.5 + 0.5 * math.cos(roll)) + 0.12 * Kit.rand(shot.seed, i + 9), 0, 0.98)
		local color, look = Kit.fire(cool, tier, true)
		put("cap" .. i, look, CFrame.new(top + Vector3.new(math.cos(a) * r, math.sin(roll) * thick, math.sin(a) * r)) * Kit.tumble(shot.seed, i + 30, t * 0.4),
			Vector3.one * math.max(0.05, (2.3 + 1.4 * Kit.rand(shot.seed, i)) * math.min(1, t * 6) * fade), color)
	end
	if t < 1.1 then
		local color, look = Kit.fire(math.min(0.98, 0.03 + t * 0.45), tier, true)
		put("crown", if look == "Neon" then "NeonBall" else "Ball", CFrame.new(top + Vector3.new(0, 1, 0)), Vector3.one * math.max(0.05, 9 * rise * (1 - (t / 1.1) ^ 3)), color)
	end
	-- a belt of light turning round the cap
	for i = 1, Kit.count(shot, 2) do
		local tilt = CFrame.new(top) * CFrame.Angles(0, t * (if i == 1 then 1.1 else -0.8), 0) * CFrame.Angles(math.rad(7 * i), 0, 0)
		Kit.flat(put, "belt" .. i, "Ring", tilt, (21 + 4 * i) * rise, if i == 1 then main else second, 1 - 0.8 * heat)
	end
	-- rings of cloud: one slides down the stem, one is pushed out over the cap
	local collar = Kit.ramp(t, 0.25, 1.5)
	if collar > 0 and collar < 1 then
		Kit.flat(put, "collar", "Ring", CFrame.new(base + Vector3.new(0, high * rise * Kit.mix(0.7, 0.4, collar), 0)), 8 + 16 * Kit.out(collar), hot, 0.2 + 0.8 * collar)
		Kit.flat(put, "collar2", "Ring", CFrame.new(top + Vector3.new(0, 3, 0)), 10 + 24 * Kit.out(collar), main, 0.25 + 0.75 * collar)
	end
	-- shock waves along the pad, one behind the other, and dust with the first
	for i = 1, 4 do
		local x = Kit.ramp(t, (i - 1) * 0.13, 0.8 + (i - 1) * 0.13)
		if x > 0 and x < 1 then
			Kit.flat(put, "wave" .. i, "Ring", low * CFrame.new(0, i * 0.06, 0), 8 + 58 * Kit.out(x), if i == 1 then hot elseif i % 2 == 0 then main else second, 0.02 + 0.98 * x ^ 1.5)
		end
	end
	local wave = Kit.ramp(t, 0, 0.4)
	if wave < 1 then
		Kit.sheet(put, "front", "Wave", base + Vector3.new(0, 4, 0), 10 + 60 * Kit.out(wave), hot, 0.1 + 0.9 * wave)
	end
	local n = Kit.count(shot, 13)
	local x = Kit.ramp(t, 0, 0.9)
	if x < 1 then
		for i = 1, n do
			local a = i / n * math.pi * 2
			local s = 2.6 * (1 - x) + 0.05
			put("dust" .. i, "Plastic", CFrame.new(base + Vector3.new(math.cos(a), 0, math.sin(a)) * (3 + 20 * Kit.out(x)) + Vector3.new(0, s / 2, 0)) * CFrame.Angles(0, a * 5, 0), Vector3.one * s, rgb(246, 214, 190), 0.15 + 0.5 * x)
		end
	end
	-- burning lumps thrown out of the middle, then embers sinking out of the cap
	Kit.debris(put, shot, "lump", t, base + Vector3.new(0, 3, 0), 7, 7, 1.2, main, second)
	local embers = Kit.count(shot, 14)
	for i = 1, embers do
		local y = Kit.ramp(t, 0.9 + 0.5 * Kit.rand(shot.seed, i + 300), CLOUD)
		if y > 0 and y < 1 then
			local a = i * 2.39996
			local r = 4 + 8 * Kit.rand(shot.seed, i + 310)
			local spot = base + Vector3.new(math.cos(a + y) * r, high * (1 - 0.75 * y), math.sin(a + y) * r)
			put("ember" .. i, "Neon", CFrame.new(spot) * Kit.tumble(shot.seed, i, t), Vector3.one * 0.5 * (1 - y) + Vector3.one * 0.05, Kit.pick(shot, i, main, hot))
		end
	end
end

function Nuke.frame(shot: Kit.Shot, t: number, put: Kit.Put)
	shot.pale = true
	local d = shot.delay
	local red = if (shot.tier or 0) == 0 then GREYED else RED
	local main, second, hot = Kit.tints(shot, rgb(255, 170, 60), rgb(255, 84, 46), rgb(255, 248, 214))
	if t < d * UP then
		local x = t / (d * UP)
		Kit.model(put, "bomb", Kit.parts("nuke", shot), "bomb", MIDDLE, CFrame.new(Nuke.at(shot, t)) * CFrame.Angles(0, x * 6, 0), 1 + (SCALE - 1) * x)
	elseif t >= d * FALL and t < d then
		local cf = CFrame.new(Nuke.at(shot, t)) * CFrame.Angles(0, t * 3, 0) * CFrame.Angles(math.pi + 0.12 * math.sin(t * 11), 0, 0)
		Kit.model(put, "bomb", Kit.parts("nuke", shot), "bomb", MIDDLE, cf, SCALE)
		-- it glows with the speed: a flame off its tail and the air burning round its nose
		local up = Vector3.yAxis
		put("tail", "NeonBall", cf * CFrame.new(0, -5.2, 0), Vector3.one * (1.1 + 0.3 * math.sin(t * 70)), main, 0.1)
		Kit.ray(put, "streak", cf.Position + up * 34, cf.Position + up * 2, 5, second, 0.1)
		Kit.ray(put, "streakCore", cf.Position + up * 22, cf.Position + up * 3, 2.2, hot, 0)
		local near = Kit.ramp(t, d * 0.75, d)
		Kit.sheet(put, "nose", "Flash", cf * Vector3.new(0, 4.4, 0), 7 + 5 * near, main, Kit.calm(shot, 0.65 - 0.4 * near))
	end
	if t < d then
		-- the target: a ring of blocks that closes in, and four arms that turn
		local x = t / d
		local around = math.max(shot.half.X, shot.half.Z)
		local r = around * Kit.mix(2.6, 1.15, Kit.out(x)) + 1
		local beat = 0.5 + 0.5 * math.cos(t * math.pi * 2 * 2)
		local clear = if shot.calm then 0.35 else 0.1 + 0.4 * beat
		local floor = CFrame.new(ground(shot) + Vector3.new(0, 0.12, 0))
		local n = 14
		for i = 1, n do
			put("ring" .. i, "Neon", floor * CFrame.Angles(0, i / n * math.pi * 2 + t, 0) * CFrame.new(r, 0, 0), Vector3.new(0.5, 0.12, r * 4.1 / n), red, clear)
		end
		for i = 1, 4 do
			put("arm" .. i, "Neon", floor * CFrame.Angles(0, i * math.pi / 2 - t * 1.4, 0) * CFrame.new(r + 1, 0, 0), Vector3.new(2.2, 0.12, 0.6), red, clear)
		end
		Kit.flat(put, "aim", "Pool", floor, r * 2.6, red, Kit.calm(shot, 0.45 + 0.35 * (1 - beat)))
		-- a ring that closes on the middle again and again, faster and faster
		local pulse = (x * x * 7) % 1
		Kit.flat(put, "close", "Ring", floor * CFrame.new(0, 0.1, 0), r * 2.6 * (1 - pulse) + 1, second, 0.2 + 0.6 * (1 - pulse))
		-- and a beam that marks the spot from the sky
		local beam = Kit.ramp(t, d * UP, d * (UP + 0.1)) * (1 - Kit.ramp(t, d * 0.9, d))
		if beam > 0 then
			Kit.ray(put, "mark", floor.Position, floor.Position + Vector3.new(0, 70, 0), 1.2 + 1.2 * beat, red, 1 - 0.75 * beam)
		end
		return
	end
	cloud(shot, t - d, put)
end

function Nuke.cues(shot: Kit.Shot): { Kit.Cue }
	shot.pale = true
	local main, second = Kit.tints(shot, rgb(255, 170, 60), rgb(255, 84, 46), Kit.WHITE)
	local d = shot.delay
	local cues: { Kit.Cue } = {
		{ at = 0, kind = "sound", name = "nuke_call" },
		{ at = d * FALL, kind = "follow", name = "rocket_fire", id = "tail", life = d * (1 - FALL), scale = 1.4 },
		{ at = d + 0.5, kind = "effect", name = "confetti", position = shot.center + Vector3.new(0, 8, 0) },
		{ at = d + 0.16, kind = "shake", amount = 2 },
		{ at = d + 0.34, kind = "shake", amount = 1 },
	}
	-- two-note alarm, then a falling whistle
	for i = 0, 3 do
		table.insert(cues, { at = d * (0.08 + i * 0.11), kind = "sound", name = "nuke_alarm", pitch = if i % 2 == 0 then 1 else 0.73, step = i + 1 })
	end
	for i = 0, 7 do
		table.insert(cues, { at = d * Kit.mix(FALL, 0.97, i / 8), kind = "sound", name = "nuke_fall", pitch = 1 - i * 0.075, step = i + 1 })
	end
	Kit.blastCues(shot, cues, d, shot.center, 1.8, "nuke_boom")
	return Kit.color(cues, main, second)
end

return Nuke
