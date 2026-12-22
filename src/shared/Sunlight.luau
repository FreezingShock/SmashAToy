-- Pure: where sunlight comes into the building. Each skylight is one "opening": leaves lie on its
-- glass, and every gap between them lets one ray through to a soft spot on the floor (komorebi).
-- The server builds the leaves (Canopy) and the client draws the light (GodRays) from the same
-- numbers, so each ray really starts at a gap. Everything is in world studs.
local Layout = require(script.Parent.MapLayout)
local Rooms = require(script.Parent.Rooms)

local Sunlight = {}

export type Look = { strength: number, patches: number, wide: number, sway: number }
export type Opening = {
	name: string, room: number?, seed: number, cover: number,
	x0: number, x1: number, z0: number, z1: number,
	top: number, -- the underside of the glass
	lip: number?, -- a raised skylight's lower edge, which cuts off slanting rays
	leaves: number, -- height the leaves lie at
	pad: { x: number, z: number, half: number, top: number }?, -- `top` is just over its deck
}
export type Leaf = { x: number, y: number, z: number, size: number, yaw: number, shade: number }
export type Ray = { from: Vector3, to: Vector3, width: number, haze: number?, phase: number } -- `haze`: how open the leaves over it are
export type Patch = { at: Vector3, radius: number, pad: boolean, phase: number }

-- Three ready-made looks. strength: the thin rays; wide: the lit air of the whole shaft; patches: the light on
-- the floor; sway: how far the leaves move it.
Sunlight.Looks = {
	soft = { strength = 0.45, wide = 0.7, patches = 0.45, sway = 0.7 },
	golden = { strength = 0.8, wide = 1, patches = 0.8, sway = 1 },
	bold = { strength = 1, wide = 1.4, patches = 1, sway = 1.3 },
} :: { [string]: Look }
Sunlight.Default = "golden"
Sunlight.Floor = 0.3 -- patches float just over the rugs
Sunlight.Color = Color3.fromRGB(255, 212, 146)

local CELL = 2.3 -- one leaf, or one gap
local PAD_LIFT = 0.14
local HEIGHT = Layout.wall.height
local LANTERN = 34 -- Ceiling's raised skylight over each pad
local PAD_OPENING = 29
local LOWEST = 0.5 -- the sine of the lowest sun that still shines in, 30 degrees up
local SHORTEST = 8 -- a ray cut shorter than this by a shop roof is left out

-- the hall's bays between trusses; the ones over the gardens and the spawn are the leafiest
local BAYS = { -176, -132, -88, -44, 0, 44, 88, 132, 176 }
local LEAFY = { [-176] = 0.56, [-132] = 0.62, [0] = 0.55, [44] = 0.58, [132] = 0.62 }

-- the same numbers on the server and every client
local function random(seed: number): () -> number
	local state = (seed * 7919 + 104729) % 2147483647
	return function()
		state = state * 16807 % 2147483647
		return state / 2147483647
	end
end

function Sunlight.hall(): { Opening }
	local out = {}
	for i, x in BAYS do
		out[i] = {
			name = "Hall" .. i, seed = i, cover = LEAFY[x] or 0.4,
			x0 = x - 20.5, x1 = x + 20.5, z0 = -9, z1 = 9,
			top = HEIGHT + 0.2, leaves = HEIGHT + 2,
		}
	end
	return out
end

function Sunlight.room(index: number, level: number): Opening
	local room = Layout.rooms[index]
	local padX, padZ = Rooms.padPosition(level)
	local at = CFrame.new(room.x, 0, room.z) * CFrame.Angles(0, math.rad(room.yaw), 0) * Vector3.new(padX, 0, padZ)
	local half = PAD_OPENING / 2 - 0.5
	return {
		name = "Room" .. index, room = index, seed = 100 + index, cover = 0.52,
		x0 = at.X - half, x1 = at.X + half, z0 = at.Z - half, z1 = at.Z + half,
		top = LANTERN - 0.1, lip = HEIGHT, leaves = LANTERN + 2,
		pad = { x = at.X, z = at.Z, half = Layout.smashBay.padSize / 2, top = Layout.smashBay.padTop + PAD_LIFT },
	}
end

-- The way sunlight travels, one stud down at a time, from Lighting:GetSunDirection(), and how strong
-- it is: 0 at a low sun or at night, whose light would only reach the walls.
function Sunlight.direction(toSun: Vector3): (Vector3, number)
	local up = toSun.Unit.Y
	local strength = math.clamp((up - LOWEST) / 0.12, 0, 1)
	local down = math.max(up, LOWEST)
	return Vector3.new(-toSun.Unit.X / down, -1, -toSun.Unit.Z / down), strength
