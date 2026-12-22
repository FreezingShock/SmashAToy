-- Pure: where sunlight comes into the building. Each skylight is one "opening": leaves lie on its
-- glass, and every gap between them lets one ray through to a soft spot on the floor (komorebi).
-- The server builds the leaves (Canopy) and the client draws the light (GodRays) from the same
-- numbers, so each ray really starts at a gap. Everything is in world studs.
local Layout = require(script.Parent.MapLayout)
local Rooms = require(script.Parent.Rooms)

local Sunlight = {}

export type Look = { strength: number, patches: number, wide: number, tilt: number, heading: number, sway: number }
export type Opening = {
	name: string, room: number?, seed: number, cover: number,
	x0: number, x1: number, z0: number, z1: number,
	top: number, -- the underside of the glass
	lip: number?, -- a raised skylight's lower edge, which cuts off slanting rays
	leaves: number, -- height the leaves lie at
	pad: { x: number, z: number, half: number, top: number }?,
}
export type Leaf = { x: number, y: number, z: number, size: number, yaw: number, shade: number }
export type Ray = { from: Vector3, to: Vector3, width: number, wide: boolean, phase: number }
export type Patch = { at: Vector3, radius: number, pad: boolean, phase: number }

-- Three ready-made looks. strength: the rays; wide: the broad ones among them; patches: the light on
-- the floor; tilt: degrees from straight down; heading: compass turn from +X toward +Z; sway: the leaves.
Sunlight.Looks = {
	soft = { strength = 0.6, patches = 0.45, wide = 0.6, tilt = 28, heading = 25, sway = 0.7 },
	golden = { strength = 1, patches = 0.75, wide = 1, tilt = 30, heading = 25, sway = 1 },
	bold = { strength = 1.7, patches = 1, wide = 1.4, tilt = 34, heading = 25, sway = 1.2 },
} :: { [string]: Look }
Sunlight.Default = "golden"
Sunlight.Color = Color3.fromRGB(255, 212, 146)

local CELL = 2.3 -- one leaf, or one gap
local FLOOR = 0.3 -- patches float just over the rugs
local PAD_LIFT = 0.14
local HEIGHT = Layout.wall.height
local LANTERN = 34 -- Ceiling's raised skylight over each pad
local PAD_OPENING = 29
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
		pad = { x = at.X, z = at.Z, half = Layout.smashBay.padSize / 2, top = Layout.smashBay.padTop },
	}
end

-- the way sunlight travels, one stud down at a time
function Sunlight.direction(look: Look): Vector3
	local out = math.tan(math.rad(look.tilt))
	local turn = math.rad(look.heading)
	return Vector3.new(math.cos(turn) * out, -1, math.sin(turn) * out)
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
		local at = from + direction * (opening.top - pad.top - PAD_LIFT)
		if math.abs(at.X - pad.x) < pad.half and math.abs(at.Z - pad.z) < pad.half then
			return at, true, true
		end
	end
	return from + direction * (opening.top - FLOOR), true, false
end

-- The light through one opening: at most `rays` shafts (about a quarter of them broad) and `patches` spots.
function Sunlight.light(opening: Opening, look: Look, rays: number, patches: number): ({ Ray }, { Patch })
	local leaves, gaps = Sunlight.canopy(opening)
	local direction = Sunlight.direction(look)
	local shafts: { Ray }, spots: { Patch } = {}, {}

	local function apart(x: number, z: number, wide: boolean, gap: number): boolean
		for _, ray in shafts do
			if ray.wide == wide and (ray.from.X - x) ^ 2 + (ray.from.Z - z) ^ 2 < gap * gap then
				return false
			end
		end
		return true
	end
	local function add(gap: Gap, width: number, wide: boolean, spacing: number): boolean
		local to = land(opening, direction, gap.x, gap.z)
		if not to or opening.top - to.Y < SHORTEST or not apart(gap.x, gap.z, wide, spacing) then
			return false
		end
		table.insert(shafts, { from = Vector3.new(gap.x, opening.top, gap.z), to = to, width = width, wide = wide, phase = gap.phase })
		return true
	end

	-- broad rays where the leaves are thinnest
	local clear: { { gap: Gap, near: number } } = {}
	for i, gap in gaps do
		local near = 0
		for _, leaf in leaves do
			if (leaf.x - gap.x) ^ 2 + (leaf.z - gap.z) ^ 2 < 16 then
				near += 1
			end
		end
		clear[i] = { gap = gap, near = near + i / 1000 }
	end
	table.sort(clear, function(p, q)
		return p.near < q.near
	end)
	local wides = math.max(1, math.floor(rays / 4))
	for _, entry in clear do
		if wides > 0 and add(entry.gap, 6 + entry.gap.radius, true, 8) then
			wides -= 1
		end
	end
	for _, gap in gaps do
		if #shafts >= rays then
			break
		end
		add(gap, gap.radius * 2.4, false, 3)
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

-- How open a gap is at a time, 0.35 to 1: slow gusts cross the map, and every gap has its own flutter.
function Sunlight.open(time: number, x: number, phase: number, sway: number): number
	local gust = math.sin(time * 0.55 - x * 0.06)
	local flutter = math.sin(time * 1.1 + phase) * 0.6 + math.sin(time * 0.67 + phase * 2.3) * 0.4
	return math.clamp(0.75 + (gust * 0.12 + flutter * 0.2) * sway, 0.35, 1)
end

return Sunlight
