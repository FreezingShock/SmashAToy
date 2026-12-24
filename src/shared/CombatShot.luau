--!strict
-- The camera angles of a fight: for each weapon, where the camera wants to be at each moment. Pure;
-- client/CombatCam eases the real camera there and home again.
--
-- A shot is `Views[tool]`, or `Views.swing` for a weapon that fights in combos and `Views.ready` for
-- the wind-up of one that shoots. It gets a Scene and returns a View. Everything is measured from
-- the pad: angles in radians round the middle of it, heights from its top.
--
-- A view holds still, or cuts straight to a new place. Slow sweeps make people motion sick; only the
-- rocket is ridden along with.
local CombatShot = {}

export type View = {
	angle: number, -- where round the pad the camera is; 0 is toward +Z
	height: number,
	far: number, -- studs from the middle of the pad
	look: Vector3, -- what it looks at
	fov: number,
	roll: number, -- radians
}

export type Scene = {
	t: number, -- seconds since the shot began
	delay: number, -- when it lands
	side: number, -- 1 or -1: which way round the camera goes; swaps each time
	me: Vector3, -- the player's body, wherever the attack has put it
	stand: Vector3, -- where the player really is
	from: Vector3, -- where the shot left from
	to: Vector3, -- what is being hit
	half: Vector3, -- half the toy's size
	at: Vector3, -- the flying thing right now
	seat: Vector3, -- where the camera sits for a combo
	gaze: Vector3, -- and what it looks at
	cuts: { Cut }?, -- the finishing blow's two places, picked where the view is clear (client/FinalSmash)
}

-- radians round from where the player stands, studs higher, and how much of the way out
export type Cut = { turn: number, high: number, reach: number }

-- rank: a more important shot is not interrupted before it lands. lock: seconds after landing that
-- it still holds the camera. stay: seconds after landing before the camera goes home.
-- rate: how quickly the camera follows.
export type Plan = { rank: number, lock: number, stay: number, rate: number }
CombatShot.Plans = {
	swing = { rank = 1, lock = 0, stay = 0, rate = 13 },
	ready = { rank = 1, lock = 0, stay = 0, rate = 13 },
	blaster = { rank = 2, lock = 0, stay = 0.6, rate = 14 },
	disc = { rank = 2, lock = 0.1, stay = 0.6, rate = 14 },
	zapper = { rank = 3, lock = 0.25, stay = 0.6, rate = 14 },
	chompers = { rank = 2, lock = 0.4, stay = 1.6, rate = 13 },
	dynamite = { rank = 3, lock = 0.35, stay = 0.7, rate = 14 },
	anvil = { rank = 4, lock = 0.35, stay = 0.7, rate = 15 },
	rocket = { rank = 4, lock = 0.4, stay = 0.8, rate = 17 },
	blackhole = { rank = 4, lock = 0.4, stay = 0.65, rate = 13 },
	nuke = { rank = 5, lock = 0.9, stay = 1.7, rate = 13 },
	-- the toy is finished; nothing takes the camera until the drops have been seen
	final = { rank = 6, lock = 1.9, stay = 2.6, rate = 14 },
} :: { [string]: Plan }

CombatShot.Low = 6.5 -- the least for a combo, which is seen from a little above
CombatShot.Lowest, CombatShot.Highest = 2.2, 18 -- heights that stay over the floor, and under the beams and the rail (rays do not hit the ceiling)

-- The highest a camera may be at `at`, seen from the pad's own frame (which faces the door with -Z).
-- Along one side toys wait on ceiling claws, down to 14 studs; like the beams, no ray hits them.
function CombatShot.ceiling(at: Vector3): number
	return if at.X > 14 and at.X < 22 and at.Z > -5 and at.Z < 26 then 11 else CombatShot.Highest
end

CombatShot.Furthest = 30 -- studs from the middle of the pad: inside the smallest room

local function round(at: Vector3): number
	return math.atan2(at.X, at.Z)
end

local function out(at: Vector3): number
	return (at * Vector3.new(1, 0, 1)).Magnitude
end

local function wide(s: Scene): number
	return math.max(s.half.X, s.half.Z, 3)
end

-- far enough back to see a toy this size
local function back(s: Scene, extra: number): number
	return math.max(wide(s) + extra, s.half.Y * 1.35)
end

