--!strict
-- Pocket Rocket: kicks out of the tube, hangs for a blink, then the motor lights and it corkscrews in,
-- leaving a smoke trail.
local Kit = require(script.Parent.Kit)

local RED, CREAM, DARK = Color3.fromRGB(235, 64, 70), Color3.fromRGB(255, 240, 220), Color3.fromRGB(44, 46, 60)
local NOSE = Vector3.new(0, 1.18, -2.28) -- the rocket's nose in the held model (Models/Tools)
local RADIUS = 9
local PUFFS = 14
local PUFF_LIFE = 0.75

local Rocket = {}

local function place(shot: Kit.Shot, t: number): Vector3
	local x = math.clamp(t / shot.delay, 0, 1)
	local along = 0.12 * math.min(1, x * 5) + 0.88 * x ^ 2.6
	local cf = Kit.aim(shot.from, shot.to)
	local wide = 0.55 * math.sin(math.pi * x) * math.min(1, x * 1.6)
	return shot.from:Lerp(shot.to, along) + cf.RightVector * math.cos(x * 9) * wide + cf.UpVector * math.sin(x * 9) * wide
end

function Rocket.at(shot: Kit.Shot, t: number): Vector3
	return place(shot, t)
end

function Rocket.length(shot: Kit.Shot): number
	return shot.delay + Kit.BlastTime
end

function Rocket.frame(shot: Kit.Shot, t: number, put: Kit.Put)
	local main, second, hot = Kit.tints(shot, Color3.fromRGB(255, 176, 56), Color3.fromRGB(255, 96, 40), Color3.fromRGB(255, 246, 206))
	if t < shot.delay then
		local at = place(shot, t)
		local ahead = place(shot, t + 0.02)
		local cf = Kit.aim(at, if (ahead - at).Magnitude > 0.01 then ahead else shot.to) * CFrame.Angles(0, 0, t * 14)
		local along = CFrame.Angles(0, math.pi / 2, 0)
		-- the nose that was in the mouth of the launcher, and behind it the rest of the rocket in the same colors
		local parts = Kit.parts("rocket", shot)
		Kit.model(put, "nose", parts, "nose", NOSE, cf, 1)
		local shell, red = CREAM, RED
		for _, part in parts do
			if part.group == "nose" then
				local color = Color3.fromRGB(part[3][1], part[3][2], part[3][3])
				if part[5] == "Cylinder" then
					shell = color
				elseif part[1][1] > 0.5 then
					red = color
				end
			end
		end
		put("body", "Tube", cf * CFrame.new(0, 0, 0.9) * along, Vector3.new(1.5, 0.78, 0.78), shell)
		put("band", "Tube", cf * CFrame.new(0, 0, 0.45) * along, Vector3.new(0.24, 0.86, 0.86), red)
		put("bell", "MetalTube", cf * CFrame.new(0, 0, 1.72) * along, Vector3.new(0.3, 0.62, 0.62), DARK)
		for i = 0, 1 do
			put("fin" .. i, "Plastic", cf * CFrame.new(0, 0, 1.35) * CFrame.Angles(0, 0, i * math.pi / 2), Vector3.new(1.8, 0.14, 0.62), red)
		end
		local lick = 1 + 0.35 * math.sin(t * 90)
		put("flame", "NeonBall", cf * CFrame.new(0, 0, 2.1), Vector3.one * 0.65 * lick, hot)
		-- a long flame in two colors, and the light it throws
		local tail = cf * Vector3.new(0, 0, 1.7)
		Kit.ray(put, "burn", cf * Vector3.new(0, 0, 6.4 * lick), tail, 2, second, 0.05)
		Kit.ray(put, "burnCore", cf * Vector3.new(0, 0, 4 * lick), tail, 1, hot, 0)
		Kit.sheet(put, "burnGlow", "Glow", cf * Vector3.new(0, 0, 2), 5 * lick, main, Kit.calm(shot, 0.3))
		Kit.sheet(put, "tipGlow", "Glow", cf * Vector3.new(0, 0, -0.4), 1.5, main, 0.5)
	end
	-- the kick out of the tube: a ring behind it as it goes
	local kick = Kit.ramp(t, 0, 0.3)
	if kick < 1 then
		local way = Kit.aim(shot.from, shot.to) * CFrame.Angles(math.pi / 2, 0, 0)
		Kit.flat(put, "kick", "Ring", way, 1.5 + 5 * Kit.out(kick), main, 0.05 + 0.95 * kick)
		Kit.sheet(put, "kickGlow", "Flash", shot.from, 6, hot, Kit.calm(shot, 0.1 + 0.9 * kick))
	end
	-- a line of light down the way it came
	for i = 1, Kit.count(shot, 7) do
		local a, b = math.min(t, shot.delay) - (i - 1) * 0.035, math.min(t, shot.delay) - i * 0.035
		local gone = Kit.ramp(t, shot.delay, shot.delay + 0.2)
		if b > 0 and gone < 1 then
			Kit.ray(put, "line" .. i, place(shot, b), place(shot, a), 0.8 * (1 - i / 9), second, 0.15 + i * 0.09 + gone)
		end
	end
	-- smoke stays where the rocket was
	local n = Kit.count(shot, PUFFS)
	for i = 1, n do
		local born = shot.delay * ((i - 1) / n) ^ 0.75
		local x = (t - born) / PUFF_LIFE
		if x > 0 and x < 1 then
			local lit = x < 0.12
			put("smoke" .. i, if lit then "Neon" else "Plastic", CFrame.new(place(shot, born) + Vector3.new(0, x * 1.2, 0)) * Kit.tumble(shot.seed, i, t),
				Vector3.one * math.max(0.05, (0.6 + 1.3 * Kit.out(x)) * (1 - x ^ 3)), if lit then main else Color3.fromRGB(226, 220, 240), 0.15 + 0.6 * x)
		end
	end
	Kit.blast(put, shot, t - shot.delay, shot.to, RADIUS)
end

function Rocket.cues(shot: Kit.Shot): { Kit.Cue }
	local main, second = Kit.tints(shot, Color3.fromRGB(255, 176, 56), Color3.fromRGB(255, 96, 40), Kit.WHITE)
	local back = shot.from - Kit.toward(shot.from, shot.to) * 4
	local cues: { Kit.Cue } = {
		{ at = 0, kind = "effect", name = "muzzle", position = shot.from, scale = 1.3 },
		{ at = 0, kind = "effect", name = "backblast", position = back },
		{ at = 0, kind = "follow", name = "rocket_fire", id = "flame", life = shot.delay },
		{ at = 0, kind = "sound", name = "rocket_launch" },
		{ at = 0, kind = "shake", amount = 0.5 },
	}
	Kit.blastCues(shot, cues, shot.delay, shot.to, 1.25)
	return Kit.color(cues, main, second)
end

return Rocket
