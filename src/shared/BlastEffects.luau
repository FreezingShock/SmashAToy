-- The particles of the weapons that shoot, are thrown or explode, in the layers of Effects.luau, which adds them to its
-- list (a name used in both places means this one). `layer(base, changes)` copies a base with changes.
return function(layer: any, base: any): { [string]: { any } }
	return {
		explosion = {
			layer(base.FLASH, { size = { 5, 14, 7 }, tint = "main" }),
			layer(base.RING, { size = { 1, 15, 19 }, tint = "main" }),
			layer(base.SPARKS, { n = 24, speed = { 30, 56 }, size = { 2.2, 1.4, 0 } }),
			layer(base.PUFF, { n = 9, size = { 2, 5, 6 }, speed = { 6, 16 }, life = { 0.8, 1.4 }, tint = { 110, 100, 125 }, light = 0 }),
			layer(base.PUFF, { n = 9, size = { 1.8, 3.4, 1 }, speed = { 6, 14 }, life = { 0.25, 0.5 }, tint = "main", light = 0.9 }),
		},
		embers = { -- after a blast: sparks that float up and wander, long after the bang
			layer(base.STARS, { n = 12, life = { 0.7, 1.5 }, speed = { 6, 20 }, size = { 0.5, 0.9, 0 }, pull = 4, drag = 2.4 }),
			layer(base.CUBES, { n = 10, tint = "accent", light = 1, size = { 0.5, 0.4, 0.05 }, spread = 60, speed = { 18, 34 }, pull = -34, life = { 0.7, 1.2 } }),
		},
	}
end
