-- Pure: one layer of a screen effect (shared/Effects) as Roblox's ParticleEmitter2D wants it. What a layer
-- leaves out comes from its picture: light shines and starts white hot, solid things tumble, no two are the
-- same size. client/ScreenParticles.luau plays the result.
local ScreenLook = {}

export type Points = { { number } } -- { time, value }, or { time, value, how far it may differ }
export type Look = {
	life: { number }, speed: { number }, drag: number, pull: number, spread: number, spin: number,
	size: Points, fade: Points, squash: Points?, blend: number, shine: number, hot: number, order: number,
	along: boolean, sheet: string?, frames: { number }?, turned: { number }, wind: number, mix: boolean,
}

-- blend: 0 covers what is behind it, 1 only adds light. shine: how bright. hot: how white it starts.
-- wild: how much sizes differ. order: what lies over what. sheet: the 16 frames of it turning, `frames` of them a
-- second. own: the picture is a sheet itself, going round with `frames` and played through one time in its life
-- without. turned: how far round it may start.
local BY_SPRITE: { [string]: any } = {
	glow = { blend = 0.85, shine = 1.2, hot = 0.4, wild = 0, order = 1 },
	puff = { blend = 0.1, shine = 1, hot = 0, wild = 0.3, order = 2 },
	ring = { blend = 0.4, shine = 1.15, hot = 0.35, wild = 0, order = 3 },
	streak = { blend = 0.4, shine = 1.15, hot = 0.4, wild = 0.35, order = 4 },
	cube = { blend = 0, shine = 1, hot = 0.45, wild = 0.35, order = 5, sheet = "cube_spin", frames = { 16, 30 } },
	coin = { blend = 0, shine = 1.05, hot = 0.25, wild = 0.2, order = 5, sheet = "coin_spin", frames = { 18, 30 } },
	confetti = { blend = 0, shine = 1.05, hot = 0, wild = 0.35, order = 5, sheet = "confetti_spin", frames = { 14, 28 } },
	star = { blend = 0.3, shine = 1.15, hot = 0.4, wild = 0.4, order = 6 },
	poof = { blend = 0, shine = 1, hot = 0.1, wild = 0.25, order = 2, own = true, turned = { -20, 20 } },
	swirl = { blend = 0.35, shine = 1.1, hot = 0.25, wild = 0, order = 3, own = true },
	shock = { blend = 0.3, shine = 1.1, hot = 0.25, wild = 0, order = 3, own = true, turned = { 0, 0 } },
	bloom = { blend = 0.3, shine = 1.1, hot = 0.35, wild = 0, order = 3, own = true, turned = { -12, 12 } },
	boom = { blend = 0.15, shine = 1.1, hot = 0.75, wild = 0.1, order = 4, own = true },
	flame = { blend = 0.3, shine = 1.15, hot = 0.5, wild = 0.25, order = 4, own = true, turned = { -8, 8 } },
	zap = { blend = 0.6, shine = 1.5, hot = 0.8, wild = 0.2, order = 6, own = true },
	twinkle = { blend = 0.5, shine = 1.4, hot = 0.8, wild = 0.35, order = 7, own = true, turned = { 0, 0 } },
	bubble = { blend = 0.2, shine = 1.15, hot = 0.3, wild = 0.45, order = 5, own = true, turned = { -15, 15 } },
	splash = { blend = 0.25, shine = 1.15, hot = 0.45, wild = 0, order = 4, own = true, turned = { 0, 0 } },
	crack = { blend = 0.4, shine = 1.2, hot = 0.8, wild = 0, order = 2, own = true },
	rune = { blend = 0.45, shine = 1.15, hot = 0.3, wild = 0, order = 1, own = true, frames = { 14, 14 }, turned = { 0, 0 } },
	beam = { blend = 0.6, shine = 1.15, hot = 0.4, wild = 0, order = 2, own = true, frames = { 24, 24 }, turned = { 0, 0 } },
	gem_spin = { blend = 0, shine = 1.15, hot = 0.4, wild = 0.35, order = 5, own = true, frames = { 18, 32 }, turned = { -35, 35 } },
	star_spin = { blend = 0, shine = 1.1, hot = 0.4, wild = 0.35, order = 5, own = true, frames = { 16, 30 }, turned = { -30, 30 } },
	ticket_spin = { blend = 0, shine = 1.1, hot = 0.1, wild = 0.2, order = 5, own = true, frames = { 14, 24 }, turned = { -40, 40 } },
	petal_spin = { blend = 0, shine = 1.1, hot = 0.1, wild = 0.4, order = 5, own = true, frames = { 9, 18 } },
}
-- every animated sheet a screen can show, by name in ParticleIds
function ScreenLook.sheets(): { string }
	local names = {}
	for sprite, base in BY_SPRITE do
		table.insert(names, if base.own then sprite else base.sheet)
	end
	table.sort(names)
	return names
end

local OTHER = { blend = 0, shine = 1, hot = 0, wild = 0.2, order = 5 }

-- Short layers say how far things fly in all (half of speed times life). These turn that into a launch
-- speed and drag: light bursts out and stops, what falls keeps more of its speed for a round arc. Roblox's
-- drag slows falls too, hence `pull`.
local BURST = { drag = 4.07, speed = 1.5, pull = 1 }
local FALL = { drag = 1.5, speed = 0.8, pull = 1.38 }

