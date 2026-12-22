--!strict
-- Jumbo Anvil: heaved up out of sight, then a shadow spreads and it comes down huge, squashing the
-- toy from the top.
local Kit = require(script.Parent.Kit)
local Parts = require(script.Parent.Parent.Models.Tools.anvil) :: any

local UP = 0.38 -- share of the delay spent going up
local HIGH = 38 -- studs above the toy it falls from
local MIDDLE = Vector3.new(0, 0.75, 0) -- the underside, which is what lands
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
		Kit.model(put, "anvil", Parts, "anvil", MIDDLE,
			CFrame.new(Anvil.at(shot, t)) * face * CFrame.Angles(x * 5, 0, 0), 1 + (big - 1) * x)
	elseif t < d then
		local x = (t - d * UP) / (d * (1 - UP))
		Kit.model(put, "anvil", Parts, "anvil", MIDDLE,
			CFrame.new(Anvil.at(shot, t)) * face * CFrame.Angles(0, 0, 0.14 * math.sin(x * 9) * (1 - x)), big)
	else
		local since = t - d
		-- it bites in, rocks once, then pops away
		local sunk = shot.half.Y * 0.7 * Kit.out(Kit.ramp(since, 0, SINK))
		local rock = 0.09 * math.sin(since * 26) * math.exp(-since * 9)
		local size = big * (1 - Kit.ramp(since, REST, GONE) ^ 2)
		if size > 0.05 then
			Kit.model(put, "anvil", Parts, "anvil", MIDDLE, CFrame.new(land - Vector3.new(0, sunk, 0)) * face * CFrame.Angles(0, 0, rock), size)
		end
		local n = Kit.count(shot, 16)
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
	return cues
end

return Anvil
