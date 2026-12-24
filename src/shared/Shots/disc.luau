--!strict
-- Slicer Disc: flies level, saws through the toy in a spray of sparks, curls round behind it and
-- comes back to the hand.
local Kit = require(script.Parent.Kit)

local MIDDLE = Vector3.new(0, 0, -1.72)
local SCALE = 2
local BACK = 0.6 -- seconds from the hit to the hand
local SPIN = 34

local Disc = {}

local function ways(shot: Kit.Shot): (Vector3, Vector3, number)
	local flat = (shot.to - shot.from) * Vector3.new(1, 0, 1)
	local ahead = if flat.Magnitude > 0.1 then flat.Unit else -Vector3.zAxis
	return ahead, Vector3.new(-ahead.Z, 0, ahead.X), math.max(shot.half.X, shot.half.Z)
end

local function place(shot: Kit.Shot, t: number): Vector3
	local ahead, side, wide = ways(shot)
	if t < shot.delay then
		-- up to its cutting height early, then dead level
		local x = t / shot.delay
		local at = shot.from:Lerp(shot.to, x)
		return Vector3.new(at.X, Kit.mix(shot.from.Y, shot.to.Y, Kit.out(math.min(1, x * 1.6))), at.Z)
	end
	-- a loop through the far side and round the toy, back to the hand
	local x = math.min(1, (t - shot.delay) / BACK)
	local a, b = shot.to + ahead * wide * 3.4, shot.to + ahead * wide * 1.5 + side * wide * 3.6
	local p, q, r = shot.to:Lerp(a, x), a:Lerp(b, x), b:Lerp(shot.from, x)
	return p:Lerp(q, x):Lerp(q:Lerp(r, x), x)
end

function Disc.at(shot: Kit.Shot, t: number): Vector3
	return place(shot, t)
end

function Disc.length(shot: Kit.Shot): number
	return shot.delay + BACK
end

function Disc.follows(shot: Kit.Shot, t: number): boolean
	return t > shot.delay -- it comes back to wherever the hand is now
end

function Disc.frame(shot: Kit.Shot, t: number, put: Kit.Put)
	local at = place(shot, t)
	local _, side = ways(shot)
	local bank = 0.55 * math.sin(math.pi * Kit.ramp(t, shot.delay, shot.delay + BACK))
	Kit.model(put, "disc", Kit.parts("disc", shot), "disc", MIDDLE, CFrame.new(at) * CFrame.fromAxisAngle(side:Cross(Vector3.yAxis), bank) * CFrame.Angles(0, -t * SPIN, 0), SCALE)
	local main, second, hot = Kit.tints(shot, Color3.fromRGB(61, 245, 255), Color3.fromRGB(255, 120, 74), Color3.fromRGB(255, 240, 170))
	Kit.sheet(put, "aura", "Glow", at, 7, main, Kit.calm(shot, 0.45))
	Kit.flat(put, "rim", "Ring", CFrame.new(at) * CFrame.fromAxisAngle(side:Cross(Vector3.yAxis), bank), 5.6 + 0.4 * math.sin(t * 50), second, 0.15)
	-- a ribbon of where it has just been
	local n = Kit.count(shot, 9)
	for i = 1, n do
		local a, b = t - (i - 1) * 0.022, t - i * 0.022
		if b > 0 then
			local p, q = place(shot, a), place(shot, b)
			if (p - q).Magnitude > 0.05 then
				put("trail" .. i, "Neon", Kit.aim((p + q) / 2, q), Vector3.new(3.6 * (1 - i / (n + 1)), 0.08, (p - q).Magnitude), main, 0.45 + 0.5 * i / n)
				Kit.ray(put, "wake" .. i, q, p, 4.6 * (1 - i / (n + 2)), if i % 2 == 0 then second else main, 0.35 + 0.6 * i / n)
			end
		end
	end
	-- the cut glows for a moment
	local since = t - shot.delay
	Disc.spray(shot, since, put, main, second, hot)
	if since >= 0 and since < 0.35 and not shot.free then
		local x = since / 0.35
		put("cut", "Neon", CFrame.new(shot.center.X, shot.to.Y, shot.center.Z), Vector3.new(shot.half.X * 2.1, 0.16 * (1 - x) + 0.02, shot.half.Z * 2.1), hot, (if shot.calm then 0.75 else 0.5) + 0.25 * x)
	end
end

-- sparks torn out along the cut, and the ring it leaves in the air
function Disc.spray(shot: Kit.Shot, since: number, put: Kit.Put, main: Color3, second: Color3, hot: Color3)
	local ahead, side = ways(shot)
	local x = Kit.ramp(since, 0, 0.36)
	if since < 0 or x >= 1 then
		return
	end
	Kit.sheet(put, "clang", "Flare", shot.to, 3 + 6 * Kit.out(x), hot, Kit.calm(shot, 0.05 + 0.95 * x))
	Kit.sheet(put, "clangglow", "Flash", shot.to, 8, second, Kit.calm(shot, 0.35 + 0.65 * x))
	Kit.flat(put, "sweep", "Ring", CFrame.new(shot.center.X, shot.to.Y, shot.center.Z), (shot.half.X + shot.half.Z) * (1.2 + 2.4 * Kit.out(x)), main, 0.02 + 0.98 * x)
	Kit.spikes(put, shot, "spike", since, shot.to, 3.2, 7, 0.24, second, hot)
	for i = 1, Kit.count(shot, 12) do
		local way = (side * (if i % 2 == 0 then 1 else -1) * (0.5 + Kit.rand(shot.seed, i)) - ahead * (0.3 + 0.9 * Kit.rand(shot.seed, i + 20)) + Vector3.new(0, Kit.rand(shot.seed, i + 40) * 0.9, 0)).Unit
		local far = 9 * Kit.out(x) * (0.5 + 0.7 * Kit.rand(shot.seed, i + 60))
		local tip = shot.to + way * far - Vector3.new(0, 4 * x * x, 0)
		Kit.stick(put, "spray" .. i, "Neon", tip - way * 1.6 * (1 - x), tip, 0.18 * (1 - x) + 0.03, if i % 3 == 0 then hot else second)
	end
end

function Disc.cues(shot: Kit.Shot): { Kit.Cue }
	local main, second = Kit.tints(shot, Color3.fromRGB(61, 245, 255), Color3.fromRGB(255, 120, 74), Kit.WHITE)
	local ahead, _, wide = ways(shot)
	local cues: { Kit.Cue } = {
		{ at = 0, kind = "sound", name = "disc_throw" },
		{ at = shot.delay + BACK, kind = "sound", name = "disc_catch" },
		{ at = shot.delay + BACK - 0.02, kind = "effect", name = "drop", position = shot.from, scale = 0.6 },
	}
	for i = 0, 3 do
		table.insert(cues, { at = shot.delay + i * 0.045, kind = "effect", name = "saw_sparks", position = shot.to + ahead * wide * i * 0.6 })
		table.insert(cues, { at = shot.delay + i * 0.045, kind = "sound", name = "disc_cut", pitch = 1 - i * 0.08 })
	end
	return Kit.color(cues, main, second)
end

return Disc
