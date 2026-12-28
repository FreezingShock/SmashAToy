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
	dice_hit = { -- a die goes into the toy in the claw. Played behind the toy, with no flash and nothing white: the toy must keep its colors
		layer(CUBES, { n = 14, speed = { 7, 13 }, spread = 180, size = { 0.32, 0.28, 0 }, pull = -10, life = { 0.4, 0.8 } }),
		layer(STARS, { n = 10, speed = { 10, 17 }, size = { 0.3, 0.6, 0 }, life = { 0.45, 0.8 }, pull = -3, tint = "main", light = 0.4, z = -1 }),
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

-- a layer of the world as one for a screen, so what goes off for a rarity is said once, in RevealEffects.
-- Both kinds of emitter move particles the same way, so only the units change
local PIXELS = 44 -- for one stud
local function flat(world: Layer): Layer
	local out = table.clone(world)
	out.speed = { world.speed[1] * PIXELS, world.speed[2] * PIXELS }
	out.size = { world.size[1] * PIXELS, world.size[2] * PIXELS, world.size[3] * PIXELS }
	out.pull = -world.pull * PIXELS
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

-- Flat screen effects, in pixels: for the cards, buttons and popups. shared/ScreenLook fills in how each
-- picture shines, tumbles and differs in size, so a layer only says what is special about it. Two forms:
--   short  `life` is one number: things fly out half of speed * life in all, and slow down by themselves
--   full   `life` is { min, max }: `speed` is the launch and `drag` slows it, as in the world
-- `size` is { start, end } or { start, middle, end }, `pull` px/s² down, `spread` degrees either side of up
-- (180 = all ways). To change the look: `light` (1 = only adds light), `shine` (brightness), `hot` (how white
-- it starts, 0 to 1), `wild` (how much sizes differ, 0 to 1). Layers with a `rate` are for Particles.glitter.
local EMBERS: Layer = { -- small lights that shoot out, hang and twinkle after the burst is over
	sprite = "star", n = 14, life = { 0.6, 1.3 }, speed = { 120, 900 }, drag = 5, size = { 6, 15, 0 }, tint = "accent", spin = 90, pull = 60, light = 1, hot = 0.5,
}
local SHOCK: Layer = { sprite = "ring", n = 1, life = 0.4, speed = { 0, 0 }, size = { 40, 180 }, tint = "main" }
local SHEEN: Layer = { sprite = "glow", n = 1, life = 0.3, speed = { 0, 0 }, size = { 90, 220 }, tint = "main", flash = true }
-- pictures that move by themselves: 16 frames played once in `life`
local BOOK: Layer = { n = 1, speed = { 0, 0 }, even = true, tint = "main" }
local SPIN: Layer = { n = 8, life = { 0.8, 1.3 }, speed = { 260, 620 }, drag = 1, spread = 180, size = { 34, 34, 20 }, fade = { 0, 0, 1 }, tint = "main", spin = 60, pull = 900 }
local TWINKLES: Layer = layer(BOOK, { sprite = "twinkle", life = { 0.35, 0.6 }, size = { 44, 44 }, tint = "white" })
local RAYS: Layer = { sprite = "streak", n = 12, life = 0.4, speed = { 260, 620 }, size = { 44, 10 }, tint = "accent", along = true }

Effects.Screen = {
	warp = { -- loose voxels off a teleporting player
		{ sprite = "cube", n = 9, life = 0.5, speed = { 500, 1500 }, size = { 18, 44 }, tint = "main", spin = 320 },
		{ sprite = "cube", n = 7, life = 0.55, speed = { 300, 1100 }, size = { 14, 30 }, tint = "accent", spin = 420 },
	},
	tap = {
		layer(SHOCK, { life = 0.3, size = { 30, 110 } }),
		{ sprite = "star", n = 7, life = 0.45, speed = { 90, 240 }, size = { 24, 0 }, tint = "accent", spin = 200 },
		layer(TWINKLES, { size = { 64, 64 } }),
	},
	hit_ring = { -- round the toy in the claw as a die goes in: it starts outside the toy, and nothing is drawn over it
		layer(SHOCK, { life = 0.35, size = { 230, 380 }, fade = { 0.25, 0.5, 1 } }),
	},
	perfect = {
		layer(BOOK, { sprite = "bloom", life = 0.55, size = { 210, 260 } }),
		layer(TWINKLES, { spots = { n = 4, out = 78, start = 45, every = 0.06 }, delay = 0.12 }),
		layer(SPIN, { sprite = "star_spin", n = 5, spread = 60, speed = { 320, 560 }, size = { 34, 34, 22 } }),
		layer(SHEEN, { size = { 110, 260 } }),
		layer(SHOCK),
		layer(SHOCK, { delay = 0.08, size = { 20, 120 }, tint = "accent" }),
		layer(RAYS),
		{ sprite = "star", n = 12, life = 0.65, speed = { 160, 420 }, size = { 38, 0 }, tint = "accent", spin = 240 },
		{ sprite = "cube", n = 9, life = 0.8, speed = { 160, 420 }, size = { 24, 10 }, tint = "main", spin = 300, pull = 800 },
		layer(EMBERS),
	},
	good = {
		layer(SHOCK, { life = 0.35, size = { 36, 140 } }),
		layer(BOOK, { sprite = "shock", life = 0.45, size = { 130, 165 } }),
		{ sprite = "star", n = 8, life = 0.5, speed = { 110, 280 }, size = { 27, 0 }, tint = "main", spin = 200 },
		layer(EMBERS, { n = 6, speed = { 100, 500 }, tint = "main" }),
	},
	miss = {
		layer(BOOK, { sprite = "poof", life = 0.6, size = { 84, 104 }, tint = { 190, 180, 215 } }),
		{ sprite = "puff", n = 5, life = 0.5, speed = { 30, 90 }, size = { 26, 60 }, tint = { 150, 140, 175 } },
	},
	trail = {
		{ sprite = "star", n = 2, life = 0.5, speed = { 10, 70 }, size = { 22, 0 }, tint = "accent", spin = 160 },
		{ sprite = "glow", n = 1, life = 0.3, speed = { 0, 0 }, size = { 40, 8 }, tint = "main" },
	},
	fuse = { -- call every few frames at the head of a burning line
		layer(BOOK, { sprite = "flame", life = { 0.2, 0.32 }, speed = { 20, 50 }, spread = 10, size = { 34, 26 }, tint = { 255, 150, 50 } }),
		{ sprite = "streak", n = 3, life = 0.25, speed = { 90, 260 }, size = { 24, 6 }, tint = { 255, 180, 60 }, along = true },
		{ sprite = "star", n = 2, life = { 0.25, 0.6 }, speed = { 60, 300 }, drag = 3, size = { 4, 9, 0 }, tint = { 255, 150, 40 }, pull = 500, light = 1 },
		{ sprite = "glow", n = 1, life = 0.14, speed = { 0, 0 }, size = { 38, 16 }, tint = { 255, 230, 140 }, flash = true },
	},
	coins = {
		layer(SHEEN, { size = { 70, 170 }, tint = GOLD }),
		layer(BOOK, { sprite = "shock", life = 0.45, size = { 120, 160 }, tint = GOLD }),
		layer(TWINKLES, { spots = { n = 5, out = 66, every = 0.09, skip = 2 }, delay = 0.15, tint = { 255, 246, 190 } }),
		{ sprite = "coin", n = 11, life = { 0.8, 1.15 }, speed = { 280, 560 }, drag = 0.8, spread = 70, size = { 32, 32, 24 }, tint = GOLD, spin = 60, pull = 1150 },
		{ sprite = "star", n = 6, life = 0.5, speed = { 80, 220 }, size = { 24, 0 }, tint = { 255, 240, 160 }, spin = 160 },
		layer(EMBERS, { n = 8, speed = { 100, 600 }, tint = { 255, 214, 92 } }),
	},
	purse_coin = { -- a coin of a sale reaches the counter
		{ sprite = "star", n = 3, life = 0.35, speed = { 60, 170 }, size = { 22, 0 }, tint = { 255, 240, 160 }, spin = 160 },
	},
	purse_full = { -- the last one
		layer(SHEEN, { size = { 80, 230 }, tint = GOLD }),
		layer(BOOK, { sprite = "bloom", life = 0.6, size = { 200, 260 }, tint = GOLD }),
		layer(SHOCK, { life = 0.45, size = { 30, 190 }, tint = GOLD }),
		{ sprite = "coin", n = 11, life = { 0.8, 1.15 }, speed = { 280, 580 }, drag = 0.8, spread = 80, size = { 30, 30, 22 }, tint = GOLD, spin = 60, pull = 1150 },
		{ sprite = "star", n = 12, life = 0.6, speed = { 120, 360 }, size = { 30, 0 }, tint = { 255, 240, 160 }, spin = 200 },
		layer(EMBERS, { tint = { 255, 214, 92 } }),
	},
	upgrade = { -- a new level on the workshop's stage
		layer(SHEEN, { size = { 140, 360 } }),
		layer(BOOK, { sprite = "rune", life = 0.9, size = { 300, 400 }, tint = "accent", fade = { 0.2, 0.3, 1 }, light = 0.6 }),
		layer(BOOK, { sprite = "swirl", life = 0.5, size = { 300, 340 } }),
		layer(SPIN, { sprite = "star_spin", n = 6, spread = 70, speed = { 380, 700 }, delay = 0.1 }),
		layer(BOOK, { sprite = "bloom", life = 0.6, size = { 330, 410 }, delay = 0.16, tint = "accent" }),
		layer(TWINKLES, { spots = { n = 6, out = 130, every = 0.06, skip = 5 }, delay = 0.25, size = { 56, 56 } }),
		layer(SHOCK, { life = 0.45, size = { 60, 330 } }),
		layer(RAYS, { speed = { 400, 860 } }),
		{ sprite = "cube", n = 14, life = 0.9, speed = { 220, 560 }, size = { 24, 8 }, tint = "main", spin = 320, pull = 600 },
		{ sprite = "star", n = 9, life = 0.65, speed = { 140, 420 }, size = { 32, 0 }, tint = "accent", spin = 220 },
		layer(EMBERS, { speed = { 160, 1100 } }),
	},
	tierup = { -- a new tier
		layer(SHEEN, { life = 0.45, size = { 200, 560 } }),
		layer(BOOK, { sprite = "rune", life = 1.3, size = { 420, 620 }, fade = { 0.2, 0.3, 1 } }),
		layer(BOOK, { sprite = "beam", life = 0.9, size = { 420, 560 }, fade = { 0.55, 0.6, 1 }, delay = 0.12 }),
		layer(BOOK, { sprite = "boom", life = 0.65, size = { 360, 430 } }),
		layer(SPIN, { sprite = "star_spin", n = 12, speed = { 420, 900 }, size = { 46, 46, 28 }, life = { 1, 1.6 }, delay = 0.06 }),
		layer(BOOK, { sprite = "shock", life = 0.7, size = { 520, 640 }, delay = 0.1, tint = "accent" }),
		layer(BOOK, { sprite = "bloom", life = 0.7, size = { 440, 560 }, delay = 0.24, tint = "white" }),
		layer(TWINKLES, { spots = { n = 9, out = 190, every = 0.07, skip = 4 }, delay = 0.35, size = { 72, 72 } }),
		layer(SHOCK, { life = 0.6, size = { 60, 480 }, tint = "accent" }),
		layer(SHOCK, { life = 0.6, size = { 40, 360 }, delay = 0.12 }),
		{ sprite = "cube", n = 26, life = 1.2, speed = { 260, 820 }, size = { 32, 10 }, tint = "main", spin = 360, pull = 700 },
		layer(RAYS, { n = 20, life = 0.55, speed = { 420, 1000 }, size = { 70, 12 } }),
		{ sprite = "star", n = 14, life = 0.95, speed = { 160, 540 }, size = { 44, 0 }, tint = "accent", spin = 240 },
		layer(EMBERS, { n = 26, life = { 0.8, 1.8 }, speed = { 200, 1500 }, size = { 7, 18, 0 } }),
	},
	confetti = { -- thrown up, then it flutters down
		{ sprite = "confetti", n = 24, life = { 1.3, 2.1 }, speed = { 380, 1150 }, drag = 2.6, spread = 100, size = { 26, 26, 22 }, tint = "main", spin = 160, pull = 900, fade = { 0, 0, 1 } },
		{ sprite = "confetti", n = 24, life = { 1.3, 2.1 }, speed = { 380, 1150 }, drag = 2.6, spread = 100, size = { 26, 26, 22 }, tint = "accent", spin = 160, pull = 900, fade = { 0, 0, 1 } },
		{ sprite = "confetti", n = 10, life = { 1.3, 2.1 }, speed = { 380, 1250 }, drag = 2.6, spread = 100, size = { 20, 20, 16 }, tint = "white", spin = 160, pull = 900, fade = { 0, 0, 1 } },
	},
	glints = { -- looping: something precious catches the light
		{ sprite = "twinkle", rate = 3, n = 1, life = { 0.5, 0.9 }, speed = { 0, 0 }, size = { 42, 42 }, tint = "accent", even = true },
		{ sprite = "star", rate = 3, n = 1, life = { 0.5, 1 }, speed = { 0, 12 }, size = { 0, 24, 0 }, tint = "accent", spin = 50 },
	},
	motes = { -- looping: lights drifting up behind something, over a whole screen
		{ sprite = "glow", rate = 9, n = 1, life = { 2, 3.6 }, speed = { 30, 110 }, spread = 14, size = { 0, 22, 0 }, fade = { 0.2, 0.2, 1 }, tint = "main", wild = 0.6 },
		{ sprite = "star", rate = 5, n = 1, life = { 1.6, 3 }, speed = { 40, 120 }, spread = 14, size = { 0, 13, 0 }, fade = { 0.1, 0.1, 1 }, tint = "accent", wild = 0.6, spin = 60 },
	},
} :: { [string]: { Layer } }

-- new ones for whoever needs them, each led by a moving picture
Effects.Screen.poof = { -- something small goes away
	layer(BOOK, { sprite = "poof", life = 0.65, size = { 130, 165 } }),
	{ sprite = "cube", n = 7, life = 0.6, speed = { 120, 320 }, size = { 18, 6 }, tint = "main", spin = 260, pull = 500 },
}
Effects.Screen.boom = { -- something is blown up
	layer(SHEEN, { size = { 160, 380 } }),
	layer(BOOK, { sprite = "boom", life = 0.6, size = { 260, 320 }, tint = { 255, 170, 60 } }),
	layer(BOOK, { sprite = "shock", life = 0.55, size = { 340, 420 }, delay = 0.05, tint = { 255, 214, 130 } }),
	layer(BOOK, { sprite = "poof", life = 0.8, spots = { n = 5, out = 74, every = 0.04 }, delay = 0.18, speed = { 20, 60 }, size = { 84, 120 }, tint = { 130, 118, 150 } }),
	layer(RAYS, { n = 16, speed = { 380, 900 }, tint = { 255, 200, 80 } }),
	{ sprite = "cube", n = 14, life = 0.9, speed = { 240, 700 }, size = { 24, 8 }, tint = "main", spin = 340, pull = 900 },
	layer(EMBERS, { n = 18, tint = { 255, 160, 60 }, pull = 260 }),
}
Effects.Screen.zap = { -- charged, switched on
	layer(SHEEN, { size = { 90, 240 } }),
	layer(BOOK, { sprite = "zap", life = 0.4, size = { 210, 240 } }),
	layer(BOOK, { sprite = "zap", life = 0.35, size = { 150, 180 }, delay = 0.12, tint = "white" }),
	layer(SHOCK, { life = 0.35, size = { 40, 190 } }),
	layer(RAYS, { n = 9, life = 0.25 }),
	layer(EMBERS, { n = 9, tint = "main" }),
}
Effects.Screen.tickets = { -- claw tickets or a worker's
	layer(BOOK, { sprite = "shock", life = 0.45, size = { 130, 170 } }),
	layer(SPIN, { sprite = "ticket_spin", n = 9, spread = 75, size = { 46, 46, 36 }, speed = { 300, 640 }, drag = 1.6, pull = 760, life = { 1, 1.6 }, wind = 40 }),
	layer(TWINKLES, { spots = { n = 4, out = 74, every = 0.08 }, delay = 0.12 }),
	layer(EMBERS, { n = 8, tint = "main" }),
}
Effects.Screen.stars = { -- a level, a full set, something finished
	layer(SHEEN),
	layer(BOOK, { sprite = "bloom", life = 0.6, size = { 220, 280 } }),
	layer(SPIN, { sprite = "star_spin", n = 11, spread = 85, size = { 40, 40, 26 } }),
	layer(TWINKLES, { spots = { n = 5, out = 86, every = 0.07, skip = 2 }, delay = 0.12 }),
	layer(EMBERS),
}
Effects.Screen.gems = { -- something rare to keep
	layer(SHEEN),
	layer(BOOK, { sprite = "rune", life = 0.8, size = { 170, 240 }, tint = "accent", fade = { 0.1, 0.25, 1 } }),
	layer(SPIN, { sprite = "gem_spin", n = 9, spread = 80, size = { 40, 40, 28 } }),
	layer(BOOK, { sprite = "bloom", life = 0.55, size = { 200, 250 }, tint = "accent" }),
	layer(TWINKLES, { spots = { n = 5, out = 84, every = 0.07, skip = 2 }, delay = 0.12 }),
}
Effects.Screen.petals = { -- looping: petals blown across a screen
	{ sprite = "petal_spin", rate = 7, n = 1, life = { 2.5, 4 }, speed = { 20, 70 }, spread = 180, size = { 0, 26, 18 }, fade = { 0, 0, 1 }, tint = "main", pull = 34, wind = 46, spin = 40 },
}
Effects.Screen.bubbles = { -- looping: they rise, wobble and pop
	{ sprite = "bubble", rate = 5, n = 1, life = { 1.4, 2.4 }, speed = { 40, 110 }, spread = 16, size = { 30, 44 }, tint = "main", wind = 6 },
}
-- the moment an effect's blow lands: { seconds after it starts, how long its particles all but stop }.
-- Not with Reduce flashing
Effects.Hold = { tierup = { 0.13, 0.07 }, upgrade = { 0.2, 0.05 }, boom = { 0.07, 0.06 }, reveal_primal = { 0.5, 0.07 }, reveal_mythic = { 0.62, 0.07 }, reveal_divine = { 1.06, 0.08 },
	reveal_eternal = { 0.9, 0.08 }, reveal_paradox = { 1.2, 0.08 }, reveal_singularity = { 1.16, 0.1 } } :: { [string]: { number } }
Effects.Screen.appear = { -- drawn together out of nothing
	layer(BOOK, { sprite = "swirl", life = 0.6, size = { 260, 220 } }),
	layer(SHEEN, { delay = 0.42 }),
	layer(BOOK, { sprite = "bloom", life = 0.55, size = { 220, 280 }, delay = 0.42, tint = "accent" }),
	layer(EMBERS, { delay = 0.42 }),
}
Effects.Screen.embers = { -- looping: a fire along the bottom of something
	{ sprite = "flame", rate = 7, n = 1, life = { 0.5, 0.9 }, speed = { 30, 80 }, spread = 8, size = { 34, 20 }, tint = "main", wild = 0.4 },
	{ sprite = "star", rate = 10, n = 1, life = { 0.8, 1.6 }, speed = { 60, 190 }, spread = 22, size = { 4, 10, 0 }, tint = "accent", light = 1 },
}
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
-- on a screen a rarity also has moving pictures, timed to the high point of its effect
local function book(sprite: string, life: number, size: number, delay: number?, tint: any?, spots: any?): Layer
	return layer(BOOK, { sprite = sprite, life = life, size = { size * 0.85, size }, delay = delay, tint = tint or "main", spots = spots })
end
local function twinkles(n: number, out: number, delay: number, size: number?): Layer
	return layer(TWINKLES, { spots = { n = n, out = out, every = 0.06, skip = if n % 2 == 1 then 2 else 1 }, delay = delay, size = { size or 64, size or 64 } })
end
local function spin(sprite: string, n: number, delay: number?, more: Layer?): Layer
	return layer(layer(SPIN, { sprite = sprite, n = n, delay = delay, size = { 60, 60, 40 }, speed = { 420, 900 } }), more)
end
local ALONG = { n = 5, line = { -260, -170, 260, -170 }, every = 0.05 } -- the floor
local SOFT = { 0.25, 0.35, 1 } -- for what lies behind everything for long
local function behind(sprite: string, life: number, size: number, delay: number?, tint: any?): Layer
	return layer(book(sprite, life, size, delay, tint), { fade = if sprite == "beam" then { 0.6, 0.62, 1 } else SOFT })
end
local function bubbles(size: number, delay: number, tint: any, spots: any): Layer
	return { sprite = "bubble", n = 1, life = { 0.8, 1.4 }, speed = { 90, 240 }, spread = 14, size = { size * 0.7, size }, delay = delay, tint = tint, spots = spots }
end
local AQUA = { 0, 205, 220 }
local function cool(one: Layer, tint: any?): Layer -- keeps its color instead of starting white hot
	return layer(one, { hot = 0.12, tint = tint or one.tint })
end
local MOVING: { [string]: { Layer } } = {
	Common = { book("poof", 0.7, 150, 0, nil, { n = 3, line = { -150, -170, 150, -170 }, every = 0.05 }) },
	Uncommon = { book("shock", 0.55, 420), spin("star_spin", 6, 0.1, { spread = 40 }), twinkles(5, 180, 0.4) },
	Rare = { book("splash", 0.9, 620, 0.02), book("shock", 0.6, 460), book("shock", 0.65, 620, 0.16, "accent"), bubbles(80, 0.25, "accent", { n = 9, line = { -250, -190, 250, -190 }, every = 0.05, skip = 4 }), twinkles(6, 230, 0.3) },
	Epic = { behind("rune", 1.2, 640), book("swirl", 0.8, 620, 0, "accent"), spin("gem_spin", 10, 0.55), book("bloom", 0.6, 560, 0.6), twinkles(7, 250, 0.7) },
	Legendary = { behind("beam", 1.1, 760), book("boom", 0.7, 560), book("bloom", 0.8, 760, 0.12, GOLD), spin("star_spin", 8, 0.1), twinkles(9, 280, 0.35, 80) },
	Mythic = { behind("rune", 0.7, 700, 0, "accent"), book("swirl", 0.55, 640), book("shock", 0.6, 620, 0.5), book("bloom", 0.85, 820, 0.52), book("bloom", 0.75, 520, 0.66, "white"),
		spin("petal_spin", 26, 0.55, { life = { 1.4, 2.2 }, drag = 2.4, pull = 260, wind = 70, size = { 56, 56, 40 }, speed = { 300, 1100 } }), twinkles(9, 290, 0.8, 80) },
	Divine = { cool(behind("beam", 1.3, 900, 0.05)), cool(behind("rune", 1.5, 760, 0.2)), cool(book("boom", 0.7, 640, 0.95)), cool(book("bloom", 0.85, 900, 1, AQUA)), cool(spin("star_spin", 12, 1)), cool(twinkles(11, 310, 1.15, 88), "accent") },
	Astral = { behind("rune", 1.7, 720, 0, "accent"), book("twinkle", 0.6, 120, 0.05, "white", { n = 12, out = 330, every = 0.09 }), spin("star_spin", 12, 1.15), book("bloom", 0.8, 820, 1.15) },
	Primal = { layer(book("crack", 1.3, 900), { tint = { 255, 140, 50 } }), book("boom", 0.6, 260, 0, { 255, 150, 60 }, ALONG), book("boom", 0.6, 300, 0.45, nil, layer(ALONG, { skip = 2 })), book("flame", 0.7, 150, 0.6, { 255, 130, 40 }, ALONG), book("shock", 0.7, 800, 0.9) },
	Abyssal = { behind("beam", 1.6, 900, 0, "accent"), bubbles(120, 0.1, "main", { n = 14, line = { -300, -230, 300, -200 }, every = 0.08, skip = 5 }), book("swirl", 1, 700, 0.3), book("splash", 0.9, 800, 1.15), book("shock", 0.8, 800, 1.2, "accent") },
	Eternal = { behind("rune", 1.4, 800), book("swirl", 0.8, 680, 0, "accent"), book("bloom", 0.8, 860, 0.8), spin("gem_spin", 12, 0.82), twinkles(12, 330, 0.9, 72) },
	Paradox = { book("crack", 1.2, 860, 0, "white"), book("zap", 0.35, 460, 0, nil, { n = 5, out = 90, every = 0.2 }), book("boom", 0.7, 700, 1.1, "white"), book("shock", 0.7, 900, 1.15), spin("gem_spin", 10, 1.12, { pull = -500 }) },
	Infinite = { behind("rune", 1.8, 860), book("bloom", 0.7, 460, 0.1, nil, { n = 6, out = 210, every = 0.07 }), book("bloom", 0.9, 900, 0.9, "accent"), spin("star_spin", 14, 0.9), spin("gem_spin", 10, 0.95), twinkles(9, 300, 1) },
	Cosmic = { behind("rune", 1.6, 700, 0, "accent"), book("swirl", 1.1, 860), book("shock", 0.8, 900, 1.2), book("bloom", 0.9, 760, 1.25, "accent"), spin("star_spin", 16, 1.2, { pull = 200 }), twinkles(12, 340, 1.3, 80) },
	Singularity = { behind("rune", 1.1, 900), book("swirl", 1, 900), book("crack", 0.9, 900, 0.5, "white"), book("boom", 0.8, 900, 1.05), book("bloom", 0.9, 1100, 1.1, "white"), book("shock", 0.8, 1200, 1.2), spin("gem_spin", 16, 1.08), twinkles(12, 360, 1.3, 96) },
}
for rarity, layers in RevealEffects(layer, { STARS = STARS, CUBES = CUBES, RING = RING, FLASH = FLASH, PUFF = PUFF, CONFETTI = CONFETTI, SPARKS = SPARKS }) do
	local screen = {}
	for i, one in layers do
		one.z = one.z or if one.sprite == "glow" then -5 else -3 -- behind the prize, never over it
		screen[i] = flat(one)
	end
	table.move(MOVING[rarity] or {}, 1, #(MOVING[rarity] or {}), #screen + 1, screen)
	Effects.List[Effects.reveal(rarity)] = layers
	Effects.Screen[Effects.reveal(rarity)] = screen
end

return Effects
