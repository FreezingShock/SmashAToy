--!strict
-- The ceiling line that waiting toys hang from, as numbers: from the claw machine, over the
-- hatch where new toys come up, to the places beside the smash pad, and the arm that takes the first one over the pad. Pure.
-- Everything is measured from the middle of the pad on the floor, with the door on +Z.
--
-- A toy's spot on the line is one number: 1 is next, 5 the last place, QueueLine.Dock standing in the open hatch.
local Config = require(script.Parent.Config)
local Layout = require(script.Parent.MapLayout)

local SPEC = Layout.queueLine
local K = Config.Conveyor

local QueueLine = {}

QueueLine.Shown = SPEC.shown
QueueLine.Dock = SPEC.shown + 1 -- where a new toy is picked up
QueueLine.Rail = SPEC.rail
local LIFTED = SPEC.shown + 0.6 -- over the hatch, up at the rail
QueueLine.Lifted = LIFTED

type Leg = { length: number, x: number, z: number, dx: number, dz: number, turn: number, r: number }

-- the corners of the path rounded off: straights, and quarter turns (`turn` is 1 or -1)
local function legsOf(points: { { number } }, r: number): ({ Leg }, number)
	local legs: { Leg }, total = {}, 0
	local function add(leg: Leg)
		table.insert(legs, leg)
		total += leg.length
	end
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local x, z = b[1] - a[1], b[2] - a[2]
		local far = math.sqrt(x * x + z * z)
		local dx, dz = x / far, z / far
		local first, last = if i > 1 then r else 0, if i < #points - 1 then r else 0
		add({ length = far - first - last, x = a[1] + dx * first, z = a[2] + dz * first, dx = dx, dz = dz, turn = 0, r = 0 })
		local c = points[i + 2]
		if c then
			local cross = dx * (c[2] - b[2]) - dz * (c[1] - b[1])
			add({ length = math.pi / 2 * r, x = b[1] - dx * r, z = b[2] - dz * r, dx = dx, dz = dz, turn = if cross > 0 then 1 else -1, r = r })
		end
	end
	return legs, total
end

local legs, length = legsOf(SPEC.path, SPEC.corner)
QueueLine.Length = length

-- the point `s` studs along the rail and the way it runs there: x, z, dx, dz
function QueueLine.at(s: number): (number, number, number, number)
	s = math.clamp(s, 0, length)
	for i, leg in legs do
		if s <= leg.length or i == #legs then
			if leg.turn == 0 then
				return leg.x + leg.dx * s, leg.z + leg.dz * s, leg.dx, leg.dz
			end
			-- the middle of the turn is `r` to the side it turns to
			local sx, sz = -leg.dz * leg.turn, leg.dx * leg.turn
			local a = s / leg.r
			local sin, cos = math.sin(a), math.cos(a)
			return leg.x + leg.dx * sin * leg.r + sx * (1 - cos) * leg.r, leg.z + leg.dz * sin * leg.r + sz * (1 - cos) * leg.r,
				leg.dx * cos + sx * sin, leg.dz * cos + sz * sin
		end
		s -= leg.length
	end
	error("the rail has no length")
end

-- the rail in pieces short enough to look round: where each begins and ends along it, and whether it bends
function QueueLine.pieces(): { { from: number, to: number, bend: boolean } }
	local out, s = {}, 0
	for _, leg in legs do
		local n = if leg.turn == 0 then 1 else 6
		for i = 1, n do
			table.insert(out, { from = s + leg.length * (i - 1) / n, to = s + leg.length * i / n, bend = leg.turn ~= 0 })
		end
		s += leg.length
	end
	return out
end

