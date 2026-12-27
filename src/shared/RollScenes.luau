--!strict
-- How every rare roll plays out, as pure movement: where each loose voxel, ray and ring of light is at a
-- moment. client/RollShow draws it round the winning die. Places are in half screen heights from the middle
-- of the picture: x right, y up, z toward the player.
local RollScenes = {}

type C3 = { number }
export type Bit = { x: number, y: number, z: number, size: number, color: number, tall: number?, turn: number? }
export type Scene = {
	burst: number, -- seconds in: the moment the roll is said out loud
	dim: number, -- how dark the machine behind gets, 0 to 1
	voxels: number, -- loose voxels, on a computer
	die: number, -- how big the winning die gets, in half screen heights
	shake: number,
	rays: number?, -- beams of light behind the die once it bursts
	rings: number?, -- frames of light that fly outward at the burst
	pillars: number?, -- beams that stand from the bottom to the top
	count: { number }?, -- the worth's multiplier climbs through these
	colors: { C3 },
	reveal: string?, -- the rarity whose own burst of particles goes off
	place: (i: number, n: number, t: number, burst: number) -> Bit?, -- voxel i of n, t seconds in
}

local sin, cos, pi, clamp, floor = math.sin, math.cos, math.pi, math.clamp, math.floor
local TAU = pi * 2