local function between(points: Points, t: number): number
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		if t <= b[1] then
			return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1])
		end
	end
	return points[#points][2]
end

local function over(values: { number }): Points
	return if #values == 2 then { { 0, values[1] }, { 1, values[2] } } else { { 0, values[1] }, { 0.3, values[2] }, { 1, values[3] } }
end

-- Roblox counts from the middle of a particle to its edge, so sizes are halved
local function sizes(layer: any, wild: number): Points
	local plain = over(layer.size)
	local out: Points = {}
	local function add(t: number, times: number)
		local value = math.max(0, between(plain, t) * times / 2) -- rounding can end just below 0, which Roblox refuses
		table.insert(out, { t, value, value * wild })
	end
	local pops = (layer.sprite == "star" or layer.sprite == "cube" or layer.sprite == "coin" or string.find(layer.sprite, "_spin", 1, true)) and layer.size[1] > 0
	add(0, if pops then 0.35 else 1)
	if pops then
		add(0.1, 1.2)
		add(0.2, 1)
	end
	add(0.3, 1)
	if layer.sprite == "star" then -- twinkles once on its way out
		add(0.5, 0.6)
		add(0.62, 1.15)
	end
	add(1, 1)
	return out
end

local cache: { [any]: Look } = setmetatable({}, { __mode = "k" }) :: any

function ScreenLook.of(layer: any): Look
	local known = cache[layer]
	if known then
		return known
	end
	local base = BY_SPRITE[layer.sprite] or OTHER
	local short = type(layer.life) == "number"
	local life = if not short then layer.life elseif layer.even then { layer.life, layer.life } else { layer.life * 0.8, layer.life * 1.2 }
	local pull, drag = layer.pull or 0, layer.drag or 0
	local speed = layer.speed
	if short and not layer.even then
		local way = if pull ~= 0 then FALL else BURST
		drag = way.drag / layer.life
		speed = { speed[1] * way.speed, speed[2] * way.speed }
		pull *= way.pull
	end
	local squash: Points? = nil
	if layer.along then
		squash = { { 0, 0.7 }, { 0.5, 0.3 }, { 1, 0 } } -- long while it is fast
	end
	local look: Look = {
		life = life, speed = speed, drag = drag, pull = pull, spread = math.min(180, layer.spread or 180), spin = layer.spin or 0,
		size = sizes(layer, layer.wild or base.wild), squash = squash,
		fade = if layer.fade then over(layer.fade) elseif layer.sprite == "glow" then { { 0, 0.1 }, { 0.3, 0.35 }, { 1, 1 } } elseif base.own and not base.frames then { { 0, 0.05 }, { 0.4, 0.15 }, { 1, 1 } } else { { 0, 0 }, { 0.55, 0 }, { 1, 1 } },
		blend = if layer.light then math.min(layer.light, base.blend) else base.blend, shine = layer.shine or base.shine, hot = layer.hot or base.hot,
		order = base.order, along = layer.along == true, sheet = if base.own then layer.sprite else base.sheet, frames = base.frames,
		turned = base.turned or if layer.sprite == "ring" or layer.sprite == "glow" then { 0, 0 } else { 0, 360 },
		wind = layer.wind or 0, mix = base.own == true and life[2] >= 0.8, -- slow ones blend each frame into the next
	}
	cache[layer] = look
	return look
end

export type Shot = { t: number, jet: number, x: number, y: number, way: number, spread: number, n: number }

-- What one emitter is asked for in a frame it sends out together, in one direction from one place (seen in
-- Studio: several Emit calls in a frame all use the last values set). So every place, and every direction of
-- something that points where it flies, needs a jet of its own, free again a moment later.
local AGAIN = 0.07
local TICK = 1 / 30 -- places that go off one after another are lit in steps of this
local FAN = 30 -- degrees of a burst of streaks that one jet covers

-- `spots` is Effects.spots(layer), `count` how many particles there are in all, `rays` the most jets for one
-- burst of streaks. `busy` says when each jet was last used and is shared by layers that look the same.
function ScreenLook.shots(layer: any, look: Look, spots: { any }, count: number, rays: number, busy: { number }): { Shot }
	local out: { Shot } = {}
	local function jet(t: number): number
		for i, last in busy do
			if t - last >= AGAIN then
				busy[i] = t
				return i
			end
		end
		table.insert(busy, t)
		return #busy
	end
	local places, given = #spots, 0
	for i, spot in spots do
		local n = math.floor(count * i / places + 0.5) - given
		given += n
		if n < 1 then
			continue
		end
		local t = math.floor(((layer.delay or 0) + spot.wait) / TICK + 0.5) * TICK
		local ways = if look.along then math.clamp(math.ceil(look.spread * 2 / FAN), 1, math.min(rays, n)) else 1
		local turn = if ways > 1 and look.spread >= 180 then math.random() * 360 / ways else 0
		for k = 1, ways do
			local share = math.floor(n * k / ways + 0.5) - math.floor(n * (k - 1) / ways + 0.5)
			table.insert(out, {
				t = t, jet = jet(t), x = spot.x, y = -spot.y, n = share,
				way = spot.way + (if ways == 1 then 0 else ((k - 0.5) / ways * 2 - 1) * look.spread + turn),
				spread = if ways == 1 then look.spread else look.spread / ways * 0.8,
			})
		end
	end
	return out
end

return ScreenLook
