--!strict
-- Mini Nuke: tossed up out of sight while a target closes in on the pad, then it drops nose first and
-- a mushroom cloud of blocks climbs over the toy.
local Kit = require(script.Parent.Kit)
local Parts = require(script.Parent.Parent.Models.Tools.nuke) :: any

local MIDDLE = Vector3.new(0, 1.6, 0)
local UP, FALL = 0.2, 0.52 -- shares of the delay: gone from sight, and coming down
local HIGH = 60
local SCALE = 3
local CLOUD = 2.6 -- seconds the cloud lasts
local RED = Color3.fromRGB(255, 60, 60)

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

local function cloud(shot: Kit.Shot, t: number, put: Kit.Put)
	local base = ground(shot)
	local high = tall(shot)
	local fade = 1 - Kit.ramp(t, CLOUD * 0.6, CLOUD) ^ 1.4
	-- a dome that grows as it fades
	if t < 0.45 then
		local x = t / 0.45
		put("dome", "NeonBall", CFrame.new(base + Vector3.new(0, 2, 0)), Vector3.one * (6 + 34 * Kit.out(x)), Color3.fromRGB(255, 224, 150), Kit.mix(if shot.calm then 0.85 else 0.5, 1, x))
	end
	local rise = Kit.out(Kit.ramp(t, 0, 1.1))
	-- the stem, always climbing
	local stem = Kit.count(shot, 20)
	for i = 1, stem do
		local x = (i / stem + t * 0.55) % 1
		local y = x * high * rise
		local a = i * 2.4 + t * 1.5
		local r = 1.5 + 1.8 * (1 - x) ^ 2
		local color, look = Kit.fire(math.clamp(0.1 + t * 0.34 + (x - 0.5) * 0.2 + 0.12 * Kit.rand(shot.seed, i + 5), 0, 0.98))
		put("stem" .. i, look, CFrame.new(base + Vector3.new(math.cos(a) * r, y, math.sin(a) * r)) * Kit.tumble(shot.seed, i, t * 0.4),
			Vector3.one * math.max(0.05, 3 * math.min(1, t * 8) * fade), color)
	end
	-- the cap: blocks rolling up the middle, over and down the outside
	local cap = Kit.count(shot, 46)
	local ring, thick = 5.6 * rise, 2.7 * rise
	for i = 1, cap do
		local a = i * 2.39996
		local roll = i * 1.7 - t * 3.2
		local r = ring + math.cos(roll) * thick
		local heat = math.clamp(0.06 + t * 0.32 + 0.16 * (0.5 + 0.5 * math.sin(roll)) + 0.12 * Kit.rand(shot.seed, i + 9), 0, 0.98)
		local color, look = Kit.fire(heat)
		put("cap" .. i, look, CFrame.new(base + Vector3.new(math.cos(a) * r, high * rise + math.sin(roll) * thick, math.sin(a) * r)) * Kit.tumble(shot.seed, i + 30, t * 0.4),
			Vector3.one * math.max(0.05, (2.1 + 1.3 * Kit.rand(shot.seed, i)) * math.min(1, t * 6) * fade), color)
	end
	if t < 1 then
		local color, look = Kit.fire(math.min(0.98, 0.04 + t * 0.5))
		put("crown", if look == "Neon" then "NeonBall" else "Ball", CFrame.new(base + Vector3.new(0, high * rise + 1, 0)), Vector3.one * math.max(0.05, 9 * rise * (1 - t ^ 3)), color)
	end
	-- the shock wave along the pad
	local n = Kit.count(shot, 26)
	local x = Kit.ramp(t, 0, 0.9)
	if x < 1 then
		for i = 1, n do
			local a = i / n * math.pi * 2
			local s = 2.6 * (1 - x) + 0.05
			put("wave" .. i, "Plastic", CFrame.new(base + Vector3.new(math.cos(a), 0, math.sin(a)) * (3 + 20 * Kit.out(x)) + Vector3.new(0, s / 2, 0)) * CFrame.Angles(0, a * 5, 0), Vector3.one * s, Color3.fromRGB(246, 214, 190), 0.15 + 0.5 * x)
		end
	end
end

function Nuke.frame(shot: Kit.Shot, t: number, put: Kit.Put)
	local d = shot.delay
	if t < d * UP then
		local x = t / (d * UP)
		Kit.model(put, "bomb", Parts, "bomb", MIDDLE, CFrame.new(Nuke.at(shot, t)) * CFrame.Angles(0, x * 6, 0), 1 + (SCALE - 1) * x)
	elseif t >= d * FALL and t < d then
		local cf = CFrame.new(Nuke.at(shot, t)) * CFrame.Angles(0, t * 3, 0) * CFrame.Angles(math.pi + 0.12 * math.sin(t * 11), 0, 0)
		Kit.model(put, "bomb", Parts, "bomb", MIDDLE, cf, SCALE)
		put("tail", "NeonBall", cf * CFrame.new(0, -2.6, 0), Vector3.one * (1.1 + 0.3 * math.sin(t * 70)), Color3.fromRGB(255, 160, 60), 0.2)
	end
	if t < d then
		-- the target: a ring of blocks that closes in, and four arms that turn
		local x = t / d
		local around = math.max(shot.half.X, shot.half.Z)
		local r = around * Kit.mix(2.6, 1.15, Kit.out(x)) + 1
		local beat = 0.5 + 0.5 * math.cos(t * math.pi * 2 * 2)
		local clear = if shot.calm then 0.35 else 0.1 + 0.4 * beat
		local floor = CFrame.new(ground(shot) + Vector3.new(0, 0.12, 0))
		local n = 20
		for i = 1, n do
			put("ring" .. i, "Neon", floor * CFrame.Angles(0, i / n * math.pi * 2 + t, 0) * CFrame.new(r, 0, 0), Vector3.new(0.5, 0.12, r * 3.9 / n), RED, clear)
		end
		for i = 1, 4 do
			put("arm" .. i, "Neon", floor * CFrame.Angles(0, i * math.pi / 2 - t * 1.4, 0) * CFrame.new(r + 1, 0, 0), Vector3.new(2.2, 0.12, 0.6), RED, clear)
		end
		return
	end
	cloud(shot, t - d, put)
end

function Nuke.cues(shot: Kit.Shot): { Kit.Cue }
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
	Kit.blastCues(cues, d, shot.center, 1.8, "nuke_boom")
	return cues
end

return Nuke