local function middle(s: Scene): Vector3
	return Vector3.new(0, s.half.Y, 0)
end

local function view(angle: number, height: number, far: number, look: Vector3, fov: number, roll: number?): View
	return { angle = angle, height = height, far = far, look = look, fov = fov, roll = roll or 0 }
end

-- something high overhead is followed only as far as the camera can still see the toy below
local function upTo(at: Vector3, most: number): Vector3
	return Vector3.new(at.X, math.min(at.Y, most), at.Z)
end

local Views: { [string]: (Scene) -> View } = {}

-- The camera keeps its seat (CombatShot.seats) while the blows land, and its head still too, for as
-- long as the player stays near the middle of the screen (CombatShot.gaze).
function Views.swing(s: Scene): View
	return view(round(s.seat), s.seat.Y, out(s.seat), s.gaze, 70)
end

-- over the shoulder while a shot is drawn
function Views.ready(s: Scene): View
	return view(round(s.stand) + s.side * 0.2, s.stand.Y + 2.4, out(s.stand) + 7.5, s.stand:Lerp(s.to, 0.65), 66)
end

function Views.blaster(s: Scene): View
	return view(round(s.stand) + s.side * 0.3, s.stand.Y + 1.8, out(s.stand) + 6.5, s.stand:Lerp(s.to, 0.75), 66)
end

-- level with the cut, side on
function Views.disc(s: Scene): View
	return view(round(s.from) + s.side * 0.85, s.to.Y + 1.8, back(s, 14), s.to, 68)
end

-- up from the floor as the bolt comes
function Views.zapper(s: Scene): View
	return view(round(s.from) + s.side * 0.7, 2.6, back(s, 13), s.from:Lerp(s.to, 0.8):Lerp(middle(s), 0.35), 68)
end

-- down on the floor beside the teeth
function Views.chompers(s: Scene): View
	return view(round(s.from) + s.side * 0.65, math.clamp(s.to.Y, 1.6, 8) + 1.4, back(s, 9.5), s.to, 62)
end

-- the throw, then in close while the fuse burns, then well back just before it blows
function Views.dynamite(s: Scene): View
	local a = round(s.from)
	if s.t < s.delay * 0.42 then
		return view(a + s.side * 0.3, 5, math.max(out(s.from) + 6, back(s, 11)), s.to, 68)
	elseif s.t < s.delay * 0.86 then
		return view(a + s.side * 0.75, 2.8, back(s, 8.5), s.at:Lerp(s.to, 0.4), 58)
	end
	return view(a + s.side * 0.75, 4.5, back(s, 17), middle(s), 74)
end

-- low at the side: it only looks up, then down with the anvil
function Views.anvil(s: Scene): View
	local top = s.half.Y * 2
	local hit = s.t >= s.delay
	local look = if hit then middle(s) else upTo(s.at, top + 9):Lerp(Vector3.new(0, top * 0.75, 0), 0.5)
	return view(round(s.from) + s.side * 0.85, 2.8, back(s, 14), look, if hit then 66 else 74)
end

-- rides beside the rocket, then breaks off to watch the blast
function Views.rocket(s: Scene): View
	local a = round(s.from)
	if s.t >= s.delay * 0.9 then
		return view(a + s.side * 0.7, 4.5, back(s, 17), middle(s), 72)
	end
	local along = (s.to - s.from) * Vector3.new(1, 0, 1)
	local way = if along.Magnitude > 0.1 then along.Unit else -s.from.Unit
	-- off to the side, or the player and the smoke would be in the way
	local eye = s.at - way * 5 + Vector3.new(-way.Z, 0, way.X) * s.side * 6
	return view(round(eye), s.from.Y + (s.at.Y - s.from.Y) * 0.4 + 3.4, math.max(out(eye), wide(s) + 7), s.at:Lerp(s.to, 0.6), 78)
end

-- in close while it feeds, back as it snaps shut
function Views.blackhole(s: Scene): View
	local a = round(s.from) + s.side * 0.65
	if s.t < s.delay * 0.24 then
		return view(a, 6, back(s, 16), s.to, 68)
	elseif s.t < s.delay + 0.08 then
		return view(a + s.side * 0.35, 3.6, back(s, 10.5), s.to:Lerp(middle(s), 0.25), 62, s.side * 0.08)
	end
	return view(a, 4.5, back(s, 16), middle(s), 74)