local function smooth(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function out(t: number): number
	t = 1 - clamp(t, 0, 1)
	return 1 - t * t * t
end

-- the same number between 0 and 1 for the same i, whatever the time
local function luck(i: number, k: number): number
	local v = sin(i * 127.1 + k * 311.7) * 43758.5453
	return v - floor(v)
end

local function bit(x: number, y: number, z: number, size: number, color: number, tall: number?, turn: number?): Bit
	return { x = x, y = y, z = z, size = size, color = color, tall = tall, turn = turn }
end

-- voxels drawn into the die from all round, for the part before the burst
local function gather(i: number, t: number, burst: number, colors: number): Bit?
	local late = luck(i, 1) * 0.6 * burst
	local f = (t - late) / (burst - late)
	if f <= 0 or f >= 1 then
		return nil
	end
	local a = luck(i, 2) * TAU + f * f * 4
	local r = (1 - f * f) * (1.1 + luck(i, 3) * 0.9)
	return bit(cos(a) * r, sin(a) * r, (luck(i, 4) - 0.5) * r, 0.05 * smooth(f * 5), i % colors + 1, 1 + f * 2, a - pi / 2)
end

-- thrown out from the middle, then falling
local function throw(i: number, t: number, speed: number, fall: number, life: number, size: number, colors: number): Bit?
	if t < 0 or t > life then
		return nil
	end
	local a = luck(i, 5) * TAU
	local v = speed * (0.45 + luck(i, 6) * 0.75)
	local far = v * (1 - math.exp(-1.6 * t)) / 1.6
	return bit(cos(a) * far * 1.25, sin(a) * far - fall * t * t / 2, (luck(i, 7) - 0.2) * far, size * (1 - t / life) ^ 0.6, i % colors + 1, nil, i + t * 5)
end

-- coins: up in a fan from the bottom, over and down, again and again
local function fountain(i: number, t: number, width: number, colors: number): Bit?
	local period = 1.15 + luck(i, 8) * 0.5
	local at = t - luck(i, 9) * period
	if at < 0 then
		return nil
	end
	local lap = floor(at / period)
	local f = at - lap * period
	local side = if i % 2 == 0 then 1 else -1
	local from = side * width * (0.75 + luck(i, lap) * 0.25)
	local vx, vy = -side * (0.2 + luck(i, lap + 20) * 0.75), 2.6 + luck(i, lap + 40) * 0.9
	return bit(from + vx * f, -1.15 + vy * f - 2.6 * f * f, (luck(i, 10) - 0.5) * 0.7, 0.075, i % colors + 1, 0.35, f * 9 + i)
end

local GOLD: { C3 } = { { 255, 204, 60 }, { 255, 236, 140 }, { 232, 150, 18 } }

local Scenes: { [string]: Scene } = {}

-- small ones: a pop where the die lies ------------------------------------------------

Scenes.sweet = {
	burst = 0.22, dim = 0.25, voxels = 26, die = 0.42, shake = 0.2, rings = 1,
	colors = { { 96, 240, 130 }, { 255, 255, 255 }, { 40, 190, 100 } },
	place = function(i, _, t, burst)
		return throw(i, t - burst, 2.4, 3.2, 0.9, 0.075, 3)
	end,
}

-- it swells in three jumps while stacks of blocks climb at both sides
Scenes.grow = {
	burst = 0.6, dim = 0.45, voxels = 40, die = 0.62, shake = 0.35, rings = 2,
	colors = { { 255, 168, 60 }, { 255, 224, 130 }, { 240, 104, 24 } },
	place = function(i, n, t, burst)
		local half = floor(n / 2)
		local side = if i <= half then -1 else 1
		local level = (i - 1) % half
		if t > burst then
			-- the stacks burst upward
			local f = t - burst
			return bit(side * (0.85 + level % 2 * 0.14 + luck(i, 1) * f), -0.9 + level * 0.09 + f * (1.5 + luck(i, 2) * 2) - 2 * f * f, 0, 0.12 * clamp(1 - f / 0.65, 0, 1), i % 3 + 1, nil, f * 4)
		end
		local grown = smooth((t - level / half * burst * 0.8) / 0.14)
		return if grown > 0 then bit(side * (0.85 + level % 2 * 0.14), -0.9 + level * 0.09, 0, 0.12 * grown, floor(level / 2) % 3 + 1) else nil
	end,
}

-- one of six ways to put a spell on something; `RollScenes.motif` says which goes with a trait
local Motifs: { [string]: (i: number, n: number, t: number) -> Bit? } = {
	-- flames or fumes licking upward all round
	rise = function(i, n, t)
		local a = i / n * TAU
		local f = (t * (0.7 + luck(i, 1) * 0.6) + luck(i, 2)) % 1
		local r = 0.62 * (1 - f * 0.45)
		return bit(cos(a + t * 0.8) * r, -0.62 + f * 1.5, sin(a + t * 0.8) * r, 0.12 * (1 - f), i % 3 + 1, 1.5, a)
	end,
	-- drifting down like snow
	fall = function(i, _, t)
		local f = (t * (0.35 + luck(i, 1) * 0.3) + luck(i, 2)) % 1
		return bit((luck(i, 3) - 0.5) * 3.2 + sin(t * 2 + i) * 0.08, 1.1 - f * 2.2, (luck(i, 4) - 0.5) * 0.9, 0.05 + luck(i, 5) * 0.05, i % 3 + 1, nil, t + i)
	end,
	-- bolts that jump to new places
	bolt = function(i, n, t)
		local per = 8
		local which, step = floor((i - 1) / per), (i - 1) % per
		local beat = floor(t * 7) + which * 5
		if luck(which, beat) < 0.35 then
			return nil
		end
		local a = luck(which, beat + 1) * TAU
		local r = 0.34 + step * 0.16
		local jag = (luck(i, beat) - 0.5) * 0.24
		return bit(cos(a) * r - sin(a) * jag, sin(a) * r + cos(a) * jag, 0.1, 0.075, i % 3 + 1, 2.4, a - pi / 2 + jag * 4)
	end,
	-- cut stones in two rings that cross
	orbit = function(i, n, t)
		local side = if i % 2 == 0 then 1 else -1
		local a = i / n * TAU + t * 1.8 * side
		local x, z = cos(a) * 0.86, sin(a) * 0.86
		return bit(x * 0.86, x * 0.5 * side, z, 0.085, i % 3 + 1, 1.5, t * 2 + i)
	end,
	-- a double helix
	helix = function(i, n, t)
		local f = i / n
		local a = f * TAU * 2.5 + t * 3 + (if i % 2 == 0 then pi else 0)
		return bit(cos(a) * 0.62, -1 + f * 2, sin(a) * 0.62, 0.085, i % 3 + 1, nil, a)
	end,
	-- arms of a galaxy
	spiral = function(i, n, t)
		local f = i / n
		local a = (i % 3) / 3 * TAU + f * 5 - t * 1.4
		local r = 0.35 + f * 1.15
		return bit(cos(a) * r, sin(a) * r * 0.42, sin(a) * r * 0.8, 0.06 + 0.04 * luck(i, 1), i % 3 + 1, nil, a)
	end,
}
RollScenes.Motifs = {
	fiery = "rise", poisonous = "rise", zombified = "rise", shadow = "rise", frozen = "fall", candied = "fall", inked = "fall",
	electric = "bolt", glitched = "bolt", chrome = "orbit", golden = "orbit", emerald = "orbit", ruby = "orbit", diamond = "orbit",
	rusty = "orbit", wooden = "helix", rainbow = "helix", aurora = "helix", galaxy = "spiral", celestial = "spiral",
} :: { [string]: string }

function RollScenes.motif(trait: string?): string
	return RollScenes.Motifs[trait or ""] or "helix"
end

local function enchant(motif: string): Scene
	return {
		burst = 0.8, dim = 0.7, voxels = 64, die = 0.62, shake = 0.45, rays = 8, rings = 2,
		colors = {}, -- the trait's own
		place = function(i, n, t, burst)
			if t < burst then
				return gather(i, t, burst, 3)
			end
			local spot = Motifs[motif](i, n, t - burst)
			if spot then
				-- they spread out from the die
				local grow = out((t - burst) / 0.5)
				spot.x, spot.y, spot.z = spot.x * grow, spot.y * grow, spot.z * grow
			end
			return spot
		end,
	}
end

-- a ladder of frames falls past while it climbs, then the new rarity goes off
Scenes.rankup = {
	burst = 1.15, dim = 0.75, voxels = 56, die = 0.62, shake = 0.6, rays = 10, rings = 3,
	colors = {}, -- the new rarity's
	place = function(i, n, t, burst)
		if t >= burst then
			return throw(i, t - burst, 3.6, 1.6, 1.2, 0.09, 3)
		end
		-- rungs: rows of four voxels, faster and faster
		local rows = n / 4
		local row, slot = floor((i - 1) / 4), (i - 1) % 4
		local f = (row / rows + t * 0.6 + t * t * 0.9) % 1
		return bit((slot - 1.5) * 0.12 + (if row % 2 == 0 then 0.78 else -0.78), 1.15 - f * 2.3, -0.2, 0.1 * smooth(t * 5), row % 3 + 1, 0.5)
	end,
}

Scenes.jackpot = {
	burst = 1, dim = 0.92, voxels = 72, die = 0.62, shake = 0.7, rays = 12, rings = 2,
	count = { 1, 2, 3, 5, 7, 10 }, colors = GOLD, reveal = "Legendary",
	place = function(i, _, t, burst)
		if t < burst then
			return gather(i, t, burst, 3)
		end
		return fountain(i, t - burst, 1.35, 3)
	end,
}

-- everything is drawn in, and a flower of eight petals opens
Scenes.mythic = {
	burst = 1.5, dim = 0.96, voxels = 88, die = 0.6, shake = 0.9, rays = 16, rings = 3, reveal = "Mythic",
	colors = { { 255, 46, 110 }, { 255, 150, 220 }, { 190, 12, 90 }, { 255, 236, 246 } },
	place = function(i, n, t, burst)
		if t < burst then
			return gather(i, t, burst, 4)
		end
		local f = t - burst
		local petal, step = i % 8, floor(i / 8)
		local along = step / (n / 8)
		local open = out(f / 0.9 - along * 0.35)
		if open <= 0 then
			return nil
		end
		local breathe = 1 + sin(f * 2.4) * 0.05
		-- a petal is widest in its middle
		local lean = (if step % 2 == 0 then 1 else -1) * sin(along * pi) * 0.26
		local a = petal / 8 * TAU + f * 0.35 + lean + (1 - open) * 1.8
		local r = (0.42 + along * 0.7) * open * breathe
		return bit(cos(a) * r, sin(a) * r, -0.15 + along * 0.35, 0.1 * (1.15 - along * 0.5), if along > 0.75 then 4 else petal % 2 + step % 2 + 1, 1.3, a - pi / 2)
	end,
}

-- a black hole swallows the light, then throws out a galaxy
Scenes.bigbang = {
	burst = 1.9, dim = 0.98, voxels = 90, die = 0.55, shake = 1, rays = 6, rings = 4, reveal = "Epic",
	colors = { { 178, 96, 255 }, { 96, 170, 255 }, { 255, 132, 232 }, { 255, 255, 255 } },
	place = function(i, n, t, burst)
		if t < burst then
			-- a disk that winds tighter
			local f = t / burst
			local r = (0.5 + luck(i, 1) * 1.3) * (1 - f ^ 3)
			local a = luck(i, 2) * TAU + (t * 1.5 + f * f * 9) / (0.4 + r)
			return bit(cos(a) * r, sin(a) * r * 0.3 + cos(a) * r * 0.16, sin(a) * r * 0.9, 0.065 * smooth(t * 3), i % 4 + 1, 1 + f * 3, a)
		end
		local f = t - burst
		local grow = out(f / 0.8)
		local far = (i / n) ^ 0.7
		local a = (i % 3) / 3 * TAU + far * 5.5 - f * (1.5 - far) + luck(i, 3) * 0.35
		local r = (0.36 + far * 1.35) * grow
		return bit(cos(a) * r, sin(a) * r * 0.36 + cos(a) * r * 0.2 + (luck(i, 4) - 0.5) * 0.12, sin(a) * r * 0.9, 0.05 + 0.06 * (1 - far) + 0.02 * sin(f * 6 + i), if far < 0.25 then 4 else i % 3 + 1, nil, a)
	end,
}

-- the door of a vault turns, unlocks and blows open on a storm of coins
Scenes.vault = {
	burst = 1.8, dim = 0.96, voxels = 90, die = 0.6, shake = 1.1, rays = 14, rings = 3, reveal = "Legendary",
	count = { 1, 5, 10, 20, 35, 50, 75, 100 }, colors = { { 255, 204, 60 }, { 255, 236, 140 }, { 70, 220, 120 }, { 232, 150, 18 } },
	place = function(i, n, t, burst)
		local door = floor(n * 0.4)
		if i <= door then
			-- the door: a ring of blocks, clicking round a notch at a time
			local spokes = i % 4 == 0
			local notch = floor(t * 3) + smooth((t * 3 % 1) * 2)
			local a = i / door * TAU + (if spokes then -1 else 1) * notch * 0.35
			local r = if spokes then 0.62 else 0.86
			local shut = out(t / 0.5 - i / door * 0.3)
			local f = math.max(0, t - burst)
			r = r * (2 - shut) + f * (2.2 + luck(i, 1))
			if shut <= 0 or r > 2.6 then
				return nil
			end
			return bit(cos(a) * r, sin(a) * r, 0.1, if spokes then 0.1 else 0.17, if spokes then 2 else 4, if spokes then 2 else 1, a - pi / 2)
		end
		if t < burst then
			return nil
		end
		return if i % 3 == 0 then throw(i, (t - burst) % 1.3, 4.2, 2, 1.3, 0.085, 3) else fountain(i, t - burst, 1.4, 3)
	end,
}

-- The dark. A line of light, then pillars; a halo comes down, wings of voxels open, light rains. In the aqua of Divine (Nate).
Scenes.divine = {
	burst = 2.5, dim = 1, voxels = 90, die = 0.62, shake = 1.2, rays = 20, rings = 5, pillars = 7, reveal = "Divine",
	colors = { { 85, 255, 255 }, { 168, 255, 255 }, { 0, 196, 236 }, { 226, 255, 255 } },
	place = function(i, n, t, burst)
		local wings = floor(n * 0.62)
		if i > wings then
			local k = i - wings
			local rest = n - wings
			if k <= rest / 2 then
				-- the halo
				local a = k / floor(rest / 2) * TAU + t * 1.1
				local down = out((t - burst * 0.35) / (burst * 0.6))
				if t < burst * 0.35 then
					return nil
				end
				return bit(cos(a) * 0.36, 1.5 - down * 1.02 + sin(a) * 0.09, sin(a) * 0.36, 0.065, 1, nil, a)
			end
			-- light sinking down like snow
			local f = (t * (0.22 + luck(i, 1) * 0.16) + luck(i, 2)) % 1
			return bit((luck(i, 3) - 0.5) * 3.4, 1.1 - f * 2.2, (luck(i, 4) - 0.5), 0.045 * smooth(t), if i % 2 == 0 then 1 else 4, nil, t * 2 + i)
		end
		if t < burst then
			return gather(i, t - burst * 0.4, burst * 0.6, 4)
		end
		-- two wings, three rows of feathers each
		local f = t - burst
		local side = if i % 2 == 0 then 1 else -1
		local k = floor((i - 1) / 2)
		local per = wings / 2 / 3
		local row, along = floor(k / per), (k % per) / per
		local open = out(f / 1.1 - row * 0.12)
		if open <= 0 then
			return nil
		end
		local beat = sin(f * 2.6) * 0.12
		local lift = (0.85 - row * 0.5) * along + sin(along * pi) * 0.22 + beat * along * along
		local long = (0.42 + along * (1.05 - row * 0.22)) * open
		return bit(side * long, 0.12 - row * 0.16 + lift * open, -0.25 - row * 0.06, 0.1 - along * 0.02, if along > 0.7 then 1 elseif row == 1 then 3 else 2, 1.9, side * (-pi / 2 + 0.5 + along * 0.5 - row * 0.25))
	end,
}

RollScenes.List = Scenes

local spells: { [string]: Scene } = {}

-- the scene of a rare roll; an enchantment's goes by its trait
function RollScenes.get(id: string, trait: string?): Scene?
	if id == "enchant" then
		local motif = RollScenes.motif(trait)
		spells[motif] = spells[motif] or enchant(motif)
		return spells[motif]
	end
	return Scenes[id]
end

-- what the counter of a scene reads t seconds in: it climbs while the die charges and lands at the burst
function RollScenes.count(scene: Scene, t: number): number?
	local steps = scene.count
	if not steps then
		return nil
	end
	local f = clamp(t / scene.burst, 0, 1)
	return steps[math.min(#steps, 1 + floor(f * f * (#steps - 1) + 1e-6))]
end

return RollScenes
