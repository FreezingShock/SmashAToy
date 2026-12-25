-- The particles of the weapons held in the hand, in the layers of Effects.luau, which adds them to its
-- list (a name used in both places means this one). `layer(base, changes)` copies a base with changes.
-- They are played in the colors of the weapon's stage (Shared/WeaponGlow): "main" and "accent". Every
-- stage plays all of it, the first one greyed; higher ones only play it bigger, so do not use `tier`
-- here. Every weapon hits in a shape of its own, so it reads without color. What is played with a `way` flies along the blow.
--   <weapon>_hit   a blow lands        <weapon>_end   the last blow of a combo, toy or not
--   <weapon>_air   a swing at nothing  <weapon>_shed* off a swing    <weapon>_aura* always
return function(layer: any, base: any): { [string]: { any } }
	local STARS, CUBES, RING, FLASH, PUFF, SPARKS, GLINT = base.STARS, base.CUBES, base.RING, base.FLASH, base.PUFF, base.SPARKS, base.GLINT

	-- shapes shared by several weapons ---------------------------------------------------------
	-- a soft ball of light that lasts long enough to be seen as a glow, not a blink
	local BLOOM = layer(FLASH, { size = { 1.5, 5, 6.5 }, life = { 0.3, 0.3 }, fade = { 0.35, 0.6, 1 } })
	-- a ring standing across the blow, thrown forward
	local CONE = layer(RING, { ahead = true, flat = true, speed = { 14, 14 }, drag = 3, life = { 0.32, 0.32 }, size = { 0.6, 4, 5.5 } })
	-- lines of light flying on along the blow
	local LANCE = layer(SPARKS, { ahead = true, spread = 16, pull = 0, drag = 2, speed = { 26, 48 }, size = { 2.6, 1.8, 0 }, tint = "main" })
	-- lines of light in even spokes, facing the camera
	local function spokes(n: number, out: number, changes: any): any
		return layer(layer(SPARKS, { n = 1, spread = 0, pull = 0, drag = 5, speed = { 26, 30 }, life = { 0.26, 0.32 }, size = { 3.2, 2.4, 0 }, tint = "main",
			spots = { n = n, out = out } }), changes)
	end
	-- lit blocks that are thrown out and fall
	local EMBERS = layer(CUBES, { light = 1, tint = "accent", spread = 180, size = { 0.46, 0.4, 0 }, speed = { 10, 24 }, pull = -34, life = { 0.4, 0.85 } })
	-- round the floor under a heavy landing
	local function rollers(n: number, changes: any): any
		return layer(layer(PUFF, { n = 1, floor = true, spread = 8, speed = { 16, 22 }, drag = 4, size = { 1, 2.6, 3.4 }, life = { 0.45, 0.8 }, pull = 1,
			spots = { n = n, out = 0.8 } }), changes)
	end
	-- what a weapon sheds: at its end, left hanging in the air
	local SHED = layer(GLINT, { sprite = "glow", rate = 60, life = { 0.25, 0.5 }, speed = { 0.2, 1.4 }, size = { 1.1, 0.6, 0 }, fade = { 0.45, 0.6, 1 }, pull = 0, tint = "main" })
	local DRIFT = layer(GLINT, { rate = 7, life = { 0.5, 1 }, speed = { 0.4, 1.6 }, size = { 0, 0.62, 0 }, pull = 1.4 })

	return {
		-- the two top stages of every weapon: held (client/StageIdle), and on every hit (client/Impact)
		crystal_idle = { -- in units of how wide the weapon is
			layer(GLINT, { sprite = "glow", rate = 4, locked = true, life = { 1, 1.4 }, speed = { 0, 0.05 }, size = { 1.4, 2.5, 2 }, fade = { 1, 0.72, 1 }, light = 0.6, pull = 0, spin = 0, tint = "main" }),
			layer(GLINT, { sprite = "glow", rate = 2, locked = true, life = { 1, 1.4 }, speed = { 0, 0.05 }, size = { 2.2, 3.8, 3.2 }, fade = { 1, 0.84, 1 }, light = 0.6, pull = 0, spin = 0, tint = "accent" }),
			layer(GLINT, { rate = 4, life = { 0.5, 1 }, speed = { 0.8, 1.8 }, size = { 0, 0.7, 0 }, pull = 0.6, light = 0.5, tint = "main" }),
			layer(GLINT, { rate = 4, life = { 0.5, 1 }, speed = { 0.8, 1.8 }, size = { 0, 0.7, 0 }, pull = 0.6, light = 0.5, tint = "accent" }),
			layer(GLINT, { rate = 3, life = { 0.5, 1 }, speed = { 0.8, 1.8 }, size = { 0, 0.6, 0 }, pull = 0.6, light = 0.5, tint = "white" }), -- gold (WeaponGlow.glint)
		},
		crystal_hit = { -- it shatters: a flash with facets, slivers, and glitter that hangs
			layer(BLOOM, { size = { 2.2, 6, 7.6 }, fade = { 0.5, 0.74, 1 }, life = { 0.3, 0.3 }, light = 0.6 }),
			spokes(6, 1, { size = { 5, 4, 0 }, life = { 0.3, 0.36 }, light = 0.5, tint = "accent" }),
			spokes(6, 0.8, { size = { 3, 2.2, 0 }, life = { 0.26, 0.32 }, light = 0.5, tint = "main", spots = { n = 6, out = 0.8, start = 30 } }),
			layer(CUBES, { n = 6, light = 0.4, tint = "accent", spread = 180, flip = true, size = { 0.7, 0.6, 0 }, speed = { 14, 30 }, pull = -30, life = { 0.5, 0.95 } }),
			layer(CUBES, { n = 6, light = 0.4, tint = { 144, 60, 255 }, spread = 180, flip = true, size = { 0.7, 0.6, 0 }, speed = { 14, 30 }, pull = -30, life = { 0.5, 0.95 } }),
			layer(STARS, { n = 6, light = 0.4, tint = "white", speed = { 8, 26 }, drag = 6, pull = -2, size = { 0.3, 1.2, 0 }, life = { 0.6, 1.2 } }),
			layer(STARS, { n = 6, light = 0.4, tint = "main", speed = { 8, 26 }, drag = 6, pull = -2, size = { 0.3, 1.2, 0 }, life = { 0.6, 1.2 } }),
			layer(RING, { size = { 0.6, 7, 9 }, life = { 0.34, 0.34 }, tint = "main", delay = 0.05 }),
		},
		cosmic_idle = {
			layer(GLINT, { sprite = "glow", rate = 3, locked = true, life = { 1, 1.4 }, speed = { 0, 0.05 }, size = { 1.6, 2.8, 2.2 }, fade = { 1, 0.78, 1 }, pull = 0, spin = 0, tint = "main" }),
			layer(GLINT, { rate = 5, life = { 0.6, 1.1 }, speed = { 0.4, 1.4 }, size = { 0, 0.5, 0 }, pull = 0, tint = "white" }),
		},
		cosmic_head = { -- the star at the front of a revolving streak, and the dust it leaves
			layer(GLINT, { sprite = "star", rate = 24, locked = true, life = { 0.05, 0.08 }, speed = { 0, 0 }, size = { 0.7, 0.8, 0.5 }, fade = { 0, 0, 0.4 }, pull = 0, spin = 200, tint = "white" }),
			layer(GLINT, { rate = 12, life = { 0.3, 0.6 }, speed = { 0.1, 0.6 }, size = { 0.35, 0.28, 0 }, pull = 0, tint = "main" }),
		},
		cosmic_hit = { -- light falls in, then a little galaxy turns out of it
			layer(RING, { size = { 7, 3, 0.4 }, life = { 0.16, 0.16 }, tint = "accent" }),
			layer(BLOOM, { size = { 2.2, 7, 9.5 }, fade = { 0.5, 0.7, 1 }, life = { 0.4, 0.4 }, delay = 0.06 }),
			layer(SPARKS, { n = 1, spread = 0, pull = 0, drag = 4, speed = { 16, 20 }, life = { 0.4, 0.55 }, size = { 2.6, 1.8, 0 }, tint = "main", delay = 0.06, spots = { n = 10, out = 0.5, grow = 3, turn = 540, way = 65, every = 0.014 } }),
			layer(SPARKS, { n = 1, spread = 0, pull = 0, drag = 4, speed = { 16, 20 }, life = { 0.4, 0.55 }, size = { 2.6, 1.8, 0 }, tint = "accent", delay = 0.06, spots = { n = 10, out = 0.5, grow = 3, start = 180, turn = 540, way = 65, every = 0.014 } }),
			layer(PUFF, { n = 5, light = 0.9, tint = "main", size = { 1.4, 3.4, 4.2 }, fade = { 0.6, 0.75, 1 }, speed = { 2, 7 }, life = { 0.5, 0.9 }, delay = 0.06 }),
			layer(STARS, { n = 10, tint = "white", speed = { 10, 30 }, drag = 5, pull = 0, size = { 0.3, 1.2, 0 }, life = { 0.6, 1.2 }, delay = 0.06 }),
			layer(RING, { size = { 0.6, 9, 12 }, life = { 0.45, 0.45 }, tint = "main", delay = 0.1 }),
		},

		blink = { -- the body jumps to another side of the toy
			layer(PUFF, { n = 5, size = { 0.6, 1.6, 2 }, life = { 0.3, 0.5 }, tint = "main", light = 0.7 }),
			layer(EMBERS, { n = 7, speed = { 5, 12 }, pull = 6 }),
		},

		-- the hammer: a heavy ring, a star of light, blocks thrown up
		hammer_hit = {
			layer(BLOOM, { size = { 2, 6, 8 } }),
			layer(RING, { size = { 0.6, 7, 9 }, life = { 0.3, 0.3 }, tint = "main" }),
			layer(RING, { size = { 0.4, 4.6, 6 }, life = { 0.36, 0.36 }, delay = 0.06, tint = "accent" }),
			spokes(8, 0.8, {}),
			layer(EMBERS, { n = 12 }),
			layer(PUFF, { n = 5, size = { 0.8, 2.2, 2.8 }, speed = { 6, 13 } }),
			spokes(8, 1.4, { size = { 4.6, 3.4, 0 }, tint = "accent", spots = { n = 8, out = 1.4, start = 22 } }),
			layer(CONE, { tint = "main", size = { 1, 7, 9.5 } }),
			layer(STARS, { n = 7, tint = "white", speed = { 10, 26 } }),
		},
		hammer_end = { -- the ground jumps
			layer(BLOOM, { size = { 3, 10, 13 }, life = { 0.4, 0.4 } }),
			layer(RING, { flat = true, size = { 1, 13, 17 }, life = { 0.45, 0.45 }, tint = "main" }),
			layer(RING, { flat = true, size = { 0.6, 9, 12 }, life = { 0.5, 0.5 }, delay = 0.09, tint = "accent" }),
			layer(RING, { flat = true, size = { 0.6, 6, 8 }, life = { 0.5, 0.5 }, delay = 0.18, tint = "main" }),
			rollers(10, {}),
			layer(SPARKS, { n = 1, floor = true, spread = 6, pull = -20, drag = 2, speed = { 18, 28 }, size = { 3, 2, 0 }, life = { 0.35, 0.6 }, tint = "main", lift = 40, spots = { n = 12, out = 1 } }),
			layer(EMBERS, { n = 18, spread = 45, speed = { 16, 34 }, pull = -50 }),
			-- pillars of light walk outward
			layer(SPARKS, { n = 1, floor = true, lift = 90, spread = 2, pull = 0, drag = 3, speed = { 16, 22 }, size = { 4.4, 3.6, 0 }, life = { 0.3, 0.42 }, tint = "accent", delay = 0.05, spots = { n = 8, out = 2.6 } }),
			layer(SPARKS, { n = 1, floor = true, lift = 90, spread = 2, pull = 0, drag = 3, speed = { 22, 28 }, size = { 5.6, 4.6, 0 }, life = { 0.34, 0.46 }, tint = "main", delay = 0.14, spots = { n = 11, out = 4.6, start = 16 } }),
			layer(STARS, { n = 9, tint = "white", spread = 60, speed = { 12, 34 }, pull = -14, life = { 0.6, 1.1 } }),
		},
		hammer_air = {
			layer(BLOOM, { size = { 1, 3.4, 4.4 }, life = { 0.2, 0.2 } }),
			layer(CONE, { tint = "main", size = { 0.8, 4.4, 6 } }),
			layer(LANCE, { n = 7 }),
			layer(CONE, { tint = "accent", size = { 0.5, 3, 4.2 }, speed = { 26, 26 }, delay = 0.04 }),
			layer(EMBERS, { n = 6, ahead = true, spread = 30, speed = { 14, 26 } }),
		},
		hammer_shed = { layer(SHED, { size = { 1.7, 0.9, 0 } }), layer(SHED, { sprite = "cube", rate = 22, size = { 0.34, 0.26, 0 }, pull = -10, spin = 240, fade = { 0, 0, 1 }, tint = "accent" }) },
		hammer_aura = { layer(DRIFT) },

		-- the bat: one clean star and the ball gone, a comet along the blow
		bat_hit = {
			layer(BLOOM, { size = { 2.4, 7, 9 }, life = { 0.26, 0.26 } }),
			spokes(5, 1, { size = { 4.6, 3.6, 0 }, life = { 0.3, 0.34 }, tint = "accent" }),
			spokes(5, 0.8, { size = { 2.8, 2, 0 }, tint = "main", spots = { n = 5, out = 0.8, start = 36 } }),
			layer(CONE, { tint = "main", size = { 1, 6, 8.5 }, speed = { 20, 20 } }),
			layer(LANCE, { n = 10, speed = { 34, 62 } }),
			layer(STARS, { n = 9, tint = "accent", speed = { 14, 30 } }),
			layer(CONE, { tint = "accent", size = { 0.7, 4.4, 6.4 }, speed = { 34, 34 }, delay = 0.05 }),
			layer(EMBERS, { n = 12, ahead = true, spread = 50, speed = { 16, 36 } }),
		},
		bat_end = {
			layer(BLOOM, { size = { 3.4, 11, 14 }, life = { 0.4, 0.4 } }),
			layer(CONE, { tint = "main", size = { 1, 8, 11 }, speed = { 26, 26 } }),
			layer(CONE, { tint = "accent", size = { 0.8, 6, 8.5 }, speed = { 40, 40 }, delay = 0.05 }),
			layer(CONE, { tint = "main", size = { 0.6, 4, 6 }, speed = { 54, 54 }, delay = 0.1 }),
			layer(LANCE, { n = 18, speed = { 40, 80 }, size = { 3.6, 2.6, 0 }, life = { 0.25, 0.5 } }),
			layer(STARS, { n = 14, ahead = true, spread = 40, tint = "accent", speed = { 18, 40 }, pull = -20, life = { 0.4, 0.8 } }),
			spokes(10, 1.4, { size = { 6, 4.6, 0 }, life = { 0.34, 0.4 }, tint = "accent" }),
			layer(EMBERS, { n = 20, ahead = true, spread = 60, speed = { 18, 42 } }),
		},
		bat_air = {
			layer(CONE, { tint = "main", size = { 0.8, 4, 5.6 } }),
			layer(LANCE, { n = 9, spread = 10 }),
			layer(STARS, { n = 3, ahead = true, spread = 30, tint = "accent", speed = { 12, 22 } }),
		},
		bat_shed = { layer(SHED, { size = { 1.4, 0.8, 0 } }), layer(SHED, { sprite = "star", rate = 20, size = { 0.2, 0.8, 0 }, fade = { 0, 0, 1 }, spin = 200, tint = "accent" }) },
		bat_aura = { layer(DRIFT) },

		-- the nunchucks: two quick crossed cuts of light
		chuck_hit = {
			layer(BLOOM, { size = { 1, 3.4, 4.4 }, life = { 0.18, 0.18 } }),
			layer(SPARKS, { n = 1, spread = 0, pull = 0, drag = 6, speed = { 30, 30 }, life = { 0.2, 0.2 }, size = { 3.4, 2.6, 0 }, tint = "main", spots = { n = 4, out = 0.5, start = 45 } }),
			layer(RING, { size = { 0.3, 3.4, 4.2 }, life = { 0.2, 0.2 }, tint = "accent" }),
			layer(EMBERS, { n = 4 }),
			layer(RING, { size = { 0.3, 4.6, 6 }, life = { 0.24, 0.24 }, tint = "main", delay = 0.05 }),
			layer(STARS, { n = 4, tint = "white", speed = { 10, 22 }, life = { 0.3, 0.5 } }),
		},
		chuck_end = {
			layer(BLOOM, { size = { 2.4, 8, 10 }, life = { 0.34, 0.34 } }),
			layer(SPARKS, { n = 1, spread = 0, pull = 0, drag = 4, speed = { 26, 26 }, life = { 0.34, 0.34 }, size = { 2.8, 2.2, 0 }, tint = "main", spots = { n = 12, out = 1.6, way = 70, every = 0.012 } }),
			layer(RING, { size = { 0.6, 8, 10.5 }, life = { 0.34, 0.34 }, tint = "main" }),
			layer(RING, { size = { 0.4, 5, 7 }, life = { 0.34, 0.34 }, delay = 0.08, tint = "accent" }),
			layer(EMBERS, { n = 14 }),
		},
		chuck_air = {
			layer(BLOOM, { size = { 0.7, 2, 2.6 }, life = { 0.14, 0.14 } }),
			layer(LANCE, { n = 4, spread = 24, size = { 1.7, 1.2, 0 } }),
		},
		chuck_shed = { layer(SHED, { rate = 70, size = { 1, 0.5, 0 }, life = { 0.18, 0.35 } }) },
		chuck_aura = { layer(DRIFT, { rate = 6 }) },

		-- the fists: a ring of air knocked through what is hit
		punch_hit = {
			layer(BLOOM, { size = { 1.2, 4, 5 }, life = { 0.18, 0.18 } }),
			layer(CONE, { tint = "main", size = { 0.4, 3.4, 4.8 }, life = { 0.24, 0.24 } }),
			spokes(6, 0.5, { size = { 2.2, 1.6, 0 }, life = { 0.18, 0.22 }, tint = "accent" }),
			layer(STARS, { n = 4, tint = "white", speed = { 10, 20 }, life = { 0.25, 0.4 } }),
			layer(CONE, { tint = "accent", size = { 0.4, 2.6, 3.8 }, speed = { 28, 28 }, delay = 0.04 }),
			layer(EMBERS, { n = 6, speed = { 10, 22 } }),
		},
		punch_end = {
			layer(BLOOM, { size = { 2.6, 9, 12 }, life = { 0.36, 0.36 } }),
			layer(CONE, { tint = "main", size = { 0.8, 7, 9.5 }, speed = { 18, 18 } }),
			layer(CONE, { tint = "accent", size = { 0.6, 5, 7 }, speed = { 34, 34 }, delay = 0.06 }),
			spokes(10, 1, { size = { 4, 3, 0 }, life = { 0.3, 0.36 } }),
			layer(RING, { flat = true, size = { 1, 11, 14 }, life = { 0.42, 0.42 }, delay = 0.04, tint = "main" }),
			layer(STARS, { n = 12, tint = "accent", speed = { 14, 30 } }),
			layer(PUFF, { n = 6, size = { 0.8, 2.4, 3 }, speed = { 8, 16 } }),
			layer(CONE, { tint = "main", size = { 0.5, 4, 5.5 }, speed = { 50, 50 }, delay = 0.1 }),
			layer(EMBERS, { n = 16, speed = { 14, 32 } }),
		},
		punch_air = { -- the air itself is knocked away
			layer(BLOOM, { size = { 0.8, 2.6, 3.4 }, life = { 0.16, 0.16 } }),
			layer(CONE, { tint = "main", size = { 0.5, 3.6, 5 }, life = { 0.28, 0.28 }, speed = { 18, 18 } }),
			layer(CONE, { tint = "accent", size = { 0.4, 2.4, 3.6 }, life = { 0.28, 0.28 }, speed = { 30, 30 }, delay = 0.04 }),
			layer(LANCE, { n = 6, spread = 14, size = { 2, 1.4, 0 } }),
		},
		punch_shed = { layer(SHED, { rate = 50, size = { 0.9, 0.5, 0 }, life = { 0.14, 0.28 } }) },
		punch_aura = { layer(DRIFT, { rate = 4, size = { 0, 0.45, 0 } }) },

		-- the drill: sparks screwed out of the hole
		drill_hit = {
			layer(BLOOM, { size = { 1.4, 4.4, 5.4 }, life = { 0.18, 0.18 } }),
			layer(SPARKS, { n = 1, spread = 6, pull = -16, drag = 2, speed = { 18, 32 }, life = { 0.24, 0.42 }, size = { 2.9, 2.1, 0 }, tint = "main", spots = { n = 9, out = 0.7, way = 62, every = 0.01 } }),
			layer(EMBERS, { n = 6, speed = { 10, 24 } }),
			layer(PUFF, { n = 1, size = { 0.5, 1.5, 2 }, life = { 0.35, 0.6 } }),
			layer(RING, { size = { 0.4, 3.4, 4.4 }, life = { 0.2, 0.2 }, tint = "accent" }),
			layer(SPARKS, { n = 4, tint = "white", speed = { 24, 44 } }),
		},
		drill_end = {
			layer(BLOOM, { size = { 2.4, 8, 10 }, life = { 0.34, 0.34 } }),
			layer(SPARKS, { n = 1, spread = 4, pull = -10, drag = 2, speed = { 20, 30 }, life = { 0.3, 0.55 }, size = { 3, 2.2, 0 }, tint = "main", spots = { n = 12, out = 0.6, grow = 2.6, turn = 720, way = 60, every = 0.015 } }),
			layer(RING, { size = { 0.5, 7, 9 }, life = { 0.32, 0.32 }, tint = "accent" }),
			layer(EMBERS, { n = 14 }),
		},
		drill_work = { -- hot metal off the point, all the time it turns
			layer(SHED, { rate = 28, size = { 2.4, 1.6, 0 }, life = { 0.1, 0.18 } }),
			layer(GLINT, { sprite = "streak", rate = 50, along = true, life = { 0.16, 0.36 }, speed = { 12, 26 }, size = { 1.6, 1.1, 0 }, pull = -24, drag = 1, spin = 0, tint = "accent" }),
		},
		drill_aura = { layer(DRIFT, { rate = 5 }) },

		-- the saw: a tail of sparks thrown up and over, the way the blade turns
		saw_hit = {
			layer(BLOOM, { size = { 1.3, 4, 5 }, life = { 0.16, 0.16 } }),
			layer(RING, { size = { 0.4, 3, 4 }, life = { 0.18, 0.18 }, tint = "accent" }),
			layer(EMBERS, { n = 4, spread = 40, speed = { 14, 28 } }),
			layer(SPARKS, { n = 8, spread = 20, pull = -46, drag = 1, speed = { 20, 40 }, life = { 0.3, 0.6 }, size = { 1.7, 1.2, 0 }, tint = "main" }),
			layer(SPARKS, { n = 3, spread = 30, pull = -46, drag = 1, speed = { 14, 30 }, life = { 0.3, 0.6 }, tint = "white" }),
			layer(PUFF, { n = 1, size = { 0.4, 1.2, 1.6 }, life = { 0.35, 0.6 } }),
		},
		saw_end = {
			layer(BLOOM, { size = { 2.4, 8, 10 }, life = { 0.34, 0.34 } }),
			layer(SPARKS, { n = 24, spread = 34, pull = -50, drag = 1, speed = { 26, 56 }, life = { 0.4, 0.85 }, size = { 2.4, 1.7, 0 }, tint = "main" }),
			layer(RING, { size = { 0.5, 7, 9 }, life = { 0.32, 0.32 }, tint = "accent" }),
			layer(EMBERS, { n = 12, spread = 60 }),
		},
		saw_work = {
			layer(SHED, { rate = 24, size = { 2.2, 1.4, 0 }, life = { 0.1, 0.18 } }),
			layer(GLINT, { sprite = "streak", rate = 44, spread = 26, along = true, life = { 0.2, 0.42 }, speed = { 14, 32 }, size = { 1.7, 1.2, 0 }, pull = -44, drag = 1, spin = 0, tint = "main" }),
		},
		saw_aura = { layer(DRIFT, { rate = 5 }) },
	}
end