end

type Gap = { x: number, z: number, radius: number, phase: number }

-- splits the glass into leaves and the gaps between them. Leaves grow in drifts, not evenly.
function Sunlight.canopy(opening: Opening): ({ Leaf }, { Gap })
	local roll = random(opening.seed)
	local a, b, c = roll() * 6.28, roll() * 6.28, roll() * 6.28
	local columns = math.floor((opening.x1 - opening.x0) / CELL)
	local rows = math.floor((opening.z1 - opening.z0) / CELL)
	local stepX, stepZ = (opening.x1 - opening.x0) / columns, (opening.z1 - opening.z0) / rows
	local leaves: { Leaf }, gaps: { Gap } = {}, {}
	for i = 1, columns do
		for j = 1, rows do
			local x, z = opening.x0 + (i - 0.5) * stepX, opening.z0 + (j - 0.5) * stepZ
			local drift = (math.sin(x * 0.31 + a) + math.sin(z * 0.43 + b) + math.sin((x + z) * 0.23 + c)) / 3
			local jx, jz, chance, size, turn = roll() - 0.5, roll() - 0.5, roll(), roll(), roll()
			if chance < opening.cover + drift * 0.45 then
				-- neighbours lie at different heights, so no two faces flicker
				table.insert(leaves, {
					x = x + jx * 0.7, y = opening.leaves + (i * 2 + j * 5) % 11 * 0.14, z = z + jz * 0.7,
					size = 1.6 + size * 1.1, yaw = turn * 90, shade = chance / opening.cover,
				})
			else
				table.insert(gaps, { x = x + jx * 0.6, z = z + jz * 0.6, radius = 0.55 + size * size * 0.9, phase = turn * 6.28 })
			end
		end
	end
	-- shuffled, so taking the first few spreads them over the glass
	for i = #gaps, 2, -1 do
		local j = math.floor(roll() * i) + 1
		gaps[i], gaps[j] = gaps[j], gaps[i]
	end
	return leaves, gaps
end

local function roofed(x: number, y: number, z: number): boolean
	for _, spec: any in Layout.hallItems do
		if (spec.kind == "shop" or spec.kind == "display") and y < spec.h
			and math.abs(x - spec.x) < spec.w / 2 + 1 and math.abs(z - spec.z) < spec.d / 2 + 1 then
			return true
		end
	end
	return false
end

-- where light through the glass at x, z lands. nil when the skylight's own wall is in the way.
-- `open` is false when a shop roof caught it.
local function land(opening: Opening, direction: Vector3, x: number, z: number): (Vector3?, boolean, boolean)
	local from = Vector3.new(x, opening.top, z)
	if opening.lip then
		local at = from + direction * (opening.top - opening.lip)
		if at.X < opening.x0 or at.X > opening.x1 or at.Z < opening.z0 or at.Z > opening.z1 then
			return nil, false, false
		end
	else
		for fall = 0, opening.top, 0.5 do
			local at = from + direction * fall
			if roofed(at.X, at.Y, at.Z) then
				return at, false, false
			end
		end
	end
	local pad = opening.pad
	if pad then
		local at = from + direction * (opening.top - pad.top)
		if math.abs(at.X - pad.x) < pad.half and math.abs(at.Z - pad.z) < pad.half then
			return at, true, true
		end
	end
	return from + direction * (opening.top - Sunlight.Floor), true, false
end

-- The light through one opening: at most `rays` thin rays and `patches` spots.
function Sunlight.light(opening: Opening, direction: Vector3, rays: number, patches: number): ({ Ray }, { Patch })
	local _, gaps = Sunlight.canopy(opening)
	local shafts: { Ray }, spots: { Patch } = {}, {}

	local function apart(gap: Gap): boolean
		for _, ray in shafts do
			if (ray.from.X - gap.x) ^ 2 + (ray.from.Z - gap.z) ^ 2 < 2.4 * 2.4 then
				return false
			end
		end
		return true
	end

	for _, gap in gaps do
		if #shafts >= rays then
			break
		end
		local to = land(opening, direction, gap.x, gap.z)
		if to and opening.top - to.Y >= SHORTEST and apart(gap) then
			table.insert(shafts, { from = Vector3.new(gap.x, opening.top, gap.z), to = to, width = gap.radius * 2, phase = gap.phase })
		end
	end

	for _, gap in gaps do
		if #spots >= patches then
			break
		end
		local at, open, onPad = land(opening, direction, gap.x, gap.z)
		if at and open then
			table.insert(spots, { at = at, radius = gap.radius * 2.3, pad = onPad, phase = gap.phase })
		end
	end
	return shafts, spots
