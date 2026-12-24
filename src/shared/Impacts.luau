--!strict
-- Pure: what a hit on the pad toy looks like. How hard it landed, the words and motion of the number
-- that jumps out of it, and each weapon's colors. client/Impact.luau draws it.
local Impacts = {}

export type Look = {
	color: { number }, -- the weapon's own color: ring, sparks and the glow on what was struck
	effect: string, -- a name in Effects.luau
	size: number, -- how big the burst is next to a hammer's
	shards: number, -- little blocks of the toy thrown out by an ordinary hit
	hold: number, -- seconds the number stays
	over: number?, -- studs the number hangs above the hit, for a weapon that covers the spot itself
	joins: boolean?, -- a weapon held against the toy keeps one number that counts up
}

Impacts.Looks = {
	fists = { color = { 255, 224, 190 }, effect = "impact_quick", size = 0.8, shards = 5, hold = 0.42 },
	hammer = { color = { 255, 206, 74 }, effect = "impact", size = 1, shards = 9, hold = 0.6 },
	nunchucks = { color = { 112, 255, 150 }, effect = "impact_quick", size = 0.8, shards = 5, hold = 0.42 },
	bat = { color = { 255, 104, 92 }, effect = "impact", size = 1.3, shards = 14, hold = 0.75 },
	drill = { color = { 255, 196, 64 }, effect = "impact_quick", size = 0.75, shards = 3, hold = 0.5, joins = true },
	saw = { color = { 255, 150, 48 }, effect = "impact_quick", size = 0.7, shards = 2, hold = 0.5, joins = true },
	blaster = { color = { 92, 206, 255 }, effect = "impact", size = 1.1, shards = 12, hold = 0.7 },
	dynamite = { color = { 255, 120, 40 }, effect = "impact_blast", size = 1.25, shards = 20, hold = 1 },
	anvil = { color = { 186, 200, 255 }, effect = "impact", size = 1.6, shards = 20, hold = 1 },
	zapper = { color = { 96, 226, 255 }, effect = "impact_shock", size = 1.2, shards = 12, hold = 0.9 },
	chompers = { color = { 255, 120, 170 }, effect = "impact_quick", size = 0.8, shards = 5, hold = 0.45, over = 5 },
	disc = { color = { 126, 255, 226 }, effect = "impact", size = 1.1, shards = 12, hold = 0.8 },
	rocket = { color = { 255, 96, 52 }, effect = "impact_blast", size = 1.4, shards = 22, hold = 1.1 },
	blackhole = { color = { 190, 110, 255 }, effect = "impact_shock", size = 1.5, shards = 16, hold = 1.1 },
	nuke = { color = { 255, 176, 40 }, effect = "impact_blast", size = 2.2, shards = 30, hold = 1.6 },
} :: { [string]: Look }

function Impacts.look(id: string): Look
	return Impacts.Looks[id] or Impacts.Looks.hammer
end

-- 0 to 1: how hard a hit reads. Half of it is the weapon, so a hammer on a Divine toy still lands.
-- `share` is how much of the whole toy came off.
function Impacts.force(share: number, shake: number, big: boolean?): number
	local took = math.sqrt(math.clamp(share / 0.25, 0, 1))
	return math.clamp(0.4 * math.min(1, shake / 1.5) + 0.6 * took + (if big then 0.2 else 0), 0, 1)
end

-- "-12%", "-3.4%", "-0.05%": enough digits that no hit says it did nothing
function Impacts.percent(share: number): string
	local p = share * 100
	if p >= 9.95 then
		return `-{math.min(100, math.floor(p + 0.5))}%`
	end
	local text = string.format(if p >= 0.095 then "%.1f" else "%.2f", math.max(p, 0.01))
	return `-{(string.gsub(text, "%.0$", ""))}%`
end

-- the two colors of the number, top and bottom: hotter for a harder hit
local HEAT = {
	{ 0, { 255, 255, 255 }, { 255, 232, 102 } },
	{ 0.4, { 255, 244, 150 }, { 255, 170, 46 } },
	{ 0.75, { 255, 224, 92 }, { 255, 77, 94 } },
	{ 1, { 255, 236, 120 }, { 255, 79, 216 } },
}
function Impacts.heat(force: number): (Color3, Color3)
	local top, bottom = HEAT[1][2] :: { number }, HEAT[1][3] :: { number }
	for _, step in HEAT do
		if force >= (step[1] :: number) - 1e-6 then
			top, bottom = step[2] :: { number }, step[3] :: { number }
		end
	end
	return Color3.fromRGB(top[1], top[2], top[3]), Color3.fromRGB(bottom[1], bottom[2], bottom[3])
end

-- pixels tall
function Impacts.textSize(force: number, compact: boolean): number
	return math.floor((40 + 44 * force) * (if compact then 0.68 else 1) + 0.5)
end

Impacts.Out = 0.26 -- seconds a number takes to leave

-- The number's motion, `t` seconds after its last hit: how big, how many degrees it leans, how many of
-- its own heights it has risen, and how see-through it is. `side` is 1 or -1. `still` is Reduce Motion.
function Impacts.pose(t: number, hold: number, force: number, side: number, still: boolean): (number, number, number, number)
	local gone = math.clamp((t - hold) / Impacts.Out, 0, 1)
	if still then
		return 1, 0, 0, gone
	end
	local scale, lean = 1, 0
	local peak = 1.3 + 0.3 * force
	if t < 0.07 then -- slams out of the toy
		scale = 0.35 + (peak - 0.35) * t / 0.07
		lean = side * 9
	elseif t < 0.24 then -- and settles with one small bounce
		local x = (t - 0.07) / 0.17
		scale = 1 + (peak - 1) * (1 - x) ^ 2 * math.cos(x * math.pi * 1.5)
		lean = side * 9 * (1 - x) * math.cos(x * math.pi)
	end
	return scale * (1 - 0.35 * gone * gone), lean, 0.7 * gone * gone, gone
end

-- How strongly a hit may glow, 1 to about a quarter: neon and glowing particles add up to plain white
-- when the camera is close or a lot breaks off at once. `far` is studs to the camera, `count` voxels.
function Impacts.glare(far: number, count: number): number
	local near = 0.45 + 0.55 * math.clamp((far - 8) / 20, 0, 1)
	return near * (1 - 0.45 * math.clamp((count - 20) / 130, 0, 1))
end

-- how many studs from `spot` along `way` (a unit vector) until it leaves the box; 0 from outside it
function Impacts.wayOut(spot: Vector3, way: Vector3, low: Vector3, high: Vector3): number
	local enter, leave = 0, math.huge
	for _, axis in { "X", "Y", "Z" } do
		local at, go, from, to = (spot :: any)[axis], (way :: any)[axis], (low :: any)[axis], (high :: any)[axis]
		if math.abs(go) < 1e-6 then
			if at < from or at > to then
				return 0
			end
			continue
		end
		local a, b = (from - at) / go, (to - at) / go
		enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
	end
	return if leave > enter then leave else 0
end

-- how struck blocks glow: see-through, `t` seconds after the hit
Impacts.Glow = 0.2
function Impacts.glow(t: number, glare: number): number
	local start = 1 - 0.7 * glare
	return math.clamp(start + (1 - start) * (t / Impacts.Glow) ^ 1.5, 0, 1)
end

-- the ring of blocks that bursts out round the hit: how far along it is (0 to 1) and how big its blocks are
Impacts.Ring = 0.3
function Impacts.ring(t: number): (number, number)
	local x = math.clamp(t / Impacts.Ring, 0, 1)
	return 1 - (1 - x) ^ 3, (1 - x * x)
end

return Impacts