end

-- four cuts: the throw, the target closing in, up at the falling bomb, and far back for the cloud
function Views.nuke(s: Scene): View
	local d, a, top = s.delay, round(s.from), s.half.Y * 2
	if s.t < d * 0.2 then
		return view(a + s.side * 0.2, 4, out(s.from) + 7, upTo(s.at, top + 8):Lerp(middle(s), 0.4), 74)
	elseif s.t < d * 0.52 then
		return view(a + s.side * 0.75, 13, back(s, 15), Vector3.new(0, top * 0.35, 0), 66)
	elseif s.t < d * 0.97 then
		return view(a + s.side * 1.5, 2.6, back(s, 14), upTo(s.at, top + 13):Lerp(Vector3.new(0, top * 0.6, 0), 0.45), 78)
	end
	return view(a + s.side * 1.1, 6, back(s, 25), Vector3.new(0, 10, 0), 76)
end

CombatShot.Cut = 1 -- seconds into the finishing blow when the view changes place

-- two cuts, both on the player's side of the pad and off to one side of them: the burst,
-- then high across on the other side over everything it dropped. The bigger the toy, the bigger its blocks, so
-- the camera goes up and back to see past the near ones.
function Views.final(s: Scene): View
	local wide = math.max(s.half.X, s.half.Z, s.half.Y * 0.7)
	local big = math.clamp((wide - 3) / 6, 0, 1)
	local reach = math.clamp(wide + 12, 17, 27)
	local high = big * s.half.Y -- the blocks of a tall toy still hang up there when it starts
	local a = round(s.stand)
	local first = s.t < CombatShot.Cut
	local cut = if s.cuts then s.cuts[if first then 1 else 2] else { turn = s.side * (if first then 0.7 else -0.55), high = 2, reach = 1 }
	local turn = a + cut.turn
	if first then
		return view(turn + s.side * 0.12 * s.t, 7 + 10 * big + cut.high, (reach + 6 * big - s.t) * cut.reach, Vector3.new(0, 3 + 0.55 * high, 0),
			60 + 14 * big - 6 * s.t, s.side * 0.05)
	end
	local on = math.min(1, (s.t - CombatShot.Cut) / 1.6)
	return view(turn - s.side * 0.2 * on, math.clamp(reach * 0.75, 12, 17) + 3 * big + cut.high,
		(reach + 3 * big - 1 - 2 * on * (1 - big)) * cut.reach, Vector3.new(0, 1 + 0.5 * high * (1 - on), 0), 68 + 10 * big - 8 * on)
end

CombatShot.Views = Views

-- keeps a view inside the room
function CombatShot.fit(v: View): View
	v.height = math.clamp(v.height, CombatShot.Lowest, CombatShot.Highest)
	v.far = math.clamp(v.far, 6, CombatShot.Furthest)
	return v
end

-- How far out from the middle of the pad a camera at this angle has to be to stay clear of a box
-- round `box`, `half` its size each way, with `room` to spare.
function CombatShot.clear(angle: number, box: Vector3, half: Vector3, room: number): number
	local x, z = math.sin(angle), math.cos(angle)
	local wayX = (half.X + room + box.X * math.sign(x)) / math.max(math.abs(x), 1e-6)
	local wayZ = (half.Z + room + box.Z * math.sign(z)) / math.max(math.abs(z), 1e-6)
	return math.max(0, math.min(wayX, wayZ))
end

-- What hangs over the pad and answers no ray, in the pad's frame: studs from the middle of its top.
-- tests/combat_cam compares these with what server/Ceiling and server/SmashPad build.
local ROOF, OPENING = 22.8, 14.5 -- the ceiling, and half the opening in it that tall toys reach into
local HANGING = {
	{ low = Vector3.new(-13.5, 17.6, 15), high = Vector3.new(13.5, 21, 16.6) }, -- the sign
	{ low = Vector3.new(14.5, 12.8, -1), high = Vector3.new(21, 20.8, 23.5) }, -- toys on their claws, and the rail
}

