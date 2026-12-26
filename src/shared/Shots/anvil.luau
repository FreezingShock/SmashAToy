--!strict
-- Jumbo Anvil: heaved up out of sight, then a shadow spreads and it comes down huge, squashing the
-- toy from the top.
local Kit = require(script.Parent.Kit)

local UP = 0.38 -- share of the delay spent going up
local HIGH = 38 -- studs above the toy it falls from
local MIDDLE = Vector3.new(0, 1.66, 0) -- the underside, which is what lands
local SINK, REST, GONE = 0.09, 0.55, 0.8 -- seconds after the hit

local Anvil = {}

local function scale(shot: Kit.Shot): number
	return math.clamp(math.max(shot.half.X, shot.half.Z) * 0.85, 2.6, 5.5)
end

local function top(shot: Kit.Shot): Vector3
	return Vector3.new(Kit.mix(shot.to.X, shot.center.X, 0.6), shot.center.Y + shot.half.Y, Kit.mix(shot.to.Z, shot.center.Z, 0.6))
end

-- the underside, going up and coming down
function Anvil.at(shot: Kit.Shot, t: number): Vector3
	local d, land = shot.delay, top(shot)
	if t < d * UP then
		return shot.from:Lerp(land + Vector3.new(0, HIGH, 0), (t / (d * UP)) ^ 2)
	end
	local x = math.min(1, (t - d * UP) / (d * (1 - UP)))
	return land + Vector3.new(0, HIGH * (1 - x * x), 0)
end

function Anvil.length(shot: Kit.Shot): number
	return shot.delay + GONE
end

function Anvil.frame(shot: Kit.Shot, t: number, put: Kit.Put)
	local d, big, land = shot.delay, scale(shot), top(shot)
	local flat = (shot.to - shot.from) * Vector3.new(1, 0, 1)
	local face = if flat.Magnitude > 0.1 then CFrame.lookAt(Vector3.zero, flat) else CFrame.new()
	face *= CFrame.Angles(0, math.pi / 2, 0) -- side on, so its shape reads
	if t < d * UP then
		local x = t / (d * UP)
		Kit.model(put, "anvil", Kit.parts("anvil", shot), "anvil", MIDDLE,
			CFrame.new(Anvil.at(shot, t)) * face * CFrame.Angles(x * 5, 0, 0), 1 + (big - 1) * x)
	elseif t < d then
		local x = (t - d * UP) / (d * (1 - UP))
		Kit.model(put, "anvil", Kit.parts("anvil", shot), "anvil", MIDDLE,
			CFrame.new(Anvil.at(shot, t)) * face * CFrame.Angles(0, 0, 0.14 * math.sin(x * 9) * (1 - x)), big)
	else
		local since = t - d
		-- it bites in, rocks once, then pops away
		local sunk = shot.half.Y * 0.7 * Kit.out(Kit.ramp(since, 0, SINK))
		local rock = 0.09 * math.sin(since * 26) * math.exp(-since * 9)
		local size = big * (1 - Kit.ramp(since, REST, GONE) ^ 2)
		if size > 0.05 then
			Kit.model(put, "anvil", Kit.parts("anvil", shot), "anvil", MIDDLE, CFrame.new(land - Vector3.new(0, sunk, 0)) * face * CFrame.Angles(0, 0, rock), size)
		end
		-- it lands like a bell: a flash under it, rings along the toy and the pad, sparks and lumps
		local main, second, hot = Kit.tints(shot, Color3.fromRGB(255, 190, 80), Color3.fromRGB(150, 180, 255), Color3.fromRGB(255, 246, 214))
		local bang = Kit.ramp(since, 0, 0.34)
		if bang < 1 then
			Kit.sheet(put, "bang", "Flare", land, big * (1.2 + 2 * Kit.out(bang)), hot, Kit.calm(shot, 0.05 + 0.95 * bang))
			Kit.sheet(put, "bangglow", "Flash", land, big * 2.4, main, Kit.calm(shot, 0.45 + 0.7 * bang))
			Kit.flat(put, "crush", "Ring", CFrame.new(land), big * (1 + 4.4 * Kit.out(bang)), hot, 0.02 + 0.98 * bang)
		end
		Kit.spikes(put, shot, "spike", since, land, big * 1.3, 8, 0.28, main, second)
		Kit.shock(put, shot, "ring", since - 0.05, Vector3.new(land.X, shot.floor + 1, land.Z), big * 1.5, 0.45, main, second)
		Kit.debris(put, shot, "chip", since, land, big * 0.8, 7, 0.75, main, second)
		local n = Kit.count(shot, 10)
		for i = 1, n do
			local x = Kit.ramp(since, 0, 0.6)
			if x < 1 then
				local a = i / n * math.pi * 2 + shot.seed
				local out = (1.2 + big * 1.9 * Kit.out(x))
				put("dust" .. i, "Plastic", CFrame.new(land + Vector3.new(math.cos(a) * out, 0.4 + 2.4 * x - 3.4 * x * x, math.sin(a) * out)) * Kit.tumble(shot.seed, i, t),
					Vector3.one * math.max(0.05, big * 0.3 * (1 - x)), Color3.fromRGB(222, 210, 236), 0.2)
			end
		end
	end
	-- speed lines above it as it falls
	if t >= d * UP and t < d then
		local fall = Kit.ramp(t, d * UP, d)
		for i = 1, 4 do
			local a = i / 4 * math.pi * 2 + 0.6
			local at = Anvil.at(shot, t) + Vector3.new(math.cos(a), 0, math.sin(a)) * big * 0.6
			Kit.ray(put, "rush" .. i, at + Vector3.new(0, big * (2 + 5 * fall), 0), at + Vector3.new(0, big, 0), big * 0.32, (Kit.tints(shot, Color3.fromRGB(190, 210, 255), Color3.new(), Color3.new())), 0.75 - 0.55 * fall)
		end
	end
	-- the shadow, darkest and as wide as the anvil when it lands
	local x = Kit.ramp(t, d * 0.1, d)
	if x > 0 and t < d + 0.05 then
		local wide = big * Kit.mix(0.4, 1.5, x)
		put("shade", "Tube", CFrame.new(land + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(0.08, wide, wide), Color3.fromRGB(20, 14, 40), 0.85 - 0.45 * x)
		local round = math.max(shot.half.X, shot.half.Z) * 2.1 * Kit.mix(0.5, 1.4, x)
		put("shadeFloor", "Tube", CFrame.new(land.X, shot.floor + 0.1, land.Z) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(0.08, round, round), Color3.fromRGB(20, 14, 40), 0.9 - 0.4 * x)
	end
end

function Anvil.cues(shot: Kit.Shot): { Kit.Cue }
	local main, second = Kit.tints(shot, Color3.fromRGB(255, 190, 80), Color3.fromRGB(150, 180, 255), Kit.WHITE)
	local d, land = shot.delay, top(shot)
	local cues: { Kit.Cue } = {
		{ at = 0, kind = "sound", name = "anvil_call" },
		{ at = d, kind = "effect", name = "slam", position = land, scale = scale(shot) / 3 },
		{ at = d, kind = "sound", name = "anvil_land" },
		{ at = d + REST + 0.1, kind = "effect", name = "poof", position = land },
	}
	-- a whistle that falls with it
	for i = 1, 5 do
		table.insert(cues, { at = d * Kit.mix(UP, 0.95, i / 5), kind = "sound", name = "anvil_fall", pitch = 1.1 - i * 0.1, step = i })
	end
	return Kit.color(cues, main, second)
end

return Anvil
