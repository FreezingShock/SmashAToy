--!strict
-- Pocket Rocket: kicks out of the tube, hangs for a blink, then the motor lights and it corkscrews in,
-- leaving a smoke trail.
local Kit = require(script.Parent.Kit)

local RED, CREAM, DARK = Color3.fromRGB(235, 64, 70), Color3.fromRGB(255, 240, 220), Color3.fromRGB(44, 46, 60)
local RADIUS = 9
local PUFFS = 22
local PUFF_LIFE = 0.75

local Rocket = {}

local function place(shot: Kit.Shot, t: number): Vector3
	local x = math.clamp(t / shot.delay, 0, 1)
	local along = 0.12 * math.min(1, x * 5) + 0.88 * x ^ 2.6
	local cf = Kit.aim(shot.from, shot.to)
	local wide = 0.8 * math.sin(math.pi * x) * math.min(1, x * 1.6)
	return shot.from:Lerp(shot.to, along) + cf.RightVector * math.cos(x * 9) * wide + cf.UpVector * math.sin(x * 9) * wide
end

function Rocket.at(shot: Kit.Shot, t: number): Vector3
	return place(shot, t)
end

function Rocket.length(shot: Kit.Shot): number
	return shot.delay + Kit.BlastTime
end

function Rocket.frame(shot: Kit.Shot, t: number, put: Kit.Put)
	if t < shot.delay then
		local at = place(shot, t)
		local ahead = place(shot, t + 0.02)
		local cf = Kit.aim(at, if (ahead - at).Magnitude > 0.01 then ahead else shot.to) * CFrame.Angles(0, 0, t * 14)
		local along = CFrame.Angles(0, math.pi / 2, 0)
		put("body", "Tube", cf * along, Vector3.new(2.4, 1, 1), CREAM)
		put("nose", "Ball", cf * CFrame.new(0, 0, -1.2), Vector3.one, RED)
		put("band", "Tube", cf * CFrame.new(0, 0, -0.5) * along, Vector3.new(0.3, 1.08, 1.08), RED)
		put("bell", "MetalTube", cf * CFrame.new(0, 0, 1.3) * along, Vector3.new(0.4, 0.8, 0.8), DARK)
		for i = 0, 1 do
			put("fin" .. i, "Plastic", cf * CFrame.new(0, 0, 0.9) * CFrame.Angles(0, 0, i * math.pi / 2), Vector3.new(2.3, 0.16, 0.8), RED)
		end
		local lick = 1 + 0.35 * math.sin(t * 90)
		put("flame", "NeonBall", cf * CFrame.new(0, 0, 2), Vector3.one * 1.1 * lick, Color3.fromRGB(255, 150, 40), 0.15)
		put("flameCore", "NeonBall", cf * CFrame.new(0, 0, 1.75), Vector3.one * 0.7 * lick, Color3.fromRGB(255, 240, 170))
	end
	-- smoke stays where the rocket was
	local n = Kit.count(shot, PUFFS)
	for i = 1, n do
		local born = shot.delay * ((i - 1) / n) ^ 0.75
		local x = (t - born) / PUFF_LIFE
		if x > 0 and x < 1 then
			local hot = x < 0.12
			put("smoke" .. i, if hot then "Neon" else "Plastic", CFrame.new(place(shot, born) + Vector3.new(0, x * 1.2, 0)) * Kit.tumble(shot.seed, i, t),
				Vector3.one * math.max(0.05, (0.6 + 1.3 * Kit.out(x)) * (1 - x ^ 3)), if hot then Color3.fromRGB(255, 170, 60) else Color3.fromRGB(226, 220, 240), 0.15 + 0.6 * x)
		end
	end
	Kit.blast(put, shot, t - shot.delay, shot.to, RADIUS)
end

function Rocket.cues(shot: Kit.Shot): { Kit.Cue }
	local back = shot.from - Kit.toward(shot.from, shot.to) * 4
	local cues: { Kit.Cue } = {
		{ at = 0, kind = "effect", name = "muzzle", position = shot.from, scale = 1.3 },
		{ at = 0, kind = "effect", name = "backblast", position = back },
		{ at = 0, kind = "follow", name = "rocket_fire", id = "flame", life = shot.delay },
		{ at = 0, kind = "sound", name = "rocket_launch" },
		{ at = 0, kind = "shake", amount = 0.5 },
	}
	Kit.blastCues(cues, shot.delay, shot.to, 1.25)
	return cues
end

return Rocket
