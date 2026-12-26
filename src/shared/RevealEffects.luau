-- What goes off when something of a rarity is revealed: one effect each, told apart by how it moves
-- before its color is read. Common puffs up dust, Uncommon is two fountains, Rare a splash, Epic a
-- spiral, Legendary a sunburst raining coins, Mythic is drawn in and blooms, Divine is a pillar of
-- light under shooting stars. Pure data, for Effects.luau, which also makes the flat ones for a screen.
--
-- Written for the claw's prize chamber: studs from the middle of the prize, which reaches about 2.6
-- each way; the floor is 4.5 under it and the picture ends about 6.5 over it and 11 to the sides.
type Layer = { [string]: any }

local FLOOR = -4.2
local COIN = { 255, 214, 92 }

return function(layer: (Layer, Layer?) -> Layer, base: { [string]: Layer }): { [string]: { Layer } }
	local STARS, CUBES, RING, FLASH = base.STARS, base.CUBES, base.RING, base.FLASH
	local PUFF, CONFETTI, SPARKS = base.PUFF, base.CONFETTI, base.SPARKS
	local COINS = layer(CUBES, { sprite = "coin", tint = COIN, size = { 0.9, 0.9, 0.7 }, light = 0.3, spin = 200, life = { 0.9, 1.4 } })

	local made: { [string]: { Layer } } = {
		-- a toy set down hard: dust along the floor, a few blocks hop
		Common = {
			layer(PUFF, { n = 3, spots = { n = 6, line = { -4.6, FLOOR, 4.6, FLOOR }, way = { -60, 60 } }, spread = 30, speed = { 3, 8 }, tint = "main", size = { 1.2, 3, 3.8 }, fade = { 0.1, 0.35, 1 } }),
			layer(CUBES, { n = 3, spots = { n = 4, line = { -3.4, FLOOR, 3.4, FLOOR }, way = { -24, 24 } }, spread = 12, speed = { 15, 23 }, pull = -42, life = { 0.7, 1 }, size = { 1, 0.95, 0.4 } }),
			layer(RING, { size = { 1, 8, 10 }, life = { 0.45, 0.45 } }),
		},
		-- two fountains of blocks lean together, three spurts each a little higher
		Uncommon = (function()
			local list = { layer(RING, { size = { 1, 9, 12 }, life = { 0.5, 0.5 } }) }
			for spurt = 0, 2 do
				local lift = 1 + spurt * 0.1
				table.insert(list, layer(CUBES, { n = 7, spots = { n = 2, line = { -6.4, FLOOR, 6.4, FLOOR }, way = { 9, -9 } }, spread = 10, delay = 0.06 + spurt * 0.17,
					speed = { 17 * lift, 27 * lift }, pull = -40, drag = 0.2, life = { 1, 1.35 }, size = { 0.9, 1, 0.4 }, tint = if spurt == 1 then "accent" else "main" }))
			end
			table.insert(list, layer(STARS, { n = 4, spots = { n = 4, line = { -6, 4.6, 6, 4.6 }, every = 0.06 }, delay = 0.45, speed = { 3, 8 }, life = { 0.45, 0.8 } }))
			return list
		end)(),
		-- something falls in water: three ripples, a crown of spray, drops left hanging at its tips
		Rare = {
			layer(FLASH, { size = { 3, 9, 4 } }),
			layer(RING, { size = { 1, 11, 15 }, life = { 0.55, 0.55 } }),
			layer(RING, { size = { 1, 9, 13 }, life = { 0.6, 0.6 }, delay = 0.15, tint = "accent" }),
			layer(RING, { size = { 1, 7, 11 }, life = { 0.65, 0.65 }, delay = 0.3 }),
			layer(SPARKS, { n = 3, spots = { n = 12, out = 2.6 }, spread = 3, delay = 0.1, speed = { 14, 30 }, drag = 2.5, pull = 0, life = { 0.5, 0.75 }, size = { 3.2, 2.7, 0 } }),
			layer(STARS, { n = 1, spots = { n = 12, out = 6.2, start = 15, every = 0.02 }, delay = 0.24, speed = { 0, 0.5 }, pull = -5, life = { 0.7, 1 }, size = { 0.3, 1.9, 0 } }),
			layer(CUBES, { n = 14, spread = 180, speed = { 14, 24 }, pull = -34, size = { 0.6, 0.55, 0.2 } }),
		},
		-- two arms of stars wind out from the prize, each star carried on round it
		Epic = {
			layer(FLASH, { size = { 4, 11, 5 }, life = { 0.4, 0.4 } }),
			layer(STARS, { n = 2, spots = { n = 22, out = 1.6, grow = 7.6, turn = 440, every = 0.028, way = 78 }, spread = 7, speed = { 5, 9 }, drag = 2, pull = 0, life = { 0.6, 0.95 }, size = { 0.7, 2.1, 0 }, tint = "accent" }),
			layer(STARS, { n = 2, spots = { n = 22, out = 1.6, grow = 7.6, start = 180, turn = 440, every = 0.028, way = 78 }, spread = 7, speed = { 5, 9 }, drag = 2, pull = 0, life = { 0.6, 0.95 }, size = { 0.7, 2.1, 0 }, tint = "main" }),
			layer(CUBES, { n = 1, spots = { n = 20, out = 2, grow = 6.6, start = 90, turn = 440, every = 0.03, way = 70 }, spread = 10, speed = { 6, 10 }, pull = 0, life = { 0.6, 0.9 }, size = { 0.7, 0.65, 0 } }),
			layer(RING, { size = { 2, 14, 19 }, life = { 0.55, 0.55 }, delay = 0.6, tint = "accent" }),
		},
		-- the sun comes up behind it, coins are thrown high, and more rain down
		Legendary = {
			layer(FLASH, { size = { 5, 16, 8 }, life = { 0.5, 0.5 } }),
			layer(SPARKS, { n = 2, spots = { n = 12, out = 2.4 }, spread = 1, speed = { 15, 19 }, drag = 1, pull = 0, life = { 0.55, 0.65 }, size = { 4.2, 3.6, 0 }, tint = "main" }),
			layer(SPARKS, { n = 1, spots = { n = 12, out = 2.4, start = 15 }, spread = 1, speed = { 11, 14 }, drag = 1, pull = 0, delay = 0.12, life = { 0.55, 0.65 }, size = { 3, 2.6, 0 } }),
			layer(COINS, { n = 22, spread = 46, speed = { 20, 30 }, pull = -40 }),
			layer(COINS, { n = 20, spread = 40, speed = { 22, 32 }, pull = -40, delay = 0.2 }),
			layer(STARS, { n = 1, spots = { n = 9, out = 5.6, start = -80, turn = 160, every = 0.05 }, delay = 0.25, speed = { 0, 0.3 }, pull = 0, life = { 0.6, 0.9 }, size = { 0.4, 2.9, 0 } }),
			layer(COINS, { n = 3, spots = { n = 11, line = { -9.5, 7, 9.5, 7 }, way = 180, every = 0.05, skip = 4 }, delay = 0.55, spread = 10, speed = { 2, 6 }, pull = -17, drag = 0.3, life = { 1.1, 1.5 } }),
			layer(RING, { size = { 2, 15, 21 }, life = { 0.6, 0.6 }, tint = COIN }),
		},
		-- light is pulled in from all round, holds a blink, and opens as a flower that sheds petals
		Mythic = {
			layer(SPARKS, { n = 2, spots = { n = 12, out = 10, way = 180 }, spread = 1, delay = 0.14, speed = { 23, 26 }, drag = 0, pull = 0, life = { 0.3, 0.36 }, size = { 2, 4, 1.4 }, fade = { 0.6, 0, 0.3 }, tint = "main" }),
			layer(RING, { size = { 17, 9, 1 }, fade = { 0.9, 0.2, 0 }, life = { 0.36, 0.36 }, delay = 0.14, tint = "accent" }),
			layer(FLASH, { size = { 4, 15, 7 }, life = { 0.45, 0.45 }, delay = 0.5 }),
			layer(STARS, { n = 9, spots = { n = 6, out = 2 }, spread = 15, speed = { 5, 28 }, drag = 4, pull = 0, delay = 0.5, life = { 0.9, 1.3 }, size = { 0.9, 2.1, 0 }, tint = "main" }),
			layer(STARS, { n = 5, spots = { n = 6, out = 2, start = 30 }, spread = 9, speed = { 4, 17 }, drag = 4, pull = 0, delay = 0.6, life = { 0.8, 1.2 }, size = { 0.7, 1.7, 0 }, tint = "white" }),
			layer(CONFETTI, { n = 6, spots = { n = 6, out = 4.4 }, spread = 40, speed = { 2, 7 }, pull = -5, delay = 0.74, life = { 1.3, 2 }, size = { 0.95, 0.95, 0.5 }, tint = "main" }),
		},
		-- light rises through the floor as a pillar, a halo closes over it, stars shoot past, and it all goes off
		Divine = (function()
			local AQUA = { 0, 205, 220 } -- Nate: clearly aqua, so nothing here is white
			local list = { layer(FLASH, { n = 1, spots = { n = 6, line = { 0, FLOOR, 0, 7 }, every = 0.04 }, size = { 3, 8, 4 }, fade = { 0.4, 0.45, 1 }, life = { 0.95, 0.95 } }) }
			for wave = 0, 6 do
				table.insert(list, layer(SPARKS, { n = 1, spots = { n = 8, line = { -5.2 + wave % 2 * 0.7, FLOOR, 4.5 + wave % 2 * 0.7, FLOOR }, way = 0 }, spread = 0, speed = { 19, 30 }, drag = 0, pull = 0, delay = 0.05 + wave * 0.12,
					life = { 0.38, 0.48 }, size = { 4, 5.4, 2.4 }, tint = if wave % 2 == 0 then "main" else AQUA }))
			end
			table.insert(list, layer(STARS, { n = 1, spots = { n = 20, out = 6.1, every = 0.025, way = 90 }, delay = 0.2, speed = { 1, 2 }, drag = 1, pull = 0, life = { 0.8, 1 }, size = { 0.5, 2.3, 0 }, tint = "main" }))
			for _, sprite in { "streak", "star" } do -- a shooting star is a bright head with a tail along its way
				table.insert(list, layer(SPARKS, { sprite = sprite, n = 1, spots = { n = 8, line = { -6, 7, 13, 6 }, way = 228, every = 0.07, skip = 3 }, spread = 0, speed = { 20, 20 }, drag = 0, pull = 0, delay = 0.5,
					life = { 0.6, 0.6 }, size = if sprite == "star" then { 1.3, 1.5, 0 } else { 2.8, 3.4, 1 }, tint = if sprite == "star" then "main" else AQUA }))
			end
			table.insert(list, layer(FLASH, { size = { 5, 18, 8 }, life = { 0.5, 0.5 }, delay = 0.95, tint = AQUA }))
			table.insert(list, layer(RING, { size = { 2, 17, 24 }, life = { 0.7, 0.7 }, delay = 0.95 }))
			table.insert(list, layer(RING, { size = { 2, 12, 18 }, life = { 0.7, 0.7 }, delay = 1.08, tint = AQUA }))
			table.insert(list, layer(STARS, { n = 3, spots = { n = 12, out = 2.4 }, spread = 6, speed = { 10, 26 }, drag = 2.5, pull = 0, delay = 0.95, life = { 0.8, 1.3 }, size = { 0.9, 2.4, 0 }, tint = "main" }))
			table.insert(list, layer(CONFETTI, { n = 22, spread = 180, delay = 1, speed = { 10, 22 }, pull = -7, tint = "accent" }))
			for _, one in list do
				one.hot = 0.12
			end
			return list
		end)(),
		-- stars stand out round the toy one after another and join into a figure
		Astral = {
			layer(FLASH, { size = { 4, 14, 7 }, life = { 0.5, 0.5 } }),
			layer(STARS, { n = 1, spots = { n = 12, out = 7.5, every = 0.09 }, speed = { 0, 0.2 }, pull = 0, life = { 1.5, 1.8 }, size = { 0.4, 3, 0.6 }, tint = "main" }),
			layer(SPARKS, { n = 1, spots = { n = 12, out = 7.5, every = 0.09, way = 180 }, spread = 0, delay = 0.05, speed = { 9, 9 }, drag = 0, pull = 0, life = { 0.55, 0.7 }, size = { 3, 3.4, 1 }, tint = "accent" }),
			layer(CONFETTI, { n = 16, spread = 180, delay = 1.1, speed = { 6, 16 }, pull = -3, tint = "main" }),
			layer(RING, { size = { 2, 17, 23 }, life = { 0.8, 0.8 }, delay = 1.15 }),
		},
		-- the floor cracks: embers and blocks are thrown up, three thuds
		Primal = {
			layer(FLASH, { size = { 6, 17, 9 }, life = { 0.4, 0.4 } }),
			layer(PUFF, { n = 4, spots = { n = 8, line = { -7, FLOOR, 7, FLOOR }, way = { -70, 70 } }, spread = 30, speed = { 5, 14 }, tint = "main", size = { 1.6, 4, 5 } }),
			layer(CUBES, { n = 5, spots = { n = 8, line = { -6, FLOOR, 6, FLOOR }, way = { -28, 28 }, every = 0.03 }, spread = 14, speed = { 20, 34 }, pull = -46, life = { 0.9, 1.3 }, size = { 1.2, 1.1, 0.4 } }),
			layer(CUBES, { n = 4, spots = { n = 8, line = { -6, FLOOR, 6, FLOOR }, way = { -30, 30 } }, delay = 0.45, spread = 14, speed = { 18, 30 }, pull = -46, size = { 1, 0.9, 0.3 }, tint = "accent" }),
			layer(RING, { size = { 1, 14, 20 }, life = { 0.5, 0.5 } }),
			layer(RING, { size = { 1, 14, 20 }, life = { 0.5, 0.5 }, delay = 0.45, tint = "accent" }),
			layer(RING, { size = { 1, 14, 20 }, life = { 0.5, 0.5 }, delay = 0.9 }),
		},
		-- bubbles rise from below through slow shafts of light
		Abyssal = (function()
			local list = { layer(FLASH, { size = { 4, 13, 8 }, life = { 1.2, 1.2 }, fade = { 0.5, 0.4, 1 } }) }
			for wave = 0, 4 do
				table.insert(list, layer(CUBES, { n = 2, spots = { n = 9, line = { -7 + wave % 2, FLOOR, 6 + wave % 2, FLOOR }, way = 0 }, delay = wave * 0.2, spread = 6, speed = { 7, 13 }, drag = 0.2, pull = 2,
					life = { 1.1, 1.6 }, size = { 0.3, 0.9, 0.5 }, tint = if wave % 2 == 0 then "main" else "white" }))
			end
			table.insert(list, layer(RING, { size = { 18, 8, 2 }, life = { 0.7, 0.7 }, delay = 0.5, tint = "accent" }))
			table.insert(list, layer(RING, { size = { 2, 16, 22 }, life = { 0.8, 0.8 }, delay = 1.2 }))
			return list
		end)(),
		-- rings close in like a clock running back, hold, and everything snaps forward
		Eternal = {
			layer(RING, { size = { 24, 13, 4 }, fade = { 0.9, 0.3, 0 }, life = { 0.5, 0.5 }, tint = "accent" }),
			layer(RING, { size = { 20, 10, 3 }, fade = { 0.9, 0.3, 0 }, life = { 0.5, 0.5 }, delay = 0.2 }),
			layer(SPARKS, { n = 1, spots = { n = 24, out = 9, way = 180, every = 0.02 }, spread = 0, speed = { 9, 10 }, drag = 0, pull = 0, life = { 0.5, 0.55 }, size = { 2, 3, 1 }, tint = "main" }),
			layer(FLASH, { size = { 5, 18, 8 }, life = { 0.5, 0.5 }, delay = 0.8, tint = "white" }),
			layer(STARS, { n = 4, spots = { n = 12, out = 2.4 }, spread = 4, delay = 0.8, speed = { 14, 26 }, drag = 2.5, pull = 0, life = { 0.8, 1.2 }, size = { 0.8, 2.2, 0 }, tint = "main" }),
			layer(RING, { size = { 2, 19, 26 }, life = { 0.7, 0.7 }, delay = 0.8 }),
		},
		-- cubes fall upward out of a white tear
		Paradox = (function()
			local list = {}
			for i = 0, 5 do
				table.insert(list, layer(FLASH, { size = { 2, 9 - i, 3 }, life = { 0.3, 0.3 }, delay = i * 0.14, tint = if i % 2 == 0 then "white" else "main" }))
				table.insert(list, layer(CUBES, { n = 2, spots = { n = 8, line = { -8, FLOOR, 8, FLOOR }, way = 0 }, delay = i * 0.14, spread = 3, speed = { 12, 24 }, drag = 0, pull = 24,
					life = { 0.8, 1.1 }, size = { 0.9, 0.9, 0.1 }, tint = if i % 2 == 0 then "white" else "main" }))
			end
			table.insert(list, layer(RING, { size = { 22, 9, 1 }, life = { 0.4, 0.4 }, delay = 0.75, tint = "white" }))
			table.insert(list, layer(FLASH, { size = { 6, 20, 9 }, life = { 0.45, 0.45 }, delay = 1.1, tint = "white" }))
			table.insert(list, layer(CONFETTI, { n = 24, spread = 180, delay = 1.15, speed = { 10, 22 }, pull = 6, tint = "white" }))
			return list
		end)(),
		-- ring after ring opens into each other while every color flies past
		Infinite = (function()
			local list = { layer(FLASH, { size = { 5, 17, 8 }, life = { 0.5, 0.5 } }) }
			for i = 0, 8 do
				table.insert(list, layer(RING, { size = { 1, 12 + i, 20 + i }, life = { 0.7, 0.7 }, delay = i * 0.14, tint = if i % 3 == 0 then "main" elseif i % 3 == 1 then "accent" else "white" }))
			end
			table.insert(list, layer(CONFETTI, { n = 30, spread = 180, speed = { 8, 22 }, pull = -4, delay = 0.3, tint = "main" }))
			table.insert(list, layer(CONFETTI, { n = 30, spread = 180, speed = { 8, 22 }, pull = -4, delay = 0.8, tint = "accent" }))
			table.insert(list, layer(STARS, { n = 2, spots = { n = 18, out = 2, grow = 9, turn = 720, every = 0.04, way = 80 }, spread = 7, speed = { 5, 9 }, drag = 2, pull = 0, life = { 0.8, 1.1 }, size = { 0.7, 2.2, 0 }, tint = "white" }))
			return list
		end)(),
		-- a spiral of stars winds out, and comets cross
		Cosmic = (function()
			local list = { layer(FLASH, { size = { 6, 18, 9 }, life = { 0.6, 0.6 } }) }
			for arm = 0, 2 do
				table.insert(list, layer(STARS, { n = 2, spots = { n = 20, out = 1.5, grow = 9, start = arm * 120, turn = 420, every = 0.035, way = 80 }, spread = 8, speed = { 3, 7 }, drag = 1.5, pull = 0,
					life = { 1, 1.5 }, size = { 0.6, 2.2, 0 }, tint = if arm == 0 then "main" elseif arm == 1 then "accent" else "white" }))
			end
			for _, sprite in { "streak", "star" } do
				table.insert(list, layer(SPARKS, { sprite = sprite, n = 1, spots = { n = 8, line = { -6, 7, 13, 6 }, way = 228, every = 0.09, skip = 3 }, spread = 0, speed = { 22, 22 }, drag = 0, pull = 0, delay = 0.7,
					life = { 0.6, 0.6 }, size = if sprite == "star" then { 1.4, 1.6, 0 } else { 3, 3.6, 1 }, tint = if sprite == "star" then "white" else "main" }))
			end
			table.insert(list, layer(RING, { size = { 2, 19, 27 }, life = { 0.8, 0.8 }, delay = 1.2 }))
			table.insert(list, layer(RING, { size = { 2, 13, 19 }, life = { 0.8, 0.8 }, delay = 1.35, tint = "accent" }))
			return list
		end)(),
		-- everything is pulled in, holds dark, and bursts out
		Singularity = {
			layer(SPARKS, { n = 4, spots = { n = 12, out = 14, way = 180 }, spread = 1, speed = { 20, 28 }, drag = 0, pull = 0, life = { 0.45, 0.55 }, size = { 2.4, 5, 1 }, fade = { 0.6, 0, 0.3 }, tint = "main" }),
			layer(RING, { size = { 30, 14, 1 }, fade = { 0.9, 0.2, 0 }, life = { 0.55, 0.55 }, tint = "accent" }),
			layer(RING, { size = { 26, 10, 1 }, fade = { 0.9, 0.2, 0 }, life = { 0.55, 0.55 }, delay = 0.18 }),
			layer(FLASH, { size = { 8, 24, 12 }, life = { 0.55, 0.55 }, delay = 1.05, tint = "white" }),
			layer(RING, { size = { 2, 22, 32 }, life = { 0.8, 0.8 }, delay = 1.05 }),
			layer(RING, { size = { 2, 16, 24 }, life = { 0.8, 0.8 }, delay = 1.2, tint = "white" }),
			layer(SPARKS, { n = 5, spots = { n = 12, out = 2 }, spread = 4, delay = 1.05, speed = { 24, 40 }, drag = 2, pull = 0, life = { 0.7, 1 }, size = { 3.4, 4, 0 }, tint = "main" }),
			layer(STARS, { n = 4, spots = { n = 12, out = 2 }, spread = 10, delay = 1.1, speed = { 8, 30 }, drag = 3, pull = 0, life = { 1, 1.5 }, size = { 0.9, 2.6, 0 }, tint = "white" }),
			layer(CONFETTI, { n = 30, spread = 180, delay = 1.15, speed = { 12, 28 }, pull = -6, tint = "accent" }),
		},
	}
	-- Past Divine each one ends in a shower of its own color that winds round the prize, a little more
	-- of it each time, so none is smaller than the one before.
	for _, past in { { "Astral", 165 }, { "Primal", 172 }, { "Abyssal", 179 }, { "Eternal", 187 }, { "Paradox", 195 }, { "Infinite", 203 }, { "Cosmic", 212 }, { "Singularity", 224 } } do
		local list = made[past[1] :: string]
		local missing = past[2] :: number
		for _, one in list do
			missing -= one.n * (if one.spots then one.spots.n else 1)
		end
		table.insert(list, layer(STARS, { n = 1, spots = { n = missing, out = 6, grow = 10, turn = 900, every = 1.3 / missing, way = 90 }, delay = 0.45, speed = { 0.5, 2 }, drag = 1, pull = 0,
			life = { 0.7, 0.9 }, size = { 0.3, 1.4, 0 }, tint = "main" }))
	end
	return made
end
