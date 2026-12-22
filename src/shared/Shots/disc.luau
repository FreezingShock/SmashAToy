--!strict
-- Slicer Disc: flies level, saws through the toy in a spray of sparks, curls round behind it and
-- comes back to the hand.
local Kit = require(script.Parent.Kit)
local Parts = require(script.Parent.Parent.Models.Tools.disc) :: any

local MIDDLE = Vector3.new(0, 0.3, -0.7)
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
	Kit.model(put, "disc", Parts, "disc", MIDDLE, CFrame.new(at) * CFrame.fromAxisAngle(side:Cross(Vector3.yAxis), bank) * CFrame.Angles(0, -t * SPIN, 0), SCALE)
	-- a ribbon of where it has just been
	local n = Kit.count(shot, 9)
	for i = 1, n do
		local a, b = t - (i - 1) * 0.022, t - i * 0.022
		if b > 0 then
			local p, q = place(shot, a), place(shot, b)
			if (p - q).Magnitude > 0.05 then
				put("trail" .. i, "Neon", Kit.aim((p + q) / 2, q), Vector3.new(3.6 * (1 - i / (n + 1)), 0.08, (p - q).Magnitude), Color3.fromRGB(61, 245, 255), 0.45 + 0.5 * i / n)
			end
		end
	end
	-- the cut glows for a moment
	local since = t - shot.delay
	if since >= 0 and since < 0.35 and not shot.free then
		local x = since / 0.35
		put("cut", "Neon", CFrame.new(shot.center.X, shot.to.Y, shot.center.Z), Vector3.new(shot.half.X * 2.1, 0.16 * (1 - x) + 0.02, shot.half.Z * 2.1), Color3.fromRGB(255, 240, 170), (if shot.calm then 0.75 else 0.5) + 0.25 * x)
	end
end

function Disc.cues(shot: Kit.Shot): { Kit.Cue }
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
	return cues
end

return Disc
