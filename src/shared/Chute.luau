-- The chutes from the toy machines to the ceiling rail, as pure numbers: what stands in each room
-- (server/Conveyor builds it) and the trip a won toy takes through it (client/BeltQueue plays it).
-- Everything is measured from the middle of the smash pad on the floor, with the door on +Z.
--
-- A capsule leaves the port on the back of a machine, climbs, crosses over it and bends into a station
-- clamped on the rail. There it drops, charges up, bursts, and the toy puts itself together in a claw.
local Layout = require(script.Parent.MapLayout)

local Chute = {}

local SPEC = Layout.queueLine
local RAIL = SPEC.rail
local RAIL_X = SPEC.path[1][1]

Chute.Rail, Chute.Hang = RAIL, SPEC.hang
Chute.Tube = 2.4 -- studs, how wide the glass is
Chute.Out = 1.3 -- seconds until the capsule is at the station
Chute.Drop = 1.45 -- it has come down under it and begins to charge
Chute.Burst = 2.05 -- it bursts, and the toy starts to build
Chute.Held = 2.55 -- the claw has the toy: from here it rides the rail
Chute.Watch = 3.3 -- the camera stays this long, then lets the toy go on by itself
Chute.DoorsShut = Chute.Held + 0.5
Chute.Ride = 40 -- studs a second along the rail

-- `back`: how far its back face is behind the machine's middle. `side`: how far to one side of the
-- middle the chute goes up, clear of what stands on top. `port`: how high the way out is.
local MACHINES = {
	claw = { back = 4.2, side = 4, port = 11 },
	drop = { back = 3.7, side = 4.5, port = 11 },
	cannon = { back = 6.8, side = 4, port = 7.5 },
}
Chute.Ids = { "claw", "drop", "cannon" }
Chute.Models = { claw = "ClawChute", drop = "DropChute", cannon = "CannonChute" }

export type Chute = {
	id: string,
	z: number, -- the machine's middle, and the station's
	back: number, -- x of the machine's back face
	route: { Vector3 },
	length: number,
	station: Vector3,
}

local made: { [string]: Chute } = {}

local function item(id: string): any
	for _, one in Layout.items do
		if one.id == id then
			return one
		end
	end
	error("no machine " .. id)
end

function Chute.of(id: string?): Chute
	local name = if id and MACHINES[id] then id else "claw"
	if made[name] then
		return made[name]
	end
	local spec, at = MACHINES[name], item(name)
	local back = at.x - spec.back
	local x, z = back - 1.35, at.z + spec.side
	local route = { Vector3.new(back + 0.6, spec.port, z), Vector3.new(x, spec.port, z), Vector3.new(x, RAIL, z) }
	local from, to = RAIL_X - 10.5, RAIL_X - 4 -- the bend that brings it in line with the station
	for i = 0, 8 do
		local k = i / 8
		table.insert(route, Vector3.new(from + (to - from) * k, RAIL, z - spec.side * k * k * (3 - 2 * k)))
	end
	table.insert(route, Vector3.new(RAIL_X - 2.3, RAIL, at.z))
	local length = 0
	for i = 2, #route do
		length += (route[i] - route[i - 1]).Magnitude
	end
	made[name] = { id = name, z = at.z, back = back, route = route, length = length, station = Vector3.new(RAIL_X, RAIL - 0.1, at.z) }
	return made[name]
end

