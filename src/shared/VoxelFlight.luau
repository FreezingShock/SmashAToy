--!strict
-- The math of a voxel that comes off a toy: how it cracks loose, flies, bounces and lies down, how
-- it flies into a bag, and where on the pad it may lie. The server uses it to know where a piece
-- ends up and when, the client to draw it, so nothing has to be simulated or kept in step.
local VoxelFlight = {}

export type Path = {
	from: CFrame, -- where it sat in the toy
	to: Vector3, -- its centre once it lies still
	up: number, -- studs a second it leaves with
	delay: number, -- seconds before it cracks
	turns: number, -- whole tumbles on the way
	axis: Vector3, -- what it tumbles about
	yaw: number, -- how far round it ends up lying, in radians
	via: { Corner }?, -- it bounced off the toy: where it turned, ending where it lies (VoxelBounce)
}
-- a place a flight turns, `t` seconds after leaving; `roll` is a slide, with no arc up to it
export type Corner = { at: Vector3, t: number, roll: boolean } -- in a Path, `at` is counted from `to`

VoxelFlight.Gravity = 105 -- lighter than Roblox's, so pieces hang long enough to be seen
VoxelFlight.Crack = 0.09 -- seconds it swells in place before it flies

-- share of the way along, and of the flight's own height, for each bounce
local BOUNCES = { { along = 0.13, high = 1.5, seconds = 0.24 }, { along = 0.05, high = 0.4, seconds = 0.13 } }
local FIRST = 1 - 0.13 - 0.05

-- seconds from leaving the toy to first touching the ground
function VoxelFlight.air(path: Path): number
	local g = VoxelFlight.Gravity
	local height = path.from.Position.Y - path.to.Y
	return (path.up + math.sqrt(math.max(0, path.up * path.up + 2 * g * height))) / g
end

