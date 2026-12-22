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
}

-- rank: a more important shot is not interrupted before it lands. lock: seconds after landing that
-- it still holds the camera. stay: seconds after landing before the camera goes home.
-- rate: how quickly the camera follows.
export type Plan = { rank: number, lock: number, stay: number, rate: number }
CombatShot.Plans = {
	swing = { rank = 1, lock = 0, stay = 0, rate = 7 },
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
} :: { [string]: Plan }

CombatShot.Lowest, CombatShot.Highest = 2.2, 19 -- heights that stay over the floor and under the ceiling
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

-- The camera keeps its seat (CombatShot.seat) while the blows land, and turns its head a little after
-- the player, who stays near the middle of the screen: the still thing the eye can rest on.
function Views.swing(s: Scene): View
	local look = s.me:Lerp(s.to, 0.25)
	return view(round(s.seat), s.seat.Y, out(s.seat), look, 70)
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
	return view(round(eye), s.at.Y + 3.4, math.max(out(eye), wide(s) + 7), s.at:Lerp(s.to, 0.6), 78)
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

local ASIDE = 0.95 -- radians round from straight behind the player
local OFF = 15 -- studs from the player, always the same, so they stay the same size

-- whether a camera at `eye` sees a player who hits the toy from `body`: it is on their side of it
function CombatShot.sees(eye: Vector3, body: Vector3): boolean
	local way, face = (eye - body) * Vector3.new(1, 0, 1), body * Vector3.new(1, 0, 1)
	return way.Magnitude > 0.1 and way.Unit:Dot(face.Unit) > 0.25
end

-- Where to watch a combo from: beside the player who hits from `body`, on the side that will still
-- see them at `next`, or else the side nearer to where the camera is now. The height never changes.
function CombatShot.seat(body: Vector3, next: Vector3, eye: Vector3): Vector3
	local best, most = Vector3.zero, -math.huge
	for _, side in { -1, 1 } do
		local a = round(body) + side * ASIDE
		local at = Vector3.new(body.X + math.sin(a) * OFF, body.Y + 4.5, body.Z + math.cos(a) * OFF)
		local good = (if CombatShot.sees(at, next) then 100 else 0) - ((at - eye) * Vector3.new(1, 0, 1)).Magnitude
		if good > most then
			best, most = at, good
		end
	end
	return best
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