-- how far along the rail the spots are: the places run back from its far end
local firstAt = length - math.abs(SPEC.first - SPEC.path[#SPEC.path][2])
local dockAt = 0
do
	local best = math.huge
	for i = 0, 2000 do
		local s = length * i / 2000
		local x, z = QueueLine.at(s)
		local off = (x - SPEC.dockX) ^ 2 + (z - SPEC.dockZ) ^ 2
		if off < best then
			best, dockAt = off, s
		end
	end
end
local lastAt = firstAt - (SPEC.shown - 1) * SPEC.spacing

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- toys face -Z in their data. On the rail they look out between the pad and the door
local FACE, DOCK_FACE = -math.pi / 2 - 0.55, -math.pi / 2

-- where a toy at `spot` has the middle of its floor, and which way it looks
function QueueLine.pose(spot: number): CFrame
	if spot > LIFTED then
		local y = lerp(SPEC.rail - SPEC.hang, SPEC.dockTop, smooth(math.min(1, (spot - LIFTED) / (QueueLine.Dock - LIFTED))))
		return CFrame.new(SPEC.dockX, y, SPEC.dockZ) * CFrame.Angles(0, DOCK_FACE, 0)
	end
	local s, face
	if spot > SPEC.shown then
		local t = (spot - SPEC.shown) / (LIFTED - SPEC.shown)
		s, face = lerp(lastAt, dockAt, smooth(t)), lerp(FACE, DOCK_FACE, t)
	else
		s, face = firstAt - (spot - 1) * SPEC.spacing, FACE
	end
	local x, z = QueueLine.at(s)
	return CFrame.new(x, SPEC.rail - SPEC.hang, z) * CFrame.Angles(0, face, 0)
end

-- the arm: it turns on the first place and reaches to the middle of the pad
QueueLine.Hub = Vector3.new(SPEC.x, SPEC.rail, SPEC.first)
QueueLine.Reach = math.sqrt(SPEC.x ^ 2 + SPEC.first ^ 2)
QueueLine.Along = Vector3.new(-SPEC.x, 0, -SPEC.first) / QueueLine.Reach

QueueLine.Landing = K.Carry + K.Fall -- seconds from leaving the line to touching down
QueueLine.Arrival = QueueLine.Landing + K.Settle

-- the hatch, `t` seconds after it began to open: how far open, 0 to 1
QueueLine.HatchSeconds = K.Open + K.Raise -- until the claw has the toy
function QueueLine.hatch(t: number): number
	local shut = QueueLine.HatchSeconds + K.Shut
	if t < shut then
		return smooth(math.clamp(t / K.Open, 0, 1))
	end
	return 1 - smooth(math.clamp((t - shut) / K.Open, 0, 1))
end

-- how far a toy this tall is still down inside it
function QueueLine.sunk(t: number, tall: number): number
	return (SPEC.dockTop + tall + 0.3) * (1 - smooth(math.clamp((t - K.Open) / K.Raise, 0, 1)))
end

-- the same for one a claw pulls straight up to the rail, measured down from there
function QueueLine.pulled(t: number, tall: number): number
	return (SPEC.rail - SPEC.hang + tall + 0.3) * (1 - smooth(math.clamp((t - K.Open) / K.Pull, 0, 1)))
end

-- A toy just won, lowered onto the empty pad at full size by a claw of its own, `t` seconds after it
-- set off: how high its floor is above the pad, how tall it is squashed, how far open the claw is and
-- how far the claw has gone back up, 0 to 1.
QueueLine.Lowered = K.Lower + K.LetGo + K.Leave -- seconds until the claw is out of sight
-- `height` is its own and the claw's over it. It starts with that top at the rail, so a big toy is in view from the start; the biggest still come down a bit.
local LEAST_DROP = 4 -- studs
function QueueLine.lowered(t: number, height: number): (number, number, number, number)
	local down = math.clamp(t / K.Lower, 0, 1)
	local settle = math.clamp((t - K.Lower) / K.Settle, 0, 1)
	local away = math.clamp((t - K.Lower - K.LetGo) / K.Leave, 0, 1)
	return math.max(LEAST_DROP, SPEC.rail - height) * (1 - down) ^ 2, 1 - 0.12 * math.sin(settle * math.pi) * (1 - settle),
		smooth(math.clamp((t - K.Lower) / K.LetGo, 0, 1)), away * away
end

-- how far out the arm is `t` seconds after it set off, 0 to 1
function QueueLine.arm(t: number): number
	if t <= K.Carry then
		return smooth(math.clamp(t / K.Carry, 0, 1))
	end
	return 1 - smooth(math.clamp((t - K.Carry) / K.Retract, 0, 1))
end

-- The toy on its way to the pad, `t` seconds after the arm set off: its floor, how much of its full
-- size it has, and how tall it is squashed. `small` is its size on the line, as a share of full size;
-- `top` is the height of the pad.
function QueueLine.flight(t: number, small: number, top: number): (CFrame, number, number)
	local high = SPEC.rail - SPEC.hang
	if t < K.Carry then
		local e = QueueLine.arm(t)
		local at = QueueLine.Hub + QueueLine.Along * (QueueLine.Reach * e)
		return CFrame.new(at.X, high, at.Z) * CFrame.Angles(0, lerp(FACE, -math.pi, e), 0), small, 1
	end
	local fall = math.clamp((t - K.Carry) / K.Fall, 0, 1)
	local size, squash = lerp(small, 1, smooth(fall)), 1
	if t > QueueLine.Landing then
		local s = math.clamp((t - QueueLine.Landing) / K.Settle, 0, 1)
		squash = 1 - 0.24 * math.sin(s * math.pi * 1.5) * (1 - s)
	end
	return CFrame.new(0, lerp(high, top, fall * fall), 0) * CFrame.Angles(0, math.pi, 0), size, squash
end

return QueueLine