local function crosses(from: Vector3, way: Vector3, low: Vector3, high: Vector3): boolean
	local near, far = 0, 1
	for _, axis in { { from.X, way.X, low.X, high.X }, { from.Y, way.Y, low.Y, high.Y }, { from.Z, way.Z, low.Z, high.Z } } do
		local at, go, a, b = axis[1], axis[2], axis[3], axis[4]
		if math.abs(go) < 1e-6 then
			if at < a or at > b then
				return false
			end
		else
			local one, two = (a - at) / go, (b - at) / go
			near, far = math.max(near, math.min(one, two)), math.min(far, math.max(one, two))
		end
	end
	return near <= far
end

-- whether the ceiling, the sign or the claws come between two points
function CombatShot.shaded(from: Vector3, to: Vector3): boolean
	local way = to - from
	if (from.Y - ROOF) * (to.Y - ROOF) < 0 then
		local at = from + way * ((ROOF - from.Y) / way.Y)
		if math.max(math.abs(at.X), math.abs(at.Z)) > OPENING then
			return true
		end
	end
	for _, box in HANGING do
		if crosses(from, way, box.low, box.high) then
			return true
		end
	end
	return false
end

-- how high a combo is watched from, always the same for one toy, so no jump swaps high for low
function CombatShot.level(half: Vector3): number
	return math.clamp(half.Y * 0.5 + 4, 7, 11)
end

export type Seat = { at: Vector3, cost: number }

-- Places to watch one side of a combo from. `side` is out from the middle of that side of the toy.
-- client/CombatCam adds to the cost of one for every blow it would miss and takes the cheapest. They
-- stand back from the toy by its size, and a good one turns the view little from `before`.
function CombatShot.seats(side: Vector3, half: Vector3, before: Vector3): { Seat }
	local flat = Vector3.new(1, 0, 1)
	local face = if out(side) < 0.5 then -before else side
	local size, high = math.max(half.X, half.Z), CombatShot.level(half)
	local list: { Seat } = {}
	for _, aside in { -0.65, -0.45, -0.25, 0.25, 0.45, 0.65 } do
		local a = round(face) + aside
		for _, more in { 13, 16, 19 } do
			local far = math.clamp(size + more, 16, CombatShot.Furthest)
			local at = Vector3.new(math.sin(a) * far, high, math.cos(a) * far)
			local way = (face.Unit * (size + 2) - at) * flat
			local turn = math.acos(math.clamp(way.Unit:Dot((before * flat + Vector3.new(0, 0, 1e-4)).Unit), -1, 1))
			table.insert(list, { at = at, cost = turn * 8 + math.max(0, turn - 0.7) * 45 + (19 - more) * 0.4 })
		end
	end
	return list
end

-- What a combo's camera at `seat` looks at while the player hits `to` from `body`. With `before`, what
-- it looked at until now, it turns no more than it must: the view rests while the player is near the
-- middle of the screen, and otherwise follows until they are.
local REST = Vector2.new(math.rad(11), math.rad(8)) -- how far off the middle they may be, across and up
function CombatShot.gaze(seat: Vector3, body: Vector3, to: Vector3, before: Vector3?): Vector3
	local want = body:Lerp(to, 0.35)
	if not before then
		return want
	end
	local function angles(at: Vector3): (number, number)
		local way = at - seat
		return math.atan2(way.X, way.Z), math.atan2(way.Y, out(way))
	end
	local yaw, pitch = angles(want)
	local yaw0, pitch0 = angles(before)
	local across = (yaw0 - yaw + math.pi) % (2 * math.pi) - math.pi
	yaw += math.clamp(across, -REST.X, REST.X)
	pitch += math.clamp(pitch0 - pitch, -REST.Y, REST.Y)
	local far = (want - seat).Magnitude
	return seat + Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch)) * far
end

CombatShot.Bounce = 0.5 -- 1 would settle without going past; lower bounces more

-- one step of an elastic spring, exact at any frame rate: the new value and speed
function CombatShot.spring(value: number, speed: number, goal: number, rate: number, dt: number, bounce: number?): (number, number)
	local off, z = value - goal, bounce or CombatShot.Bounce
	local beat = rate * math.sqrt(1 - z * z)
	local fade, c, s = math.exp(-z * rate * dt), math.cos(beat * dt), math.sin(beat * dt)
	local b = (speed + z * rate * off) / beat
	return goal + (off * c + b * s) * fade, ((b * beat - z * rate * off) * c - (off * beat + z * rate * b) * s) * fade
end

return CombatShot