-- the point `s` studs along the way
function Chute.along(chute: Chute, s: number): Vector3
	local route = chute.route
	s = math.clamp(s, 0, chute.length)
	for i = 2, #route do
		local long = (route[i] - route[i - 1]).Magnitude
		if s <= long then
			return route[i - 1]:Lerp(route[i], s / long)
		end
		s -= long
	end
	return route[#route]
end

-- how far along the capsule is `t` seconds into the trip
function Chute.travel(chute: Chute, t: number): number
	return chute.length * math.clamp((t - 0.15) / (Chute.Out - 0.15), 0, 1) ^ 1.25
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
Chute.smooth = smooth

-- how far open the station's floor doors are
function Chute.doors(t: number): number
	return smooth((t - Chute.Out) / 0.2) * (1 - smooth((t - Chute.DoorsShut) / 0.3))
end

-- where the camera stands and what it looks at: behind the machine for the climb, then round to the station
function Chute.camera(chute: Chute, t: number): (Vector3, Vector3)
	local z = chute.z
	local reveal, aim = Vector3.new(RAIL_X + 9.5, 17.5, z - 8), Vector3.new(RAIL_X - 0.3, 17.2, z + 0.2)
	local k = smooth((t - 0.35) / 1.05)
	local eye = Vector3.new(chute.back - 0.6, 18, z - 13):Lerp(reveal, k) + Vector3.new(0, 4.5 * math.sin(k * math.pi), 0)
	local look = Chute.along(chute, Chute.travel(chute, t)):Lerp(aim, smooth((t - 0.7) / 0.7))
	return eye, look
end

-- what stands in the room --------------------------------------------------------------------------

export type Piece = {
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material,
	clear: number?, -- transparency
	along: number?, -- a ring of the chute, this far along the way: it lights as the capsule passes
	side: number?, -- a floor door, and which way it swings
	hinge: CFrame?,
	spin: boolean?, -- part of the gear on the lid
}

local DARK = Color3.fromRGB(34, 36, 52)
local MID = Color3.fromRGB(58, 62, 92)
local SHELL = Color3.fromRGB(140, 150, 205)
local STEEL = Color3.fromRGB(154, 167, 184)
local YELLOW = Color3.fromRGB(255, 196, 61)
local GLASS = Color3.fromRGB(120, 225, 255)
local RING_GAP = 2.7

function Chute.parts(chute: Chute, accent: Color3): { Piece }
	local out: { Piece } = {}
	local Metal, Plastic, Neon = Enum.Material.Metal, Enum.Material.SmoothPlastic, Enum.Material.Neon
	local function add(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Piece
		local piece = { name = name, size = size, at = at, color = color, material = material }
		table.insert(out, piece)
		return piece
	end
	local route, tube = chute.route, Chute.Tube
	local port = route[1] - Vector3.new(0.6, 0, 0)

	-- the way out of the machine's back
	add("Port", Vector3.new(0.5, 3.6, 3.6), CFrame.new(port - Vector3.new(0.15, 0, 0)), DARK, Metal)
	add("PortGlow", Vector3.new(0.2, 3, 3), CFrame.new(port - Vector3.new(0.45, 0, 0)), accent, Neon)
	add("PortPlate", Vector3.new(0.2, 2.6, 2.6), CFrame.new(port - Vector3.new(0.55, 0, 0)), MID, Metal)
	add("Stub", Vector3.new(1.6, tube - 0.3, tube - 0.3), CFrame.new(route[2]:Lerp(route[1], 0.5) - Vector3.new(0.5, 0, 0)), MID, Metal)

	local done, since = (route[2] - route[1]).Magnitude, 1.2
	for i = 2, #route - 1 do
		local a, b = route[i], route[i + 1]
		local long = (b - a).Magnitude
		local way = (b - a) / long
		local up = if math.abs(way.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
		local mid = CFrame.lookAt((a + b) / 2, b, up)
		add("Glass", Vector3.new(tube - 0.3, tube - 0.3, long), mid, GLASS, Plastic).clear = 0.7
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				add("Edge", Vector3.new(0.2, 0.2, long + 0.08), mid * CFrame.new(sx * (tube / 2 - 0.12), sy * (tube / 2 - 0.12), 0), accent, Neon)
			end
		end
		while since <= long do
			local frame = CFrame.lookAt(a + way * since, a + way * (since + 1), up)
			for _, k in { 1, -1 } do
				add("Ring", Vector3.new(tube + 0.45, 0.35, 0.5), frame * CFrame.new(0, k * tube / 2, 0), YELLOW, Metal).along = done + since
				add("Ring", Vector3.new(0.35, tube - 0.1, 0.5), frame * CFrame.new(k * tube / 2, 0, 0), YELLOW, Metal).along = done + since
			end
			since += RING_GAP
		end
		since -= long
		done += long
	end
	for _, at in { route[2], route[3] } do
		add("Elbow", Vector3.one * (tube + 0.5), CFrame.new(at), MID, Metal)
		add("ElbowBand", Vector3.new(tube + 0.66, 0.3, tube + 0.66), CFrame.new(at), YELLOW, Metal)
		add("ElbowBand", Vector3.new(0.3, tube + 0.66, tube + 0.66), CFrame.new(at), DARK, Metal)
	end
	add("Strut", Vector3.new(0.4, 1.7, 0.4), CFrame.new(RAIL_X - 10.5, RAIL + 2, route[3].Z), DARK, Metal)

	-- the station: a flanged mouth, clamps on the rail, corner posts, a gear on the lid and floor doors
	local at = CFrame.new(chute.station)
	add("Flange", Vector3.new(0.35, 3.5, 3.7), at * CFrame.new(-2.25, 0.1, 0), DARK, Metal)
	add("FlangeStep", Vector3.new(0.3, 3.1, 3.1), at * CFrame.new(-2.55, 0.1, 0), YELLOW, Metal)
	for _, k in { 1, -1 } do
		add("Lip", Vector3.new(0.12, 0.22, 3), at * CFrame.new(-2.75, 0.1 + k * 1.4, 0), accent, Neon)
		add("Lip", Vector3.new(0.12, 2.6, 0.22), at * CFrame.new(-2.75, 0.1, k * 1.4), accent, Neon)
		for _, j in { 1, -1 } do
			add("Bolt", Vector3.one * 0.3, at * CFrame.new(-2.5, 0.1 + k * 1.55, j * 1.65), STEEL, Metal)
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local corner = at * CFrame.new(sx * 1.9, 0, sz * 1.9) * CFrame.Angles(0, math.pi / 4, 0)
			add("Post", Vector3.new(0.75, 3.5, 0.75), corner, MID, Metal)
			add("PostCap", Vector3.new(0.9, 0.35, 0.9), corner * CFrame.new(0, -1.55, 0), YELLOW, Metal)
			add("PostCap", Vector3.new(0.9, 0.35, 0.9), corner * CFrame.new(0, 1.55, 0), YELLOW, Metal)
		end
		add("Side", Vector3.new(0.25, 1.2, 3.1), at * CFrame.new(sx * 1.95, 0.9, 0), SHELL, Metal)
		add("SideGlow", Vector3.new(0.1, 0.18, 3.1), at * CFrame.new(sx * 2.1, 0.35, 0), accent, Neon)
		-- a narrow leaf each side: the claw passes between them
		local hinge = at * CFrame.new(sx * 1.6, -1.4, 0)
		for _, leaf in { { "Door", Vector3.new(0.55, 0.2, 3.1), -sx * 0.3, 0, STEEL, Metal }, { "DoorGlow", Vector3.new(0.16, 0.08, 2.6), -sx * 0.45, -0.13, YELLOW, Neon } } do
			local piece = add(leaf[1] :: any, leaf[2] :: any, hinge * CFrame.new(leaf[3] :: any, leaf[4] :: any, 0), leaf[5] :: any, leaf[6] :: any)
			piece.side, piece.hinge = sx, hinge
		end
	end
	add("Lid", Vector3.new(3.6, 0.35, 3.6), at * CFrame.new(0, 1.75, 0), SHELL, Metal)
	add("LidPlate", Vector3.new(2.8, 0.14, 2.8), at * CFrame.new(0, 1.98, 0), DARK, Metal)
	for i = 0, 3 do
		local spoke = add("Gear", Vector3.new(2.5, 0.22, 0.5), at * CFrame.new(0, 2.15 + i * 0.012, 0) * CFrame.Angles(0, i * math.pi / 4, 0), YELLOW, Metal)
		spoke.spin = true
	end
	add("Lamp", Vector3.new(0.8, 0.2, 0.8), at * CFrame.new(0, 2.34, 0), accent, Neon)
	add("Hanger", Vector3.new(0.5, 1.2, 0.5), at * CFrame.new(0, 2.9, 0), DARK, Metal)
	for _, sz in { -1, 1 } do
		add("Clamp", Vector3.new(2.5, 1.3, 0.5), at * CFrame.new(0, 0.1, sz * 2.35), DARK, Metal)
		add("ClampTop", Vector3.new(2.7, 0.2, 0.6), at * CFrame.new(0, 0.85, sz * 2.35), YELLOW, Metal)
		for _, sx in { -1, 1 } do
			add("Bolt", Vector3.new(0.3, 0.3, 0.2), at * CFrame.new(sx * 0.95, 0.1, sz * 2.65), STEEL, Metal)
		end
	end
	return out
end

return Chute
