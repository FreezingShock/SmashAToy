-- Every particle effect in the game, by name. Pure data: src/client/Particles.luau plays it in the
-- world and on screen.
--
-- One effect is a list of layers. A layer:
--   sprite  a name in ParticleIds          n       particles per burst at full settings
--   rate    particles per second (looping effects, used by attach)
--   life, speed  { min, max }              spread  degrees around straight up (180 = all ways)
--   size, fade   { start, middle, end } in studs and transparency
--   pull    studs/s² up (negative falls)   drag    how fast they slow down
--   spin    degrees per second             tint    "main", "accent", "white" or { r, g, b }
--   light   LightEmission, 1 = neon        delay   seconds after the effect starts
--   flash   true: skipped with Reduce flashing on
--   flat    true: lies flat on the ground  radius  particles start this far out and fly inward
--   tier    only for rarity tier this high or higher      flip  true: flips like paper
--   along   true: stretched along the way it flies         z     studs toward the camera (- = behind)
--   ahead   true: goes off facing the `way` the caller gives (a blow's direction): it flies that way, a
--           `flat` ring stands across it, and `spots` lie in a circle across it
--   floor   true: `spots` lie on the ground instead of facing the camera; `lift` degrees upward
--   locked  true: goes along with what it is attached to, instead of being left hanging in the air
--   box     { x, y, z }: looping particles start anywhere in this box, which follows the part
--   drop    moves the box down this many studs
--   spots   goes off in n places instead of one, `n` particles in each. Seen from the camera:
--           { n, out, grow }  round a circle this far out, ending at `grow`; `start`, `turn` in degrees
--           { n, line = { x1, y1, x2, y2 } }  along a line from here, y up
--           `every` seconds between one place and the next; `skip` places taken at a time, for no clear order
--           `way`: where they fly, clockwise. From a circle 0 is outward, 180 inward; from a line 0 is
--           up. { a, b } goes from a to b over the places.
local BlastEffects = require(script.Parent.BlastEffects)
local MeleeEffects = require(script.Parent.MeleeEffects)
local RevealEffects = require(script.Parent.RevealEffects)

local Effects = {}

export type Layer = { [string]: any }

local function layer(base: Layer, changes: Layer?): Layer
	local out = table.clone(base)
	for key, value in changes or {} do
		out[key] = value
	end
	return out
end

local STARS: Layer = {
	sprite = "star", n = 8, life = { 0.35, 0.7 }, speed = { 6, 16 }, spread = 180, size = { 0.53, 1.57, 0 },
	fade = { 0, 0, 1 }, pull = -8, drag = 3, spin = 180, tint = "accent", light = 1,
}
local CUBES: Layer = {
	sprite = "cube", n = 14, life = { 0.45, 0.9 }, speed = { 12, 24 }, spread = 70, size = { 0.96, 0.88, 0.26 },
	fade = { 0, 0, 1 }, pull = -55, drag = 1, spin = 360, tint = "main", light = 0.15,
}
local RING: Layer = {
	sprite = "ring", n = 1, life = { 0.4, 0.4 }, speed = { 0.01, 0.01 }, spread = 0, size = { 0.5, 6, 8 },
	fade = { 0, 0.4, 1 }, pull = 0, drag = 0, spin = 0, tint = "main", light = 1,
}
local FLASH: Layer = {
	sprite = "glow", n = 1, life = { 0.22, 0.22 }, speed = { 0, 0 }, spread = 0, size = { 3, 7, 2 },
	fade = { 0.25, 0.5, 1 }, pull = 0, drag = 0, spin = 0, tint = "main", light = 1, flash = true,
}
local PUFF: Layer = {
	sprite = "puff", n = 8, life = { 0.5, 0.9 }, speed = { 3, 8 }, spread = 180, size = { 0.8, 2.2, 2.8 },
	fade = { 0.35, 0.6, 1 }, pull = 3, drag = 5, spin = 60, tint = "white", light = 0.2,
}
local CONFETTI: Layer = {
	sprite = "confetti", n = 30, life = { 1.1, 2 }, speed = { 10, 22 }, spread = 55, size = { 0.79, 0.79, 0.7 },
	fade = { 0, 0, 1 }, pull = -18, drag = 2.2, spin = 420, tint = "main", light = 0.3, flip = true,
}
local SPARKS: Layer = {
	sprite = "streak", n = 12, life = { 0.2, 0.45 }, speed = { 20, 38 }, spread = 180, size = { 1.57, 1.05, 0 },
	fade = { 0, 0, 1 }, pull = -10, drag = 4, spin = 0, tint = "accent", light = 1, along = true,
}
local GOLD = { 255, 205, 66 }
local GLINT: Layer = {
	sprite = "star", rate = 7, life = { 0.5, 1 }, speed = { 0.3, 1.5 }, spread = 180, size = { 0, 1.05, 0 },
	fade = { 0, 0, 1 }, pull = 1, drag = 1, spin = 90, tint = "accent", light = 1,
}

Effects.List = {
	-- the claw machine
	grab = {
		layer(FLASH, { size = { 1.5, 4, 1 } }),
		layer(STARS, { n = 10, tint = "white" }),
		layer(CUBES, { n = 8, speed = { 6, 12 }, size = { 0.53, 0.49, 0.18 }, spread = 90 }),
		layer(RING, { size = { 0.4, 4, 5 }, life = { 0.3, 0.3 } }),
	},
	push = { -- an arrow knocks the claw sideways
		layer(FLASH, { size = { 1.2, 3.2, 1 } }),
		layer(RING, { size = { 0.4, 4, 5 }, life = { 0.3, 0.3 } }),
		layer(SPARKS, { n = 12, tint = "main" }),
		layer(CUBES, { n = 9, speed = { 7, 14 }, size = { 0.5, 0.46, 0.16 }, spread = 180, pull = -30 }),
	},
	push_gold = {
		layer(FLASH, { size = { 1.6, 4.6, 1.4 } }),
		layer(RING, { size = { 0.5, 6, 7.5 }, life = { 0.4, 0.4 } }),
		layer(CUBES, { sprite = "coin", n = 12, size = { 0.9, 0.9, 0.6 }, spread = 180, speed = { 8, 16 }, pull = -30, spin = 200, flip = true }),
		layer(STARS, { n = 14, tint = "white" }),
	},
	brace = { -- a press in time, or a magnet card
		layer(RING, { size = { 3.4, 1.6, 0.6 }, life = { 0.25, 0.25 } }),
		layer(STARS, { n = 7, tint = "main", speed = { 4, 9 } }),
	},
	carry = {
		layer(GLINT, { rate = 14, life = { 0.4, 0.7 }, pull = -6 }),
		layer(GLINT, { sprite = "glow", rate = 8, size = { 0.9, 0.5, 0 }, fade = { 0.5, 0.7, 1 }, speed = { 0, 0.3 }, tint = "main" }),
	},
	snowfall = { -- winter: flakes drifting down from a flat box over the player (client/WinterFx)
		{ sprite = "snowflake", rate = 12, life = { 7, 9 }, speed = { 0.2, 0.9 }, spread = 180, size = { 0.5, 0.62, 0.5 }, fade = { 0.05, 0.05, 1 }, pull = -3, drag = 1.5, spin = 35, tint = "white", light = 0.45, box = { 70, 1, 70 } },
		{ sprite = "snowcrystal", rate = 28, life = { 7, 10 }, speed = { 0.2, 1.2 }, spread = 180, size = { 0.24, 0.32, 0.24 }, fade = { 0.1, 0.1, 1 }, pull = -2.6, drag = 1.5, spin = 60, tint = "white", light = 0.45, box = { 80, 1, 80 } },
	},
	snowfall_room = { -- lighter, over one Arcade
		{ sprite = "snowflake", rate = 3, life = { 7, 9 }, speed = { 0.2, 0.9 }, spread = 180, size = { 0.45, 0.55, 0.45 }, fade = { 0.05, 0.05, 1 }, pull = -3, drag = 1.5, spin = 35, tint = "white", light = 0.45, box = { 84, 1, 84 } },
		{ sprite = "snowcrystal", rate = 7, life = { 7, 10 }, speed = { 0.2, 1.2 }, spread = 180, size = { 0.24, 0.32, 0.24 }, fade = { 0.1, 0.1, 1 }, pull = -2.6, drag = 1.5, spin = 60, tint = "white", light = 0.45, box = { 84, 1, 84 } },
	},
	sunmotes = { -- dust drifting in the sun under a skylight
		layer(GLINT, { sprite = "glow", rate = 7, box = { 26, 18, 20 }, drop = -10, life = { 4, 7 }, speed = { 0.1, 0.4 }, size = { 0, 0.2, 0 }, fade = { 0.6, 0.3, 1 }, pull = 0, drag = 0, spin = 0, tint = "main" }),
	},
	drop = {
		layer(PUFF, { n = 5, size = { 0.5, 1.4, 1.8 } }),
		layer(STARS, { n = 6, speed = { 3, 8 }, pull = -30 }),
	},
	land = {
		layer(FLASH),
		layer(RING, { flat = true, size = { 0.5, 9, 12 }, life = { 0.5, 0.5 } }),
		layer(PUFF, { n = 10, spread = 90, speed = { 5, 11 } }),
		layer(CUBES, { n = 16 }),
	},
	beat_perfect = {
		layer(FLASH),
		layer(RING, { size = { 1, 7, 9 } }),
		layer(SPARKS, { n = 16, tint = "main" }),
		layer(STARS, { n = 10, tint = "white" }),
	},
	beat_good = {
		layer(RING, { size = { 0.8, 5, 6 } }),
		layer(STARS, { n = 8, tint = "main" }),
	},
	beat_miss = {
		layer(PUFF, { n = 6, tint = { 150, 140, 175 }, pull = -4 }),
	},
	charge = { -- sparks pulled into the toy while the rarity climbs
		layer(GLINT, { sprite = "streak", rate = 26, radius = 6, speed = { 7, 10 }, life = { 0.55, 0.65 }, size = { 0.35, 1.22, 0.18 }, pull = 0, drag = 0, tint = "main", along = true }),
		layer(GLINT, { rate = 10, radius = 4, speed = { 4, 6 }, life = { 0.6, 0.7 }, pull = 0, drag = 0 }),
	},
	rung = {
		layer(RING, { size = { 1, 6, 7.5 }, life = { 0.35, 0.35 } }),
		layer(STARS, { n = 6, tint = "main" }),
	},
	reveal = {
		layer(FLASH, { z = -5, size = { 4, 14, 6 }, life = { 0.35, 0.35 } }),
		layer(RING, { z = -4, size = { 1, 14, 18 }, life = { 0.6, 0.6 } }),
		layer(RING, { z = -4, size = { 1, 10, 13 }, life = { 0.6, 0.6 }, delay = 0.12, tint = "accent", tier = 4 }),
		layer(SPARKS, { z = -3, n = 20, speed = { 26, 46 } }),
		layer(STARS, { z = -3, n = 18, speed = { 8, 24 }, size = { 0.7, 2.27, 0 }, life = { 0.6, 1.2 } }),
		layer(CUBES, { z = -3, n = 18, delay = 0.04 }),
		layer(CONFETTI, { z = -3, n = 24, delay = 0.1, tier = 3 }),
		layer(STARS, { z = -3, n = 14, delay = 0.35, speed = { 14, 28 }, tint = "white", tier = 5 }),
		layer(CONFETTI, { z = -3, n = 30, delay = 0.45, tint = "accent", tier = 6 }),
		layer(SPARKS, { z = -3, n = 24, delay = 0.6, tint = "white", tier = 7 }),
		layer(FLASH, { z = -5, size = { 3, 10, 3 }, delay = 0.6, tint = "white", tier = 7 }),
	},
	-- round the claw's dice, one for every kind (client/Drift): sized for a die one stud across
	dice_oak = { -- leaves
		layer(GLINT, { sprite = "confetti", box = { 1, 0.2, 1 }, drop = -0.6, rate = 5, speed = { 0.2, 0.6 }, life = { 0.7, 1.1 }, size = { 0.12, 0.12, 0 }, pull = -1.6, tint = { 134, 226, 96 }, light = 0.3, flip = true }),
	},
	dice_frost = { -- snow and cold air
		layer(GLINT, { sprite = "cube", box = { 1.3, 0.2, 1.3 }, drop = -0.7, rate = 9, speed = { 0.1, 0.4 }, life = { 0.7, 1.1 }, size = { 0.08, 0.08, 0 }, pull = -1.6, tint = "white" }),
		layer(GLINT, { sprite = "puff", box = { 0.9, 0.9, 0.9 }, rate = 4, speed = { 0.1, 0.3 }, size = { 0.4, 0.8, 0.9 }, fade = { 0.7, 0.8, 1 }, tint = { 190, 236, 255 } }),
	},
	dice_inferno = { -- flames and embers
		layer(GLINT, { sprite = "glow", box = { 0.9, 0.3, 0.9 }, drop = -0.4, rate = 16, spread = 12, speed = { 0.8, 1.8 }, life = { 0.3, 0.6 }, size = { 0.5, 0.34, 0 }, fade = { 0.35, 0.5, 1 }, pull = 2, spin = 0, tint = { 255, 112, 24 } }),
		layer(GLINT, { sprite = "cube", box = { 1, 0.8, 1 }, rate = 8, spread = 30, speed = { 0.8, 2 }, life = { 0.4, 0.8 }, size = { 0.08, 0.06, 0 }, pull = 2, tint = { 255, 214, 90 } }),
	},
	dice_thunder = { -- sparks
		layer(GLINT, { sprite = "streak", box = { 1.1, 1.1, 1.1 }, rate = 16, speed = { 3, 6 }, life = { 0.07, 0.16 }, size = { 0.3, 0.5, 0 }, pull = 0, drag = 0, spin = 0, tint = { 255, 240, 110 }, along = true }),
	},
	dice_midas = { -- glints and a coin now and then
		layer(GLINT, { box = { 1.2, 1.2, 1.2 }, rate = 9, speed = { 0, 0.2 }, size = { 0, 0.4, 0 }, tint = { 255, 236, 140 } }),
		layer(GLINT, { sprite = "coin", box = { 1, 0.3, 1 }, drop = -0.6, rate = 3, spread = 40, speed = { 1, 2 }, size = { 0.2, 0.2, 0 }, pull = -5, spin = 160, flip = true, tint = GOLD }),
	},
	dice_brilliant = { -- hard white glints
		layer(GLINT, { box = { 1.2, 1.2, 1.2 }, rate = 14, speed = { 0, 0.05 }, life = { 0.2, 0.5 }, size = { 0, 0.6, 0 }, tint = "white" }),
	},
	dice_prism = {
		layer(GLINT, { sprite = "glow", box = { 1.3, 1.3, 1.3 }, rate = 5, speed = { 0.2, 0.6 }, size = { 0.2, 0.3, 0 }, tint = { 255, 90, 110 } }),
		layer(GLINT, { sprite = "glow", box = { 1.3, 1.3, 1.3 }, rate = 5, speed = { 0.2, 0.6 }, size = { 0.2, 0.3, 0 }, tint = { 255, 214, 70 } }),
		layer(GLINT, { sprite = "glow", box = { 1.3, 1.3, 1.3 }, rate = 5, speed = { 0.2, 0.6 }, size = { 0.2, 0.3, 0 }, tint = { 90, 235, 120 } }),
		layer(GLINT, { sprite = "glow", box = { 1.3, 1.3, 1.3 }, rate = 5, speed = { 0.2, 0.6 }, size = { 0.2, 0.3, 0 }, tint = { 90, 190, 255 } }),
	},
	dice_galaxy = { -- stardust, and a nebula it hangs in
		layer(GLINT, { radius = 0.95, rate = 14, speed = { 0, 0.15 }, life = { 0.6, 1.3 }, size = { 0, 0.32, 0 }, pull = 0, tint = "white" }),
		layer(GLINT, { sprite = "glow", radius = 0.7, rate = 8, speed = { 0.1, 0.3 }, life = { 0.8, 1.4 }, size = { 0.4, 0.8, 0 }, fade = { 0.7, 0.7, 1 }, pull = 0, tint = { 176, 80, 255 } }),
	},
	dice_celestial = { -- light rising, feathers sinking
		layer(GLINT, { sprite = "streak", box = { 1.1, 0.2, 1.1 }, drop = 0.6, rate = 9, spread = 0, speed = { 1.2, 2.2 }, life = { 0.4, 0.7 }, size = { 0.2, 0.7, 0 }, fade = { 0.3, 0.3, 1 }, pull = 0, drag = 0, spin = 0, tint = { 255, 232, 140 }, along = true }),
		layer(GLINT, { box = { 1.5, 1.3, 1.3 }, rate = 9, speed = { 0, 0.1 }, size = { 0, 0.42, 0 }, tint = "white" }),
	},
	dice_land = { -- one comes to rest: sparks off its edges and a ring
		layer(RING, { size = { 0.3, 1.9, 2.5 }, life = { 0.3, 0.3 } }),
		layer(SPARKS, { n = 8, speed = { 4, 8 }, size = { 0.5, 0.36, 0 }, life = { 0.2, 0.4 } }),
		layer(CUBES, { n = 7, speed = { 2.5, 5 }, spread = 120, size = { 0.16, 0.14, 0 }, pull = -12, life = { 0.35, 0.6 } }),
	},
	dice_good = {
		layer(FLASH, { size = { 0.8, 2.2, 0.8 } }),
		layer(RING, { size = { 0.3, 2.4, 3.2 }, life = { 0.4, 0.4 } }),
		layer(STARS, { n = 12, speed = { 2, 6 }, size = { 0.2, 0.55, 0 }, life = { 0.4, 0.8 }, pull = -3 }),
		layer(CUBES, { n = 10, speed = { 3, 7 }, spread = 90, size = { 0.18, 0.16, 0 }, pull = -14, life = { 0.4, 0.8 } }),
	},
	dice_bad = { -- a puff and a few chips
		layer(PUFF, { n = 5, speed = { 0.6, 1.8 }, size = { 0.3, 0.8, 1 }, tint = { 120, 90, 120 }, life = { 0.4, 0.7 } }),
		layer(CUBES, { n = 6, speed = { 2, 4 }, size = { 0.13, 0.12, 0 }, pull = -14, life = { 0.3, 0.6 } }),
	},

	confetti = {
		layer(CONFETTI, { n = 22 }),
		layer(CONFETTI, { n = 22, tint = "accent" }),
		layer(CONFETTI, { n = 12, tint = "white" }),
	},
	rush = { -- neon streaks flying up past a falling toy
		layer(GLINT, { sprite = "streak", rate = 70, box = { 9, 1, 9 }, drop = 7, spread = 0, speed = { 45, 65 }, life = { 0.3, 0.4 }, size = { 2.8, 4.2, 1.05 }, fade = { 0.2, 0.2, 1 }, pull = 0, drag = 0, spin = 0, tint = "main", along = true }),
		layer(GLINT, { sprite = "streak", rate = 30, box = { 9, 1, 9 }, drop = 7, spread = 0, speed = { 30, 50 }, life = { 0.35, 0.45 }, size = { 1.75, 2.45, 0.7 }, pull = 0, drag = 0, spin = 0, along = true }),
	},
	gold_dust = { -- motes of gold rising round a VIP's arch and stand (client/GoldGlow)
		layer(GLINT, { sprite = "glow", rate = 9, spread = 10, speed = { 0.8, 2.2 }, life = { 1.6, 2.8 }, size = { 0, 0.45, 0 }, fade = { 0.3, 0.2, 1 }, pull = 0.6, drag = 0.4, spin = 0, tint = { 255, 208, 80 } }),
	},
	gold_glint = { -- stars twinkling on it
		layer(GLINT, { rate = 3, speed = { 0, 0.2 }, life = { 0.45, 0.8 }, size = { 0, 1.3, 0 }, pull = 0, drag = 0, tint = { 255, 240, 180 } }),
	},
	shine = {
		layer(GLINT, { radius = 2.5, speed = { 0.01, 0.01 }, rate = 9 }),
	},

	-- the rebirth area: stars that swell and fade by themselves, far off and between the camera and the tree
	cosmos_sky = {
		layer(GLINT, { box = { 760, 300, 120 }, rate = 46, life = { 2.5, 7 }, speed = { 0, 0 }, size = { 0, 6, 0 }, pull = 0, drag = 0, spin = 0, tint = "white" }),
		layer(GLINT, { box = { 760, 300, 120 }, rate = 22, life = { 2.5, 6 }, speed = { 0, 0 }, size = { 0, 8, 0 }, pull = 0, drag = 0, spin = 0, tint = { 150, 190, 255 } }),
		layer(GLINT, { box = { 760, 300, 120 }, rate = 14, life = { 2.5, 6 }, speed = { 0, 0 }, size = { 0, 8, 0 }, pull = 0, drag = 0, spin = 0, tint = { 255, 150, 230 } }),
	},
	hatch_glow = { -- light and voxels rising out of the open smash pad (client/Hatch)
		layer(GLINT, { sprite = "streak", rate = 34, box = { 22, 1, 22 }, spread = 0, speed = { 14, 26 }, life = { 0.7, 1.2 }, size = { 0, 3.4, 0 }, fade = { 0.6, 0.35, 1 }, pull = 0, drag = 0, spin = 0, tint = { 176, 110, 255 }, along = true }),
		layer(GLINT, { rate = 26, box = { 22, 1, 22 }, spread = 12, speed = { 6, 16 }, life = { 1, 1.8 }, size = { 0, 0.9, 0 }, pull = 0, drag = 0, spin = 60, tint = { 255, 150, 236 } }),
	},
	cosmos_dust = {
		layer(GLINT, { box = { 190, 110, 90 }, rate = 18, life = { 3, 7 }, speed = { 0.2, 1 }, size = { 0, 1.1, 0 }, pull = 0, drag = 0, spin = 20, tint = "white" }),
		layer(GLINT, { box = { 190, 110, 90 }, rate = 10, life = { 3, 6 }, speed = { 0.2, 1 }, size = { 0, 1.5, 0 }, pull = 0, drag = 0, spin = 20, tint = { 205, 150, 255 } }),
	},

	-- smashing and the rest of the game
	-- round a worker with a trait (client/WorkerAura): light enough for four of them on a phone
	worker_zoomy = { -- speed lines left behind
		layer(GLINT, { sprite = "streak", box = { 2.4, 4.4, 1.6 }, rate = 14, spread = 4, speed = { 8, 14 }, life = { 0.25, 0.4 }, size = { 0.5, 1.2, 0 }, pull = 0, drag = 0, spin = 0, tint = "main", along = true }),
	},
	worker_buff = { -- puffs of steam
		layer(GLINT, { sprite = "puff", box = { 2.4, 4.4, 1.6 }, rate = 5, spread = 30, speed = { 1.5, 3 }, life = { 0.6, 1 }, size = { 0.3, 0.8, 1 }, fade = { 0.5, 0.7, 1 }, pull = 3, tint = "main", light = 0.3 }),
	},
	worker_magnetic = { -- sparks drawn in
		layer(GLINT, { sprite = "streak", radius = 4, rate = 12, speed = { 5, 7 }, life = { 0.5, 0.6 }, size = { 0.2, 0.7, 0 }, pull = 0, drag = 0, tint = "main", along = true }),
	},
	worker_dizzy = { -- stars round the head
		layer(GLINT, { box = { 2.4, 0.4, 2.4 }, drop = -2.8, rate = 7, speed = { 0.2, 0.8 }, size = { 0, 0.8, 0 }, spin = 220, tint = "main" }),
	},
	worker_lucky = { -- green sparkles falling
		layer(GLINT, { box = { 2.4, 4.4, 1.6 }, drop = -2, rate = 7, speed = { 0.3, 1 }, size = { 0, 0.7, 0 }, pull = -5, spin = 120, tint = "main" }),
	},
	worker_fiery = { -- flames and embers
		layer(GLINT, { sprite = "glow", box = { 2.4, 4.4, 1.6 }, drop = 1, rate = 16, spread = 12, speed = { 3, 6 }, life = { 0.4, 0.7 }, size = { 0.9, 0.6, 0 }, fade = { 0.35, 0.5, 1 }, pull = 6, spin = 0, tint = "main" }),
		layer(GLINT, { sprite = "cube", box = { 2.4, 4.4, 1.6 }, rate = 6, spread = 25, speed = { 3, 7 }, size = { 0.18, 0.14, 0 }, pull = 5, tint = { 255, 214, 90 } }),
	},
	worker_frosty = { -- snow
		layer(GLINT, { sprite = "cube", box = { 3, 0.6, 3 }, drop = -3, rate = 9, speed = { 0.3, 1 }, life = { 1, 1.6 }, size = { 0.16, 0.16, 0 }, pull = -3, tint = "white" }),
		layer(GLINT, { sprite = "puff", box = { 2.4, 4.4, 1.6 }, rate = 3, speed = { 0.3, 0.8 }, size = { 0.8, 1.4, 1.6 }, fade = { 0.7, 0.8, 1 }, tint = "main" }),
	},
	worker_electric = { -- crackling sparks
		layer(GLINT, { sprite = "streak", box = { 2.4, 4.4, 1.6 }, rate = 16, speed = { 9, 16 }, life = { 0.08, 0.18 }, size = { 0.7, 1, 0 }, pull = 0, drag = 0, spin = 0, tint = "main", along = true }),
	},
	worker_ghostly = { -- mist rising
		layer(GLINT, { sprite = "puff", box = { 2.4, 4.4, 1.6 }, rate = 6, spread = 20, speed = { 1, 2 }, life = { 1, 1.6 }, size = { 0.8, 1.6, 2 }, fade = { 0.65, 0.75, 1 }, pull = 1.5, tint = "main", light = 0.5 }),
	},
	worker_golden = { -- coins and glints
		layer(GLINT, { box = { 2.4, 4.4, 1.6 }, rate = 8, size = { 0, 0.9, 0 }, tint = "main" }),
		layer(GLINT, { sprite = "coin", box = { 2.4, 4.4, 1.6 }, rate = 3, spread = 40, speed = { 3, 5 }, size = { 0.45, 0.45, 0 }, pull = -12, spin = 160, flip = true }),
	},
	worker_rainbow = { -- every color in turn
		layer(GLINT, { sprite = "glow", box = { 2.4, 4.4, 1.6 }, rate = 5, speed = { 0.5, 1.5 }, size = { 0.4, 0.6, 0 }, tint = { 255, 90, 110 } }),
		layer(GLINT, { sprite = "glow", box = { 2.4, 4.4, 1.6 }, rate = 5, speed = { 0.5, 1.5 }, size = { 0.4, 0.6, 0 }, tint = { 255, 214, 70 } }),
		layer(GLINT, { sprite = "glow", box = { 2.4, 4.4, 1.6 }, rate = 5, speed = { 0.5, 1.5 }, size = { 0.4, 0.6, 0 }, tint = { 90, 235, 120 } }),
		layer(GLINT, { sprite = "glow", box = { 2.4, 4.4, 1.6 }, rate = 5, speed = { 0.5, 1.5 }, size = { 0.4, 0.6, 0 }, tint = { 90, 190, 255 } }),
	},
	worker_cosmic = { -- a small galaxy
		layer(GLINT, { radius = 2.6, rate = 12, speed = { 0.1, 0.5 }, life = { 0.8, 1.6 }, size = { 0, 0.8, 0 }, pull = 0, tint = "white" }),
		layer(GLINT, { sprite = "glow", radius = 1.8, rate = 7, speed = { 0.2, 0.8 }, life = { 0.8, 1.4 }, size = { 0.6, 1.3, 0 }, fade = { 0.6, 0.6, 1 }, pull = 0, tint = "main" }),
	},
	chips = {
		layer(CUBES, { n = 16 }),
		layer(STARS, { n = 4, tint = "white", size = { 0.35, 1.05, 0 } }),
		layer(PUFF, { n = 3, size = { 0.4, 1.2, 1.6 }, tint = "main" }),
	},
	-- every hit on the pad toy (client/Impact): "main" is the toy's color, "accent" the weapon's
	impact = {
		layer(FLASH, { size = { 1.6, 4.4, 1 }, life = { 0.14, 0.14 }, tint = "accent" }),
		layer(FLASH, { size = { 0.9, 2, 0.4 }, life = { 0.1, 0.1 }, tint = "white", z = 1 }),
		layer(RING, { size = { 0.6, 5, 6.4 }, life = { 0.26, 0.26 }, tint = "accent" }),
		layer(SPARKS, { n = 14, speed = { 26, 48 }, size = { 2, 1.4, 0 }, life = { 0.16, 0.34 } }),
		layer(CUBES, { n = 14, spread = 180, speed = { 10, 24 }, size = { 0.7, 0.62, 0.15 } }),
		layer(STARS, { n = 5, tint = "white", speed = { 8, 18 }, life = { 0.25, 0.45 } }),
		layer(PUFF, { n = 5, size = { 0.6, 1.8, 2.3 }, tint = "main", life = { 0.35, 0.6 } }),
	},
	impact_quick = { -- weapons that land many times a second
		layer(FLASH, { size = { 1, 2.8, 0.6 }, life = { 0.1, 0.1 }, tint = "accent" }),
		layer(RING, { size = { 0.4, 3.2, 4 }, life = { 0.18, 0.18 }, tint = "accent" }),
		layer(SPARKS, { n = 7, speed = { 20, 38 }, life = { 0.12, 0.26 } }),
		layer(CUBES, { n = 6, spread = 180, speed = { 8, 18 }, size = { 0.55, 0.5, 0.12 }, life = { 0.35, 0.6 } }),
	},
	impact_blast = { -- explosives
		layer(FLASH, { size = { 3, 9, 3 }, life = { 0.2, 0.2 }, tint = "accent" }),
		layer(RING, { size = { 1, 9, 12 }, life = { 0.32, 0.32 }, tint = "white" }),
		layer(RING, { size = { 0.8, 7, 9 }, life = { 0.36, 0.36 }, delay = 0.09, tint = "accent" }),
		layer(SPARKS, { n = 22, speed = { 30, 58 }, size = { 2.6, 1.7, 0 }, life = { 0.22, 0.5 } }),
		layer(CUBES, { n = 20, spread = 180, speed = { 16, 34 }, size = { 0.85, 0.75, 0.2 } }),
		layer(CUBES, { n = 10, spread = 180, speed = { 12, 28 }, size = { 0.5, 0.42, 0 }, tint = "accent", light = 1 }),
		layer(PUFF, { n = 7, size = { 1, 3, 3.8 }, tint = { 120, 108, 140 }, light = 0, delay = 0.05 }),
	},
	impact_shock = { -- lightning and the black hole
		layer(FLASH, { size = { 2.2, 6.5, 1.5 }, life = { 0.18, 0.18 }, tint = "accent" }),
		layer(RING, { size = { 6, 3, 0.4 }, life = { 0.16, 0.16 }, tint = "accent" }),
		layer(RING, { size = { 0.6, 6, 8 }, life = { 0.3, 0.3 }, delay = 0.12, tint = "white" }),
		layer(SPARKS, { n = 20, speed = { 26, 52 }, size = { 2.2, 1.5, 0 }, life = { 0.2, 0.42 } }),
		layer(CUBES, { n = 14, spread = 180, speed = { 10, 26 }, size = { 0.7, 0.6, 0.15 } }),
		layer(STARS, { n = 8, tint = "white" }),
	},
	crumbs = { -- chompers
		layer(CUBES, { n = 6, size = { 0.45, 0.4, 0.15 }, speed = { 6, 13 }, tint = "white" }),
		layer(STARS, { n = 3, tint = { 255, 130, 170 }, speed = { 4, 9 } }),
	},
	explosion = {
		layer(FLASH, { size = { 4, 12, 6 }, tint = { 255, 190, 70 } }),
		layer(RING, { size = { 1, 15, 19 }, tint = { 255, 170, 60 } }),
		layer(SPARKS, { n = 22, tint = { 255, 200, 80 }, speed = { 28, 50 } }),
		layer(PUFF, { n = 14, size = { 2, 5, 6 }, speed = { 6, 16 }, life = { 0.8, 1.3 }, tint = { 110, 100, 125 }, light = 0 }),
		layer(PUFF, { n = 9, size = { 1.5, 3, 1 }, speed = { 5, 12 }, life = { 0.25, 0.45 }, tint = { 255, 140, 40 }, light = 0.9 }),
	},
	blast = { -- under the weapon's own explosion: dust racing out along the floor, and embers
		layer(RING, { flat = true, size = { 1, 18, 24 }, life = { 0.45, 0.45 }, tint = { 255, 214, 130 } }),
		layer(PUFF, { n = 12, spread = 90, size = { 1, 3, 3.6 }, speed = { 14, 26 }, life = { 0.5, 0.9 }, drag = 4, tint = { 196, 184, 214 } }),
		layer(SPARKS, { n = 16, tint = { 255, 150, 50 }, speed = { 24, 44 }, pull = -40, life = { 0.4, 0.8 } }),
	},
	thud = { -- a loose piece touching down
		layer(PUFF, { n = 2, spread = 80, size = { 0.3, 0.9, 1.2 }, speed = { 2, 5 }, life = { 0.25, 0.45 }, pull = 1 }),
	},
	poof = {
		layer(PUFF, { n = 10 }),
		layer(STARS, { n = 5 }),
	},
	coins = {
		layer(CUBES, { sprite = "coin", n = 14, size = { 1.31, 1.31, 0.88 }, spread = 40, speed = { 14, 24 }, tint = { 255, 205, 66 }, spin = 200, flip = true }),
		layer(STARS, { n = 6, tint = { 255, 225, 90 } }),
	},
	-- a sale, from client/SaleShow: the counter pays out, keeps gushing, and the player stands in the rain
	sale_part = {
		layer(CUBES, { n = 4, speed = { 5, 11 }, size = { 0.4, 0.36, 0.12 }, spread = 80 }),
		layer(STARS, { n = 2, speed = { 2, 7 }, size = { 0.3, 0.9, 0 } }),
	},
	sale_burst = {
		layer(FLASH, { size = { 3, 9, 3 }, tint = GOLD }),
		layer(RING, { size = { 1, 9, 12 }, life = { 0.45, 0.45 }, tint = GOLD }),
		layer(CUBES, { sprite = "coin", n = 30, size = { 1.2, 1.2, 0.8 }, life = { 0.9, 1.5 }, spread = 42, speed = { 18, 34 }, tint = GOLD, spin = 200, flip = true }),
		layer(SPARKS, { n = 16, spread = 60, tint = { 255, 225, 120 } }),
		layer(STARS, { n = 12, speed = { 6, 18 }, tint = { 255, 240, 170 } }),
	},
	sale_fountain = {
		layer(CUBES, { sprite = "coin", n = 14, size = { 1.1, 1.1, 0.7 }, life = { 0.8, 1.3 }, spread = 30, speed = { 18, 30 }, tint = GOLD, spin = 200, flip = true }),
		layer(STARS, { n = 5, speed = { 6, 16 }, tint = { 255, 240, 170 } }),
	},
	sale_catch = {
		layer(STARS, { n = 2, speed = { 3, 8 }, size = { 0.3, 1, 0 }, pull = 5, tint = { 255, 235, 150 } }),
	},
	sale_rain = {
		layer(GLINT, { sprite = "coin", rate = 34, box = { 11, 1, 11 }, drop = -9, spread = 8, life = { 0.8, 1.05 }, speed = { 0, 1 }, size = { 0.7, 0.8, 0.6 }, fade = { 0, 0, 1 }, pull = -26, drag = 0, spin = 160, tint = GOLD, light = 0.2, flip = true }),
		layer(GLINT, { rate = 16, box = { 7, 6, 7 }, life = { 0.4, 0.8 }, tint = { 255, 235, 150 } }),
	},
	collect = {
		layer(STARS, { n = 3, speed = { 2, 6 }, size = { 0.35, 1.22, 0 }, pull = 6, tint = "main" }),
		layer(FLASH, { size = { 0.8, 1.8, 0.4 } }),
	},
	unlock = {
		layer(FLASH),
		layer(RING, { flat = true, size = { 0.5, 10, 13 }, life = { 0.6, 0.6 } }),
		layer(CONFETTI),
		layer(STARS, { n = 12, spread = 30, speed = { 8, 18 } }),
	},
	levelup = {
		layer(RING, { flat = true, size = { 0.5, 8, 10 } }),
		layer(RING, { flat = true, size = { 0.5, 6, 8 }, delay = 0.15, tint = "accent" }),
		layer(SPARKS, { n = 18, spread = 12, speed = { 18, 30 }, drag = 2 }),
		layer(STARS, { n = 12, spread = 40, speed = { 5, 14 }, pull = 2 }),
	},
	zap = {
		layer(FLASH, { tint = "main" }),
		layer(SPARKS, { n = 16, tint = "main" }),
	},
	-- weapons (shared/Shots)
	muzzle = { -- the puff at the mouth of a gun
		layer(FLASH, { size = { 1, 3.4, 1 }, life = { 0.12, 0.12 }, tint = "main" }),
		layer(PUFF, { n = 6, size = { 0.4, 1.4, 1.8 }, speed = { 3, 9 }, life = { 0.3, 0.6 } }),
		layer(SPARKS, { n = 7, tint = "accent", speed = { 12, 24 } }),
	},
	marble_hit = {
		layer(RING, { size = { 0.3, 2.6, 3.4 }, life = { 0.25, 0.25 } }),
		layer(STARS, { n = 4, tint = "main", speed = { 5, 12 } }),
	},
	fuse = { -- looping, at the end of a burning fuse
		layer(GLINT, { sprite = "streak", rate = 45, life = { 0.15, 0.3 }, speed = { 6, 14 }, size = { 0.8, 0.5, 0 }, pull = -30, spin = 0, tint = "main", along = true }),
		layer(GLINT, { sprite = "puff", rate = 14, life = { 0.4, 0.8 }, speed = { 0.5, 2 }, size = { 0.3, 0.9, 1.3 }, fade = { 0.4, 0.6, 1 }, pull = 4, tint = { 190, 184, 205 }, light = 0.1 }),
	},
	rocket_fire = { -- looping, behind a rocket
		layer(GLINT, { sprite = "puff", rate = 40, life = { 0.15, 0.3 }, speed = { 1, 5 }, size = { 1.2, 0.9, 0 }, fade = { 0.1, 0.4, 1 }, pull = 0, tint = "main", light = 0.9 }),
		layer(GLINT, { sprite = "streak", rate = 30, life = { 0.2, 0.35 }, speed = { 8, 18 }, size = { 1, 0.6, 0 }, pull = -8, spin = 0, tint = "accent", along = true }),
	},
	backblast = {
		layer(PUFF, { n = 12, size = { 0.8, 2.6, 3.4 }, speed = { 4, 12 } }),
		layer(SPARKS, { n = 8, tint = "main" }),
	},
	zap_charge = { -- looping: sparks pulled into the ball
		layer(GLINT, { sprite = "streak", rate = 60, radius = 2.6, speed = { 9, 12 }, life = { 0.18, 0.24 }, size = { 0.3, 0.9, 0.2 }, pull = 0, drag = 0, spin = 0, tint = "main", along = true }),
	},
	zap_hit = {
		layer(FLASH, { size = { 3, 8, 3 }, tint = "main" }),
		layer(RING, { size = { 0.6, 8, 10 }, life = { 0.3, 0.3 }, tint = "main" }),
		layer(SPARKS, { n = 22, tint = "main", speed = { 24, 44 } }),
		layer(STARS, { n = 8, tint = "accent" }),
	},
	slam = {
		layer(RING, { flat = true, size = { 1, 12, 16 }, life = { 0.45, 0.45 }, tint = "white" }),
		layer(PUFF, { n = 14, spread = 90, size = { 1, 3, 4 }, speed = { 8, 18 }, tint = { 225, 215, 238 } }),
		layer(SPARKS, { n = 14, tint = { 255, 220, 130 }, spread = 80 }),
	},
	saw_sparks = {
		layer(SPARKS, { n = 12, tint = "main", spread = 60, speed = { 18, 36 }, pull = -50 }),
		layer(STARS, { n = 3, tint = "white" }),
	},
	void_open = {
		layer(RING, { size = { 9, 4, 0.5 }, life = { 0.35, 0.35 }, tint = "main" }),
		layer(STARS, { n = 10, tint = "accent", pull = 0 }),
	},
	void_pull = { -- looping: light dragged into the hole
		layer(GLINT, { sprite = "streak", rate = 46, radius = 7, speed = { 11, 15 }, life = { 0.42, 0.5 }, size = { 0.3, 1.5, 0.2 }, pull = 0, drag = 0, spin = 0, tint = "main", along = true }),
		layer(GLINT, { rate = 12, radius = 5, speed = { 7, 9 }, life = { 0.5, 0.6 }, pull = 0, drag = 0, tint = "accent" }),
	},
	void_snap = {
		layer(FLASH, { size = { 3, 9, 3 }, tint = "main" }),
		layer(RING, { size = { 0.6, 12, 16 }, tint = "accent" }),
		layer(SPARKS, { n = 20, tint = "main" }),
		layer(CUBES, { n = 10, tint = "accent", spread = 180, pull = -20 }),
	},
	frenzy = { -- looping, around whoever is in a frenzy
		layer(GLINT, { sprite = "puff", rate = 14, size = { 0.8, 1.4, 0 }, speed = { 1, 3 }, spread = 30, pull = 8, fade = { 0.45, 0.7, 1 }, tint = { 255, 110, 40 }, light = 0.9 }),
		layer(GLINT, { sprite = "cube", rate = 7, size = { 0.53, 0.44, 0 }, speed = { 3, 7 }, spread = 60, pull = 6, tint = "main" }),
		layer(GLINT, { sprite = "streak", rate = 8, size = { 1.4, 0.88, 0 }, speed = { 8, 14 }, spread = 25, tint = { 255, 225, 90 }, along = true }),
	},
} :: { [string]: { Layer } }

-- what an effect looks like when the caller gives no color
local function gcd(a: number, b: number): number
	return if b == 0 then a else gcd(b, a % b)
end

-- where a layer goes off: how far right and up, which way it sends them (degrees clockwise from up), when
function Effects.spots(layer_: Layer): { { x: number, y: number, way: number, wait: number } }
	local s = layer_.spots
	if not s then
		return { { x = 0, y = 0, way = 0, wait = 0 } }
	end
	local out = {}
	local stride = s.skip or 1
	assert(gcd(stride, s.n) == 1, "skip would leave places out")
	for order = 0, s.n - 1 do
		local i = order * stride % s.n
		local t = if s.n > 1 then i / (s.n - 1) else 0.5
		local way = if type(s.way) == "table" then s.way[1] + (s.way[2] - s.way[1]) * t else s.way or 0
		local x, y
		if s.line then
			x, y = s.line[1] + (s.line[3] - s.line[1]) * t, s.line[2] + (s.line[4] - s.line[2]) * t
		else
			-- a full circle does not end where it started
			local angle = (s.start or 0) + (if s.turn then s.turn * t else 360 * i / s.n)
			local far = s.out + ((s.grow or s.out) - s.out) * t
			x, y = math.sin(math.rad(angle)) * far, math.cos(math.rad(angle)) * far
			way += angle
		end
		table.insert(out, { x = x, y = y, way = way, wait = order * (s.every or 0) })
	end
	return out
end

-- a layer of the world as one for a screen, so what goes off for a rarity is said once, in RevealEffects
local PIXELS = 44 -- for one stud
local function flat(world: Layer): Layer
	local out = table.clone(world)
	local life = (world.life[1] + world.life[2]) / 2
	-- a screen particle has flown half its speed times its life when it ends; drag halves one in the world
	local even = world.drag == 0
	local reach = if even then 1 else (1 - 2 ^ (-world.drag * life)) / (world.drag * math.log(2)) / life * 2
	out.life, out.even = life, even
	out.speed = { world.speed[1] * reach * PIXELS, world.speed[2] * reach * PIXELS }
	out.size = { world.size[1] * PIXELS, world.size[2] * PIXELS, world.size[3] * PIXELS }
	out.pull = -world.pull * PIXELS * (if even then 1 else math.min(1, reach))
	if world.spots then
		local s = table.clone(world.spots)
		if s.line then
			s.line = { s.line[1] * PIXELS, s.line[2] * PIXELS, s.line[3] * PIXELS, s.line[4] * PIXELS }
		else
			s.grow = (s.grow or s.out) * PIXELS
			s.out *= PIXELS
		end
		out.spots = s
	end
	return out
end

Effects.Colors = {
	default = { 255, 221, 51 },
	grab = { 61, 245, 255 },
	beat_perfect = { 255, 221, 51 },
	beat_good = { 124, 255, 91 },
	beat_miss = { 150, 140, 175 },
	coins = { 255, 205, 66 },
	push_gold = { 255, 217, 46 },
	levelup = { 124, 255, 91 },
	frenzy = { 255, 140, 40 },
	drop = { 255, 255, 255 },
	poof = { 255, 255, 255 },
} :: { [string]: { number } }

-- flat screen effects, in pixels: for the cards, buttons and popups
Effects.Screen = {
	warp = { -- loose voxels off a teleporting player
		{ sprite = "cube", n = 9, life = 0.5, speed = { 500, 1500 }, size = { 18, 44 }, tint = "main", spin = 320 },
		{ sprite = "cube", n = 7, life = 0.55, speed = { 300, 1100 }, size = { 14, 30 }, tint = "accent", spin = 420 },
	},
	tap = {
		{ sprite = "ring", n = 1, life = 0.3, speed = { 0, 0 }, size = { 30, 110 }, tint = "main" },
		{ sprite = "star", n = 6, life = 0.45, speed = { 90, 220 }, size = { 22, 0 }, tint = "accent", spin = 200 },
	},
	perfect = {
		{ sprite = "glow", n = 1, life = 0.25, speed = { 0, 0 }, size = { 80, 190 }, tint = "main", flash = true },
		{ sprite = "ring", n = 1, life = 0.4, speed = { 0, 0 }, size = { 40, 180 }, tint = "main" },
		{ sprite = "star", n = 12, life = 0.6, speed = { 150, 380 }, size = { 34, 0 }, tint = "accent", spin = 240 },
		{ sprite = "cube", n = 8, life = 0.7, speed = { 120, 300 }, size = { 18, 8 }, tint = "main", spin = 300, pull = 700 },
	},
	good = {
		{ sprite = "ring", n = 1, life = 0.35, speed = { 0, 0 }, size = { 36, 140 }, tint = "main" },
		{ sprite = "star", n = 7, life = 0.5, speed = { 110, 260 }, size = { 24, 0 }, tint = "main", spin = 200 },
	},
	miss = {
		{ sprite = "puff", n = 6, life = 0.5, speed = { 30, 90 }, size = { 26, 60 }, tint = { 150, 140, 175 } },
	},
	trail = {
		{ sprite = "star", n = 1, life = 0.4, speed = { 10, 50 }, size = { 24, 0 }, tint = "accent", spin = 160 },
		{ sprite = "glow", n = 1, life = 0.3, speed = { 0, 0 }, size = { 36, 8 }, tint = "main" },
	},
	fuse = { -- call every few frames at the head of a burning line
		{ sprite = "streak", n = 3, life = 0.25, speed = { 70, 210 }, size = { 18, 4 }, tint = { 255, 180, 60 }, pull = 400, along = true },
		{ sprite = "glow", n = 1, life = 0.14, speed = { 0, 0 }, size = { 30, 14 }, tint = { 255, 230, 140 }, flash = true },
	},
	coins = {
		{ sprite = "coin", n = 10, life = 0.8, speed = { 140, 320 }, size = { 24, 20 }, tint = { 255, 205, 66 }, spin = 120, pull = 900 },
		{ sprite = "star", n = 4, life = 0.4, speed = { 60, 160 }, size = { 20, 0 }, tint = { 255, 240, 160 }, spin = 160 },
	},
	purse_coin = { -- a coin of a sale reaches the counter
		{ sprite = "star", n = 3, life = 0.35, speed = { 60, 170 }, size = { 20, 0 }, tint = { 255, 240, 160 }, spin = 160 },
	},
	purse_full = { -- the last one
		{ sprite = "ring", n = 1, life = 0.45, speed = { 0, 0 }, size = { 30, 190 }, tint = GOLD },
		{ sprite = "coin", n = 10, life = 0.8, speed = { 140, 340 }, size = { 24, 18 }, tint = GOLD, spin = 120, pull = 900 },
		{ sprite = "star", n = 12, life = 0.6, speed = { 120, 340 }, size = { 28, 0 }, tint = { 255, 240, 160 }, spin = 200 },
	},
	upgrade = { -- a new level on the workshop's stage
		{ sprite = "ring", n = 1, life = 0.45, speed = { 0, 0 }, size = { 60, 330 }, tint = "main" },
		{ sprite = "cube", n = 14, life = 0.8, speed = { 180, 460 }, size = { 17, 5 }, tint = "main", spin = 320, pull = 500 },
		{ sprite = "star", n = 8, life = 0.6, speed = { 140, 380 }, size = { 26, 0 }, tint = "accent", spin = 220 },
	},
	tierup = { -- a new tier
		{ sprite = "glow", n = 1, life = 0.4, speed = { 0, 0 }, size = { 160, 460 }, tint = "main", flash = true },
		{ sprite = "ring", n = 1, life = 0.6, speed = { 0, 0 }, size = { 60, 480 }, tint = "accent" },
		{ sprite = "cube", n = 26, life = 1.1, speed = { 240, 700 }, size = { 24, 7 }, tint = "main", spin = 360, pull = 620 },
		{ sprite = "streak", n = 14, life = 0.5, speed = { 320, 760 }, size = { 34, 6 }, tint = "accent", along = true },
		{ sprite = "star", n = 12, life = 0.9, speed = { 160, 480 }, size = { 38, 0 }, tint = "accent", spin = 240 },
	},
	confetti = {
		{ sprite = "confetti", n = 24, life = 1.4, speed = { 160, 520 }, size = { 18, 16 }, tint = "main", spin = 420, pull = 650 },
		{ sprite = "confetti", n = 24, life = 1.4, speed = { 160, 520 }, size = { 18, 16 }, tint = "accent", spin = 420, pull = 650 },
	},
} :: { [string]: { Layer } }

-- The Prismatic Chest (client/PrismShow): every layer comes in the seven colors at once, so none is ever picked
Effects.Prism = { { 255, 78, 98 }, { 255, 152, 52 }, { 255, 226, 70 }, { 96, 255, 120 }, { 70, 232, 255 }, { 92, 130, 255 }, { 214, 104, 255 } }
do
	local burst: { Layer }, rain: { Layer } = {
		{ sprite = "glow", n = 1, life = 0.5, speed = { 0, 0 }, size = { 200, 620 }, tint = "white", flash = true },
	}, {}
	for i, color in Effects.Prism do
		local way = (i - 0.5) / 7 * 360
		-- a jet of shards out of the chest for each color, with its own direction, going round
		table.insert(burst, { sprite = "cube", n = 7, life = 1.5, speed = { 420, 1250 }, size = { 30, 8 }, tint = color, spin = 420, pull = 420, delay = i * 0.045,
			spots = { n = 1, out = 20, start = way }, spread = 24 })
		table.insert(burst, { sprite = "streak", n = 3, life = 0.6, speed = { 700, 1500 }, size = { 64, 10 }, tint = color, along = true, delay = i * 0.045,
			spots = { n = 1, out = 30, start = way }, spread = 16 })
		table.insert(burst, { sprite = "star", n = 3, life = 1.7, speed = { 160, 620 }, size = { 0, 44, 0 }, fade = { 0, 0, 1 }, tint = color, spin = 200, delay = 0.2 })
		-- and splinters of it falling past the whole screen
		table.insert(rain, { sprite = if i % 2 == 0 then "cube" else "star", n = 1, life = 2.6, speed = { 20, 90 }, size = { 22, 12 }, tint = color, spin = 260, pull = 230,
			spots = { n = 2, line = { -620, 380, 620, 380 } } })
	end
	Effects.Screen.prism_burst, Effects.Screen.prism_rain = burst, rain
end

-- the name of a rarity's own effect, in both lists
function Effects.reveal(rarity: string): string
	return "reveal_" .. string.lower(rarity)
end
-- the effects of weapons, which client/Particles thins out further at the Low setting: these, and all of
-- MeleeEffects and BlastEffects
Effects.Weapon = {
	impact = true, impact_quick = true, impact_blast = true, impact_shock = true, crumbs = true, explosion = true, blast = true, muzzle = true,
	marble_hit = true, fuse = true, rocket_fire = true, backblast = true, zap = true, zap_charge = true, zap_hit = true, slam = true,
	saw_sparks = true, void_open = true, void_pull = true, void_snap = true,
} :: { [string]: boolean }
local BASES = { STARS = STARS, CUBES = CUBES, RING = RING, FLASH = FLASH, PUFF = PUFF, CONFETTI = CONFETTI, SPARKS = SPARKS, GLINT = GLINT }
for _, more in { BlastEffects(layer, BASES), MeleeEffects(layer, BASES) } do
	for name, layers in more do
		Effects.List[name] = layers
		Effects.Weapon[name] = true
	end
end
-- of a weapon's bursts, Low keeps the first two single pictures (a flash, a ring) and drops the rest
for name in Effects.Weapon do
	local pictures = 0
	for _, one in Effects.List[name] or {} do
		if one.n == 1 and not one.spots then
			pictures += 1
			one.extra = pictures > 2
		end
	end
end
for rarity, layers in RevealEffects(layer, { STARS = STARS, CUBES = CUBES, RING = RING, FLASH = FLASH, PUFF = PUFF, CONFETTI = CONFETTI, SPARKS = SPARKS }) do
	local screen = {}
	for i, one in layers do
		one.z = one.z or if one.sprite == "glow" then -5 else -3 -- behind the prize, never over it
		screen[i] = flat(one)
	end
	Effects.List[Effects.reveal(rarity)] = layers
	Effects.Screen[Effects.reveal(rarity)] = screen
end

return Effects
