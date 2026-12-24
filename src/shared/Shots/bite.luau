--!strict
-- One bite of the Chompers (client/Attacks/chompers): two rows of glowing teeth, far bigger than the
-- toy teeth, slam shut on the spot, and crumbs fly. `to` is the bite, `from` the side it comes from,
-- `delay` how long the jaws hang open first, and `big` makes the last one count.
local Kit = require(script.Parent.Kit)

local SHUT = 0.07 -- seconds from open to closed
local HOLD, GONE = 0.28, 0.66 -- seconds after they meet

local Bite = {}

function Bite.length(shot: Kit.Shot): number
	return shot.delay + SHUT + GONE
end

function Bite.frame(shot: Kit.Shot, t: number, put: Kit.Put)
	local main, second, hot = Kit.tints(shot, Color3.fromRGB(255, 92, 150), Color3.fromRGB(255, 214, 70), Color3.fromRGB(255, 255, 255))
	local big = if (shot :: any).big then 2 else 1.3
	local flat = (shot.to - shot.from) * Vector3.new(1, 0, 1)
	local face = CFrame.new(shot.to) * (if flat.Magnitude > 0.1 then CFrame.lookAt(Vector3.zero, flat) else CFrame.identity)
	local shut = Kit.ramp(t, shot.delay, shot.delay + SHUT) ^ 2
	local since = t - shot.delay - SHUT
	local grow = Kit.out(Kit.ramp(t, 0, math.max(shot.delay, 0.02)))
	local fade = Kit.ramp(since, HOLD, HOLD + 0.16)
	-- they spring apart a little when they meet
	local gap = (1 - shut) * 1.9 * grow + (if since > 0 then 0.22 * math.abs(math.sin(since * 26)) * math.exp(-since * 14) else 0)
	if fade < 1 then
		local n = math.max(5, Kit.count(shot, 7))
		for row = 1, 2 do
			local s = if row == 1 then 1 else -1
			for i = 1, n do
				local a = math.rad((i - (n + 1) / 2) * 150 / n)
				local tall = (if i % 2 == 0 then 0.95 else 0.7) * big
				-- the rows sit half a tooth apart, so they lock together
				local turn = a + (if row == 2 then math.rad(75 / n) else 0)
				local at = face * CFrame.new(0, s * (gap * big + tall * 0.32), 0) * CFrame.Angles(0, turn, 0) * CFrame.new(0, 0, 1.45 * big * (0.7 + 0.3 * grow))
				-- solid teeth in glowing gums: all light, and they would melt into one white spot
				put("tooth" .. row .. "_" .. i, "Plastic", at, Vector3.new(2.7 * big / n, tall * grow, 0.34 * big), Kit.WHITE, fade)
				put("gums" .. row .. "_" .. i, "Neon", at * CFrame.new(0, s * tall * 0.62, 0.02), Vector3.new(3.4 * big / n, 0.42 * big * grow, 0.5 * big), main, 0.05 + 0.95 * fade)
			end
			-- the gums
			Kit.flat(put, "gum" .. row, "Ring", face * CFrame.new(0, s * (gap + 0.85) * big, 0), 4.3 * big * grow, main, 0.05 + 0.95 * fade)
		end
	end
	if since < 0 then
		return
	end
	local x = Kit.ramp(since, 0, 0.26)
	if x < 1 then
		if big > 1.5 then
			Kit.sheet(put, "clack", "Flare", shot.to, big * (2 + 2.4 * Kit.out(x)), hot, Kit.calm(shot, 0.35 + 0.65 * x))
		end
		Kit.sheet(put, "glow", "Flash", shot.to, big * 4.6, main, Kit.calm(shot, 0.75 + 0.25 * x))
		Kit.sheet(put, "ring", "Wave", shot.to, big * (1.4 + 5 * Kit.out(x)), second, 0.05 + 0.95 * x)
	end
	Kit.spikes(put, shot, "spike", since, shot.to, big * 1.5, if big > 1.5 then 10 else 6, 0.24, main, second)
	if big > 1.5 then
		Kit.shock(put, shot, "shock", since, shot.to, big * 2, 0.45, main, second)
	end
	-- the bite stays lit for a moment
	local mark = Kit.ramp(since, 0.05, GONE)
	Kit.sheet(put, "mark", "Halo", shot.to, big * 3.4, main, 0.7 + 0.3 * mark)
	-- crumbs, out to the sides
	local n = Kit.count(shot, if big > 1 then 18 else 10)
	for i = 1, n do
		local y = Kit.ramp(since, 0, GONE * (0.7 + 0.3 * Kit.rand(shot.seed, i)))
		if y < 1 then
			local a = i * 2.39996 + shot.seed
			local out = big * (2.2 + 2.6 * Kit.rand(shot.seed, i + 20)) * Kit.out(y)
			local spot = shot.to + Vector3.new(math.cos(a) * out, big * (3.4 * y - 5.6 * y * y) * (0.6 + Kit.rand(shot.seed, i + 40)), math.sin(a) * out)
			put("crumb" .. i, "Neon", CFrame.new(spot) * Kit.tumble(shot.seed, i, t * 2), Vector3.one * math.max(0.05, big * 0.34 * (1 - y)), Kit.pick(shot, i, main, second))
		end
	end
end

function Bite.cues(shot: Kit.Shot): { Kit.Cue }
	local main, second = Kit.tints(shot, Color3.fromRGB(255, 92, 150), Color3.fromRGB(255, 214, 70), Color3.new(1, 1, 1))
	local big = (shot :: any).big
	local meet = shot.delay + SHUT
	return {
		{ at = meet, kind = "effect", name = "crumbs", position = shot.to, scale = if big then 1.7 else 1, color = main, accent = second },
		{ at = meet, kind = "light", position = shot.to, color = main, range = if big then 22 else 12, bright = 3, life = 0.25 },
		{ at = meet, kind = "sound", name = "chompers_bite", pitch = if big then 0.62 else 0.9 + Kit.rand(shot.seed, 3) * 0.2 },
		{ at = meet, kind = "shake", amount = if big then 0.9 else 0.25 },
	}
end

return Bite
