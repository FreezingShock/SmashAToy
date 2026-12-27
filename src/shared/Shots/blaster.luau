--!strict
-- Marble Blaster: a puff at the mouth, seven marbles with streaks behind them, and each one bounces
-- off the toy and rattles away over the pad.
local Kit = require(script.Parent.Kit)

local colorsOf = Kit.faded({
	Color3.fromRGB(255, 79, 216), Color3.fromRGB(124, 255, 91), Color3.fromRGB(61, 245, 255),
	Color3.fromRGB(255, 221, 51), Color3.fromRGB(180, 120, 255),
})
local MARBLES = 7
local STAGGER = 0.012
local AFTER = 1.1 -- seconds the marbles bounce for
local GRAVITY = 90

local Blaster = {}

local function spot(shot: Kit.Shot, i: number): Vector3
	if i == 1 then
		return shot.to
	end
	-- the server's holes are all over the near side, so the marbles spread the same way
	if shot.free then -- no blocks to spread over, so they pepper a patch round the aim
		local flat = Kit.toward(shot.from, shot.to)
		local side = Vector3.new(-flat.Z, 0, flat.X)
		local wide, high = Kit.rand(shot.seed, i + 70) - 0.5, Kit.rand(shot.seed, i + 90)
		return shot.to + side * wide * 5 + Vector3.new(0, high * 1.5, 0)
	end
	local bit = shot.bits[1 + (i * 3) % math.max(1, #shot.bits)]
	return if bit then shot.to:Lerp(bit.at, 0.75) else shot.to
end

function Blaster.length(shot: Kit.Shot): number
	return shot.delay + AFTER
end

function Blaster.frame(shot: Kit.Shot, t: number, put: Kit.Put)
	local colors = colorsOf(shot)
	if t < 0.14 then
		local x = t / 0.14
		local ahead = shot.from + Kit.toward(shot.from, shot.to) * 0.8
		put("puff", "Ball", CFrame.new(ahead), Vector3.one * (0.8 + 2 * x), Color3.fromRGB(255, 246, 220), 0.35 + 0.65 * x)
		Kit.sheet(put, "pop", "Flare", ahead, 3 + 4 * x, Kit.WHITE, Kit.calm(shot, 0.1 + 0.9 * x))
		Kit.sheet(put, "popglow", "Flash", ahead, 5 + 2 * x, (Kit.tints(shot, colors[4], colors[1], Kit.WHITE)), Kit.calm(shot, 0.2 + 0.8 * x))
		Kit.flat(put, "popring", "Ring", Kit.aim(ahead, shot.to) * CFrame.Angles(math.pi / 2, 0, 0), 1 + 5 * Kit.out(x), colors[3], 0.05 + 0.95 * x)
	end
	for i = 1, MARBLES do
		local goal, color = spot(shot, i), colors[i % #colors + 1]
		local left = i * STAGGER
		local x = (t - left) / (shot.delay - left)
		if x >= 0 and x < 1 then
			local at = shot.from:Lerp(goal, x)
			put("marble" .. i, "NeonBall", CFrame.new(at), Vector3.one * 0.75, color)
			local tail = shot.from:Lerp(goal, math.max(0, x - 0.28))
			if (at - tail).Magnitude > 0.2 then
				Kit.stick(put, "tail" .. i, "Neon", tail, at, 0.22, color, 0.35)
				Kit.ray(put, "glow" .. i, tail, at + (at - tail) * 0.5, 1.7, color, 0.25)
			end
		elseif x >= 1 then
			local since = t - shot.delay
			local away = (shot.from - goal) * Vector3.new(1, 0, 1)
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
			local side = Vector3.new(-away.Z, 0, away.X) * (Kit.rand(shot.seed, i) - 0.5) * 16
			local up = 9 + 9 * Kit.rand(shot.seed, i + 9)
			-- one real bounce off the pad, then a smaller one
			local rest = shot.floor + 0.38
			local drop = math.max(0, goal.Y - rest)
			local lands = (up + math.sqrt(up * up + 2 * GRAVITY * drop)) / GRAVITY
			local y
			if since < lands then
				y = goal.Y + up * since - GRAVITY * since * since / 2
			else
				local again = since - lands
				local up2 = math.min(18, (GRAVITY * lands - up) * 0.45)
				y = rest + math.max(0, up2 * again - GRAVITY * again * again / 2)
			end
			local flat = goal + (away * (7 + 5 * Kit.rand(shot.seed, i + 5)) + side) * since
			local size = 0.75 * (1 - Kit.ramp(since, AFTER * 0.75, AFTER))
			put("marble" .. i, "NeonBall", CFrame.new(flat.X, y, flat.Z), Vector3.one * math.max(size, 0.05), color)
			-- each one bursts where it hit, in its own color
			local burst = Kit.ramp(since, i * 0.012, 0.3 + i * 0.012)
			if burst > 0 and burst < 1 then
				Kit.sheet(put, "hit" .. i, "Wave", goal, 0.8 + 4.4 * Kit.out(burst), color, 0.05 + 0.95 * burst)
				Kit.sheet(put, "hitglow" .. i, "Flash", goal, 3.6 * (1 - burst * 0.5), color, Kit.calm(shot, 0.1 + 0.9 * burst))
				if i % 2 == 1 then
					Kit.sheet(put, "hitstar" .. i, "Flare", goal, 1.5 + 3 * Kit.out(burst), Kit.WHITE, Kit.calm(shot, burst))
				end
			end
		end
	end
end

function Blaster.cues(shot: Kit.Shot): { Kit.Cue }
	local colors = colorsOf(shot)
	local cues: { Kit.Cue } = {
		{ at = 0, kind = "effect", name = "muzzle", position = shot.from + Kit.toward(shot.from, shot.to) * 0.8 },
		{ at = 0, kind = "sound", name = "blaster_fire" },
	}
	for i = 1, MARBLES do
		local at = shot.delay + i * STAGGER
		table.insert(cues, { at = at, kind = "effect", name = "marble_hit", position = spot(shot, i), color = colors[i % #colors + 1] })
		if i % 2 == 1 then
			table.insert(cues, { at = at, kind = "sound", name = "blaster_marble", pitch = 1 + i * 0.08 })
		end
	end
	return Kit.color(cues, colors[4], colors[1])
end

return Blaster
