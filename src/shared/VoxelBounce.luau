--!strict
-- A loose piece thrown against the toy still standing: it bounces off, tumbles down and comes to rest.
-- Pure math, run once on the server, which sends the corners of the flight (client draws the arcs
-- between them with VoxelFlight), so no screen has to simulate anything.
local VoxelFlight = require(script.Parent.VoxelFlight)

local VoxelBounce = {}

local STEP = 1 / 40
local LONGEST = 4 -- seconds; a piece still moving then is sent on to its spot
local HIGH = 3.5 -- studs above the floor a piece may rest on the toy, so it can be collected
local DEEP = 3 -- and how far in from the toy's sides
local MOST = 10 -- corners in one flight

-- the corners of the flight, and whether it came to rest on the toy. `points` is nil when the toy
-- was never touched; `settled` is false when it could not find a place in time.
export type Result = { points: { VoxelFlight.Corner }?, settled: boolean, perched: boolean }

function VoxelBounce.run(area: VoxelFlight.Area, start: Vector3, velocity: Vector3, half: number): Result
	local solid = area.solid
	if not solid then
		return { points = nil, settled = true, perched = false }
	end
	local middle, edge = area.middle, area.floor - half
	local x, y, z = start.X, start.Y, start.Z
	local vx, vy, vz = velocity.X, velocity.Y, velocity.Z
	local free = not solid(start) -- one that starts inside the toy works its way out first
	local points: { VoxelFlight.Corner } = {}
	local touched, standing = false, false

	local function hits(px: number, py: number, pz: number): boolean
		return free and solid(Vector3.new(px, py, pz))
	end
	local function corner(t: number, roll: boolean)
		local point = { at = Vector3.new(x, y, z), t = t, roll = roll }
		if #points < MOST then
			table.insert(points, point)
		else
			points[MOST] = point
		end
	end

	local t = 0
	while t < LONGEST do
		t += STEP
		vy -= VoxelFlight.Gravity * STEP
		local bounced = false

		local nx = math.clamp(x + vx * STEP, middle.X - edge, middle.X + edge)
		if vx ~= 0 and hits(nx + math.sign(vx) * half, y, z) then
			vx, touched, bounced = -vx * 0.45, true, true
		else
			x = nx
		end
		local nz = math.clamp(z + vz * STEP, middle.Z - edge, middle.Z + edge)
		if vz ~= 0 and hits(x, y, nz + math.sign(vz) * half) then
			vz, touched, bounced = -vz * 0.45, true, true
		else
			z = nz
		end

		local dx, dz = x - middle.X, z - middle.Z
		local ground = middle.Y + half - (if math.max(math.abs(dx), math.abs(dz)) > area.plate then area.step else 0)
		local ny = y + vy * STEP
		local onToy = vy < 0 and hits(x, ny - half, z)
		if onToy or ny <= ground then
			if onToy then
				touched = true
			else
				y = ground
			end
			if vy < -9 then
				vy, bounced = -vy * 0.3, true
				vx, vz = vx * 0.65, vz * 0.65
				standing = false
			else
				vy, standing = 0, true
				vx, vz = vx * 0.86, vz * 0.86
			end
			-- too high up or too far under it to be collected: tumble off the nearer side
			local deepX, deepZ = area.toyX - math.abs(dx), area.toyZ - math.abs(dz)
			local stuck = math.min(deepX, deepZ) > DEEP or (onToy and y - half - middle.Y > HIGH)
			if stuck and standing then
				if deepX < deepZ then
					vx, vz = if dx < 0 then -11 else 11, vz * 0.5
				else
					vx, vz = vx * 0.5, if dz < 0 then -11 else 11
				end
				vy, standing, bounced = 13, false, true
			elseif standing and vx * vx + vz * vz < 3 then
				corner(t, true)
				return { points = if touched then points else nil, settled = true, perched = onToy }
			end
		elseif vy > 0 and hits(x, ny + half, z) then
			vy, touched, bounced = 0, true, true
		else
			y, standing = ny, false
		end
		free = free or not solid(Vector3.new(x, y, z))
		if bounced then
			corner(t, false)
		end
	end
	corner(t, false)
	return { points = if touched then points else nil, settled = false, perched = false }
end

return VoxelBounce
