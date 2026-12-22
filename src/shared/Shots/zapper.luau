--!strict
-- Zap Rod: the ball at the muzzle charges, a jagged bolt jumps to the toy, then arcs crawl from block
-- to block down the column it burns out.
local Kit = require(script.Parent.Kit)

local BLUE = Color3.fromRGB(90, 200, 255)
local YELLOW = Color3.fromRGB(255, 226, 90)
local BOLT, CRAWL = 0.24, 0.65 -- seconds after the hit
local FLICKER = 0.05

local Zapper = {}

function Zapper.length(shot: Kit.Shot): number
	return shot.delay + CRAWL
end

function Zapper.follows(): boolean
	return true -- the bolt stays on the gun through the kick
end

function Zapper.frame(shot: Kit.Shot, t: number, put: Kit.Put)
	-- a new jag every few frames; one steady shape when flashing is reduced
	local jag = shot.seed + (if shot.calm then 0 else math.floor(t / FLICKER))
	local since = t - shot.delay
	if since < 0 then
		local x = t / shot.delay
		put("ball", "NeonBall", CFrame.new(shot.from), Vector3.one * (0.6 + 0.9 * x * x), BLUE, 0.45)
		put("heart", "NeonBall", CFrame.new(shot.from), Vector3.one * (0.3 + 0.35 * x), Color3.new(1, 1, 1), 0)
		-- feelers that lick out of the ball, longer as it fills
		for i = 1, 3 do
			local way = Kit.direction(1 + math.floor(Kit.rand(jag, i) * 11), 12)
			Kit.bolt(put, "lick" .. i, shot.from, shot.from + way * (0.5 + 1.3 * x), 3, 0.2, jag + i, 0.16, BLUE, 0.1)
		end
		return
	end
	if since < BOLT then
		local clear = Kit.ramp(since, 0.1, BOLT) ^ 2
		clear = if shot.calm then math.max(clear, 0.45) else clear
		local far = (shot.to - shot.from).Magnitude
		local pieces = math.clamp(math.floor(far / 2.2), 5, 10)
		Kit.bolt(put, "main", shot.from, shot.to, pieces, 0.9, jag, 0.75, BLUE, clear)
		-- a thinner twin that wanders further off the line
		if shot.detail > 0.6 then
			Kit.bolt(put, "twin", shot.from, shot.to, pieces, 1.7, jag + 9, 0.3, YELLOW, clear)
		end
		put("ball", "NeonBall", CFrame.new(shot.from), Vector3.one * 1.6 * (1 - since / BOLT), BLUE, 0.3)
		put("splash", "NeonBall", CFrame.new(shot.to), Vector3.one * (1 + 3 * Kit.out(since / BOLT)), BLUE, Kit.mix(if shot.calm then 0.8 else 0.35, 1, since / BOLT))
	end
	-- the charge hops across the toy's own blocks, starting at the hit
	local bits = shot.bits
	local reach = math.min(#bits // 2, Kit.count(shot, 9))
	local head = since / CRAWL * (reach + 3)
	local last = shot.to
	for i = 1, reach do
		local at = bits[i * 2].at -- every other one, so it covers more of the toy
		local age = head - i
		if age > -1 and age < 3 then
			local clear = math.clamp(math.max(-age, age - 1.6), 0, 0.9)
			Kit.bolt(put, "arc" .. i, last, at, 4, 0.45, jag + i * 3, 0.32, if i % 3 == 0 then YELLOW else BLUE, if shot.calm then math.max(clear, 0.4) else clear)
			put("node" .. i, "NeonBall", CFrame.new(at), Vector3.one * 0.7 * (1 - clear), Color3.new(1, 1, 1), 0.1)
		end
		last = at
	end
end

function Zapper.cues(shot: Kit.Shot): { Kit.Cue }
	local d = shot.delay
	local cues: { Kit.Cue } = {
		{ at = 0, kind = "follow", name = "zap_charge", id = "ball", life = d },
		{ at = 0, kind = "sound", name = "ping", pitch = 0.7 },
		{ at = d * 0.35, kind = "sound", name = "ping", pitch = 1.1 },
		{ at = d * 0.7, kind = "sound", name = "ping", pitch = 1.7 },
		{ at = d, kind = "effect", name = "zap", position = shot.from, scale = 0.6 },
		{ at = d, kind = "effect", name = "zap_hit", position = shot.to },
		{ at = d, kind = "light", position = shot.to, color = BLUE, range = 24, bright = 5, life = 0.35 },
		{ at = d, kind = "sound", name = "smash", pitch = 2.2 },
		{ at = d + 0.04, kind = "sound", name = "smash", pitch = 0.5 },
	}
	for i = 2, math.min(#shot.bits, 6), 2 do
		table.insert(cues, { at = d + i / 12 * CRAWL, kind = "effect", name = "zap", position = shot.bits[i].at, scale = 0.5 })
		table.insert(cues, { at = d + i / 12 * CRAWL, kind = "sound", name = "pickup", pitch = 2 + i * 0.1 })
	end
	return cues
end

return Zapper
