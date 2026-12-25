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
	local main, second, hot = Kit.tints(shot, BLUE, YELLOW, Kit.WHITE)
	-- a new jag every few frames; one steady shape when flashing is reduced
	local jag = shot.seed + (if shot.calm then 0 else math.floor(t / FLICKER))
	local since = t - shot.delay
	if since < 0 then
		local x = t / shot.delay
		put("ball", "NeonBall", CFrame.new(shot.from), Vector3.one * (0.6 + 0.9 * x * x), main, 0.45)
		Kit.sheet(put, "charge", "Glow", shot.from, 2 + 5 * x * x, main, Kit.calm(shot, 0.45 - 0.35 * x))
		-- rings of light falling into it
		for i = 1, 2 do
			local y = (x * 3 + i / 2) % 1
			Kit.sheet(put, "gather" .. i, "Halo", shot.from, 4.4 * (1 - y) + 0.3, second, 1 - 0.85 * y)
		end
		put("heart", "NeonBall", CFrame.new(shot.from), Vector3.one * (0.3 + 0.35 * x), Color3.new(1, 1, 1), 0)
		-- feelers that lick out of the ball, longer as it fills
		for i = 1, 3 do
			local way = Kit.direction(1 + math.floor(Kit.rand(jag, i) * 11), 12)
			Kit.bolt(put, "lick" .. i, shot.from, shot.from + way * (0.5 + 1.3 * x), 3, 0.2, jag + i, 0.16, main, 0.1)
		end
		return
	end
	if since < BOLT then
		local clear = Kit.ramp(since, 0.1, BOLT) ^ 2
		clear = if shot.calm then math.max(clear, 0.45) else clear
		local far = (shot.to - shot.from).Magnitude
		local pieces = math.clamp(math.floor(far / 2.2), 5, 10)
		Kit.bolt(put, "main", shot.from, shot.to, pieces, 0.9, jag, 0.75, main, clear)
		Kit.ray(put, "beam", shot.from, shot.to, 3.4, main, Kit.calm(shot, 0.35 + 0.65 * clear))
		Kit.sheet(put, "kick", "Flare", shot.from, 3 + 4 * since / BOLT, hot, Kit.calm(shot, 0.1 + 0.9 * since / BOLT))
		-- a thinner twin that wanders further off the line
		if shot.detail > 0.6 then
			Kit.bolt(put, "twin", shot.from, shot.to, pieces, 1.7, jag + 9, 0.3, second, clear)
		end
		put("ball", "NeonBall", CFrame.new(shot.from), Vector3.one * 1.6 * (1 - since / BOLT), main, 0.3)
		put("splash", "NeonBall", CFrame.new(shot.to), Vector3.one * (1 + 3 * Kit.out(since / BOLT)), main, Kit.mix(if shot.calm then 0.8 else 0.35, 1, since / BOLT))
	end
	-- where it strikes: a star, a ring, a burn on the floor and hot bits thrown out
	local x = since / CRAWL
	if since < 0.32 then
		local y = since / 0.32
		Kit.sheet(put, "strike", "Flare", shot.to, 4 + 6 * Kit.out(y), hot, Kit.calm(shot, 0.05 + 0.95 * y))
		Kit.sheet(put, "strikeglow", "Flash", shot.to, 9, main, Kit.calm(shot, 0.3 + 0.7 * y))
		Kit.sheet(put, "strikering", "Wave", shot.to, 1 + 9 * Kit.out(y), second, 0.05 + 0.95 * y)
	end
	Kit.flat(put, "burn", "Ring", CFrame.new(shot.to.X, shot.floor + 0.2, shot.to.Z), 3 + 14 * Kit.out(x), main, 0.2 + 0.8 * x)
	Kit.spikes(put, shot, "spike", since, shot.to, 3.4, 8, 0.24, main, second)
	Kit.debris(put, shot, "bit", since, shot.to, 2.6, 6, CRAWL, main, second)
	-- the toy hums with it: rings slip up round it, one after the other
	for i = 1, 3 do
		local y = Kit.ramp(since, i * 0.07, 0.4 + i * 0.07)
		if y > 0 and y < 1 then
			Kit.flat(put, "hoop" .. i, "Ring", CFrame.new(shot.center.X, shot.floor + 0.4 + shot.half.Y * 2 * y, shot.center.Z), (shot.half.X + shot.half.Z) * (1.7 - 0.4 * y), if i == 2 then second else main, 0.05 + 0.95 * y ^ 2)
		end
	end
	-- the charge hops across the toy's own blocks, starting at the hit
	local bits = shot.bits
	local reach = math.min(#bits // 2, Kit.count(shot, 7))
	local head = since / CRAWL * (reach + 3)
	local last = shot.to
	for i = 1, reach do
		local at = bits[i * 2].at -- every other one, so it covers more of the toy
		local age = head - i
		if age > -1 and age < 3 then
			local clear = math.clamp(math.max(-age, age - 1.6), 0, 0.9)
			Kit.bolt(put, "arc" .. i, last, at, 4, 0.45, jag + i * 3, 0.32, if i % 3 == 0 then second else main, if shot.calm then math.max(clear, 0.4) else clear)
			put("node" .. i, "NeonBall", CFrame.new(at), Vector3.one * 0.7 * (1 - clear), Color3.new(1, 1, 1), 0.1)
			Kit.sheet(put, "nodeglow" .. i, "Glow", at, 3 * (1 - clear), main, 0.2 + 0.8 * clear)
		end
		last = at
	end
end

function Zapper.cues(shot: Kit.Shot): { Kit.Cue }
	local main, second = Kit.tints(shot, BLUE, YELLOW, Kit.WHITE)
	local d = shot.delay
	local cues: { Kit.Cue } = {
		{ at = 0, kind = "follow", name = "zap_charge", id = "ball", life = d },
		{ at = 0, kind = "sound", name = "zapper_charge", step = 1 },
		{ at = d * 0.35, kind = "sound", name = "zapper_charge", pitch = 1.57, step = 2 },
		{ at = d * 0.7, kind = "sound", name = "zapper_charge", pitch = 2.43, step = 3 },
		{ at = d, kind = "effect", name = "zap", position = shot.from, scale = 0.6 },
		{ at = d, kind = "effect", name = "zap_hit", position = shot.to },
		{ at = d, kind = "light", position = shot.to, color = main, range = 24, bright = 5, life = 0.35 },
		{ at = d, kind = "sound", name = "zapper_strike" },
	}
	for i = 2, math.min(#shot.bits, 6), 2 do
		table.insert(cues, { at = d + i / 12 * CRAWL, kind = "effect", name = "zap", position = shot.bits[i].at, scale = 0.5 })
		table.insert(cues, { at = d + i / 12 * CRAWL, kind = "sound", name = "zapper_crawl", pitch = 1 + i * 0.05 })
	end
	return Kit.color(cues, main, second)
end

return Zapper