-- seconds from the hit until it touches the ground, and until it lies still
function VoxelFlight.times(path: Path): (number, number)
	local via = path.via
	if via then
		local down = path.delay + VoxelFlight.Crack + via[#via].t
		return down, down + 0.22
	end
	local touch = path.delay + VoxelFlight.Crack + VoxelFlight.air(path)
	return touch, touch + BOUNCES[1].seconds + BOUNCES[2].seconds
end

-- the least upward speed that still gets a piece up to where it must land
function VoxelFlight.lift(from: Vector3, to: Vector3, up: number): number
	return math.max(up, math.sqrt(2 * VoxelFlight.Gravity * math.max(0, to.Y - from.Y + 1)))
end

-- a squash that starts at the touch and springs back
local function squash(since: number, depth: number): number
	if since < 0 or since > 0.22 then
		return 0
	end
	local t = since / 0.22
	return depth * math.cos(t * math.pi * 1.5) * (1 - t)
end

-- along a flight that bounced: the arcs between its corners, `t` seconds after leaving
local function bounced(path: Path, t: number): (CFrame, number, number, number)
	local via = path.via :: { Corner }
	local total = via[#via].t
	local from, since, i = path.from.Position, 0, 1
	while i < #via and t > via[i].t do
		from, since = path.to + via[i].at, via[i].t
		i += 1
	end
	local to, long = path.to + via[i].at, math.max(1e-3, via[i].t - since)
	local s = math.clamp((t - since) / long, 0, 1)
	local y = from.Y + (to.Y - from.Y) * s
	if not via[i].roll then
		y += VoxelFlight.Gravity / 2 * (s * long) * ((1 - s) * long)
	end
	local along = math.clamp(t / total, 0, 1)
	local turned = CFrame.Angles(0, path.yaw * along, 0)
		* CFrame.fromAxisAngle(path.axis, path.turns * math.pi * 2 * (1 - along))
		* path.from.Rotation
	local press = squash(t - total, 0.3)
	return CFrame.new(from.X + (to.X - from.X) * s, y, from.Z + (to.Z - from.Z) * s) * turned,
		1 + press * 0.5, 1 - press, math.max(0, 1 - t / 0.18)
end

-- Where a piece is `t` seconds after the hit: its frame, how wide and how tall it is (1 is its own
-- size), and how hot it is (1 at the crack, 0 once it has flown).
function VoxelFlight.at(path: Path, t: number): (CFrame, number, number, number)
	t -= path.delay
	if t <= 0 then
		return path.from, 1, 1, 0
	end
	if t < VoxelFlight.Crack then
		local p = t / VoxelFlight.Crack
		local swell = 1 + 0.22 * math.sin(p * math.pi * 0.5)
		return path.from, swell, swell, p
	end
	t -= VoxelFlight.Crack
	if path.via then
		return bounced(path, t)
	end
	local air = VoxelFlight.air(path)
	local start = path.from.Position
	local along, y
	local wide, tall = 1, 1
	if t < air then
		along = FIRST * t / air
		y = start.Y + path.up * t - VoxelFlight.Gravity * t * t / 2
		-- long and thin as it leaves
		local stretch = 0.3 * math.max(0, 1 - t / 0.16)
		tall, wide = 1 + stretch, 1.22 - 0.22 * math.min(1, t / 0.12) - stretch * 0.4
	else
		local since = t - air
		along, y = 1, path.to.Y
		local done = FIRST
		for i, bounce in BOUNCES do
			if since < bounce.seconds then
				local p = since / bounce.seconds
				along = done + bounce.along * p
				y = path.to.Y + bounce.high * 4 * p * (1 - p)
				break
			end
			since -= bounce.seconds
			done += bounce.along
		end
		local press = squash(t - air, 0.38) + squash(t - air - BOUNCES[1].seconds, 0.2)
			+ squash(t - air - BOUNCES[1].seconds - BOUNCES[2].seconds, 0.1)
		tall, wide = 1 - press, 1 + press * 0.5
	end
	local x = start.X + (path.to.X - start.X) * along
	local z = start.Z + (path.to.Z - start.Z) * along
	local left = 1 - along
	local turned = CFrame.Angles(0, path.yaw * along, 0)
		* CFrame.fromAxisAngle(path.axis, path.turns * math.pi * 2 * left)
		* path.from.Rotation
	-- sit on the ground while squashed, not in it
	return CFrame.new(x, y, z) * turned, wide, tall, math.max(0, 1 - t / 0.18)
end

-- Into the bag: `t` runs 0 to 1. It hops up, hangs, then swings round and rushes in.
-- Returns where it is and its size.
function VoxelFlight.pull(from: Vector3, to: Vector3, side: number, t: number): (Vector3, number)
	local hop = from + Vector3.new(0, 2.2, 0)
	if t < 0.28 then
		local p = t / 0.28
		local out = 1 - (1 - p) ^ 3
		return from:Lerp(hop, out), 1 + 0.18 * math.sin(p * math.pi)
	end
	local p = (t - 0.28) / 0.72
	local s = p * p * (0.4 + 0.6 * p)
	local flat = (to - hop) * Vector3.new(1, 0, 1)
	local across = if flat.Magnitude > 0.1 then flat.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
	local bend = hop:Lerp(to, 0.35) + across * side * math.min(3, flat.Magnitude * 0.45) + Vector3.new(0, 1.2, 0)
	local q = 1 - s
	return hop * (q * q) + bend * (2 * q * s) + to * (s * s), 1 - 0.72 * s
end

-- seconds a pull takes over `distance` studs
function VoxelFlight.pullTime(distance: number): number
	return math.clamp(0.34 + distance * 0.012, 0.34, 0.62)
end

-- where pieces may lie ------------------------------------------------------------------

-- a pad, seen from its middle: the plate reaches `plate` studs out, then a step of `step` down to a
-- floor that reaches `floor`. The toy standing on it covers `toyX` by `toyZ` studs each way.
export type Area = { middle: Vector3, plate: number, floor: number, step: number, toyX: number, toyZ: number,
	solid: ((Vector3) -> boolean)? } -- whether the standing toy fills a point; nil with no toy there

-- the point of the area nearest to x, z where a piece `half` wide lies flat, clear of the toy
local function allowed(area: Area, x: number, z: number, half: number): (number, number, number)
	local tx, tz = area.toyX + half + 0.3, area.toyZ + half + 0.3
	if math.abs(x) < tx and math.abs(z) < tz then
		-- out by the nearer side
		if tx - math.abs(x) < tz - math.abs(z) then
			x = if x < 0 then -tx else tx
		else
			z = if z < 0 then -tz else tz
		end
	end
	local most = math.max(math.abs(x), math.abs(z))
	local plate, low = area.plate - half, area.plate + 1 + half
	if most > plate then
		-- never half over the edge: onto the plate if the toy leaves room, else down on the floor
		if math.max(tx, tz) <= plate and most < low then
			x, z = math.clamp(x, -plate, plate), math.clamp(z, -plate, plate)
		else
			local floor = math.max(low, area.floor - half)
			if math.abs(x) >= math.abs(z) then
				x, z = math.clamp(math.abs(x), low, floor) * (if x < 0 then -1 else 1), math.clamp(z, -floor, floor)
			else
				x, z = math.clamp(x, -floor, floor), math.clamp(math.abs(z), low, floor) * (if z < 0 then -1 else 1)
			end
			return x, z, -area.step
		end
	end
	return x, z, 0
end

-- Where a piece that wants to land near `want` lies: the first free place going round and out, so
-- pieces stay apart and each one's label can be read. With no room left, the emptiest place seen.
function VoxelFlight.spot(area: Area, want: Vector3, size: Vector3, taken: { Vector3 }, gap: number, tries: number?): Vector3
	local half = math.max(size.X, size.Z) / 2
	local best, bestRoom = area.middle, -1
	-- plain numbers, read once: a big break asks this for hundreds of pieces among hundreds
	local xs, zs = table.create(#taken), table.create(#taken)
	for i, other in taken do
		xs[i], zs[i] = other.X - area.middle.X, other.Z - area.middle.Z
	end
	local wantX, wantZ, last = want.X - area.middle.X, want.Z - area.middle.Z, 1
	for i = 0, tries or 64 do
		local far = gap * 0.62 * math.sqrt(i)
		local angle = i * 2.399963 -- the golden angle: an even spread
		local x, z, y = allowed(area, wantX + math.cos(angle) * far, wantZ + math.sin(angle) * far, half)
		local room = math.huge
		-- starting at whatever was in the way last time, most bad places are thrown out at once
		local n = #xs
		for step = 0, n - 1 do
			local j = (last - 1 + step) % n + 1
			local dx, dz = xs[j] - x, zs[j] - z
			local d = dx * dx + dz * dz
			if d < room then
				room = d
				if room <= bestRoom then
					last = j -- cannot beat the best so far
					break
				end
			end
		end
		if room > bestRoom then
			best, bestRoom = area.middle + Vector3.new(x, y + size.Y / 2, z), room
			if room >= gap * gap then
				break
			end
		end
	end
	return best
end

return VoxelFlight