end

-- The lit air itself: the whole shaft of light split into columns about `size` studs wide. A column under
-- thick leaves is dim, so the shaft has streaks in it. Each can be cut short by whatever stands in it.
function Sunlight.haze(opening: Opening, direction: Vector3, size: number): { Ray }
	local leaves, gaps = Sunlight.canopy(opening)
	local out: { Ray } = {}
	local columns = math.max(1, math.floor((opening.x1 - opening.x0) / size + 0.5))
	local rows = math.max(1, math.floor((opening.z1 - opening.z0) / size + 0.5))
	local stepX, stepZ = (opening.x1 - opening.x0) / columns, (opening.z1 - opening.z0) / rows
	local reach = (size * 0.6) ^ 2
	for i = 1, columns do
		for j = 1, rows do
			local x, z = opening.x0 + (i - 0.5) * stepX, opening.z0 + (j - 0.5) * stepZ
			local to = land(opening, direction, x, z)
			if to and opening.top - to.Y >= SHORTEST then
				local shut, open = 0, 0
				for _, leaf in leaves do
					shut += if (leaf.x - x) ^ 2 + (leaf.z - z) ^ 2 < reach then 1 else 0
				end
				for _, gap in gaps do
					open += if (gap.x - x) ^ 2 + (gap.z - z) ^ 2 < reach then 1 else 0
				end
				table.insert(out, {
					from = Vector3.new(x, opening.top, z), to = to, width = math.max(stepX, stepZ) * 2.3, -- the glow picture is mostly faint edge
					haze = 0.25 + 0.75 * open / math.max(1, open + shut), phase = i * 1.9 + j * 0.8,
				})
			end
		end
	end
	return out
end

export type Window = { x0: number, x1: number, z0: number, z1: number }

-- The bright shape an opening throws on a level `y`: the glass itself, moved along by the slant, less
-- what the skylight's wall and the shop roofs keep out. nil when next to nothing is left.
function Sunlight.window(opening: Opening, direction: Vector3, y: number): Window?
	local fall = opening.top - y
	local x0, x1 = opening.x0 + direction.X * fall, opening.x1 + direction.X * fall
	local z0, z1 = opening.z0 + direction.Z * fall, opening.z1 + direction.Z * fall
	if opening.lip then
		local rest = opening.lip - y
		x0, x1 = math.max(x0, opening.x0 + direction.X * rest), math.min(x1, opening.x1 + direction.X * rest)
		z0, z1 = math.max(z0, opening.z0 + direction.Z * rest), math.min(z1, opening.z1 + direction.Z * rest)
	else
		for _, spec: any in Layout.hallItems do
			if spec.kind == "shop" or spec.kind == "display" then
				-- a roof shades the floor under it and, slanting, some beside it
				local lean = direction.X * spec.h
				local left = spec.x - spec.w / 2 + math.min(0, lean) - 1
				local right = spec.x + spec.w / 2 + math.max(0, lean) + 1
				local deep = direction.Z * spec.h
				local back = spec.z - spec.d / 2 + math.min(0, deep)
				local front = spec.z + spec.d / 2 + math.max(0, deep)
				if left < x1 and right > x0 and back < z1 and front > z0 then
					if left - x0 > x1 - right then
						x1 = left
					else
						x0 = right
					end
				end
			end
		end
	end
	if x1 - x0 < 5 or z1 - z0 < 5 then
		return nil
	end
	return { x0 = x0, x1 = x1, z0 = z0, z1 = z1 }
end

-- How open a gap is at a time, 0.35 to 1: slow gusts cross the map, and every gap has its own flutter.
function Sunlight.open(time: number, x: number, phase: number, sway: number): number
	local gust = math.sin(time * 0.55 - x * 0.06)
	local flutter = math.sin(time * 1.1 + phase) * 0.6 + math.sin(time * 0.67 + phase * 2.3) * 0.4
	return math.clamp(0.75 + (gust * 0.12 + flutter * 0.2) * sway, 0.35, 1)
end

return Sunlight
