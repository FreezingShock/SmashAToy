--!strict
-- The camera angles of a fight: for each weapon, where the camera wants to be at each moment. Pure;
-- client/CombatCam eases the real camera there and home again.
--
-- A shot is `Views[tool]`, or `Views.swing` for a weapon that fights in combos and `Views.ready` for
-- the wind-up of one that shoots. It gets a Scene and returns a View. Everything is measured from
-- the pad: angles in radians round the middle of it, heights from its top.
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
	last: boolean, -- a combo's finisher
	angle: number, -- where a combo's strike comes from, round the pad
	style: number, -- which look this combo has, from 1
}

-- rank: a more important shot is not interrupted before it lands. lock: seconds after landing that
-- it still holds the camera. stay: seconds after landing before the camera goes home.
-- rate: how quickly the camera follows.
export type Plan = { rank: number, lock: number, stay: number, rate: number }
CombatShot.Plans = {
	swing = { rank = 1, lock = 0, stay = 0, rate = 5 },
	ready = { rank = 1, lock = 0, stay = 0, rate = 5 },
	blaster = { rank = 2, lock = 0, stay = 0.75, rate = 6 },
	disc = { rank = 2, lock = 0.1, stay = 0.75, rate = 7 },
	zapper = { rank = 3, lock = 0.25, stay = 0.7, rate = 7 },
	chompers = { rank = 2, lock = 0.4, stay = 2.2, rate = 5 },
	dynamite = { rank = 3, lock = 0.35, stay = 0.8, rate = 7 },
	anvil = { rank = 4, lock = 0.35, stay = 0.8, rate = 8.5 },
	rocket = { rank = 4, lock = 0.4, stay = 0.95, rate = 9 },
	blackhole = { rank = 4, lock = 0.4, stay = 0.8, rate = 5.5 },
	nuke = { rank = 5, lock = 1.1, stay = 1.9, rate = 5.5 },
} :: { [string]: Plan }

CombatShot.Styles = 4
CombatShot.Lowest, CombatShot.Highest = 1.4, 19 -- heights that stay over the floor and under the ceiling
CombatShot.Furthest = 30 -- studs from the middle of the pad: inside the smallest room

local function ramp(t: number, a: number, b: number): number
	local x = math.clamp((t - a) / (b - a), 0, 1)
	return x * x * (3 - 2 * x)
end

local function mix(a: number, b: number, x: number): number
	return a + (b - a) * x
end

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

-- the looks of a combo: round to the side by, height over the body, studs back, field of view
local STYLES = {
	{ 0.66, 3.2, 12, 66 }, -- over the shoulder
	{ 1.05, 0.4, 13, 62 }, -- side on and low
	{ 0.5, 7.5, 13, 68 }, -- from above
	{ 0.85, 1.6, 10.5, 72 }, -- close and wide
}

-- goes round the toy after the body, so the blow and who strikes it are both in view
function Views.swing(s: Scene): View
	local style = STYLES[(s.style - 1) % #STYLES + 1]
	local look = s.to:Lerp(s.me, 0.42)
	if s.last then
		-- the finisher comes down from above: seen from low at the side
		return view(s.angle + s.side * 0.95, 2.4, back(s, 14), look + Vector3.new(0, 0.6, 0), 60, s.side * 0.07)
	end
	return view(s.angle + s.side * style[1], math.max(s.me.Y, 2) * 0.8 + style[2], back(s, style[3]), look, style[4], s.side * 0.025)
end

-- over the shoulder while a shot is drawn
function Views.ready(s: Scene): View
	return view(round(s.stand) + s.side * 0.2, s.stand.Y + 2.4, out(s.stand) + 7.5, s.stand:Lerp(s.to, 0.65), 64)
end

function Views.blaster(s: Scene): View
	return view(round(s.stand) + s.side * 0.3, s.stand.Y + 1.8, out(s.stand) + 6.5, s.stand:Lerp(s.to, 0.75), 62)
end

-- level with the cut, side on
function Views.disc(s: Scene): View
	return view(round(s.from) + s.side * 0.85, s.to.Y + 1.8, back(s, 14), s.to:Lerp(s.at, if s.t < s.delay then 0.5 else 0.25), 66, s.side * 0.05)
end

-- up from the floor as the bolt comes
function Views.zapper(s: Scene): View
	local hit = ramp(s.t, s.delay, s.delay + 0.5)
	return view(round(s.from) + s.side * mix(0.6, 0.85, hit), 2, back(s, 13), s.from:Lerp(s.to, 0.7):Lerp(middle(s), hit * 0.7), mix(62, 70, hit), s.side * 0.05)
end

-- down on the floor beside the teeth, drifting round with them
function Views.chompers(s: Scene): View
	return view(round(s.from) + s.side * (0.55 + 0.22 * s.t), math.clamp(s.to.Y, 1.6, 8) + 1, back(s, 9.5), s.to, 58)
end

-- behind the bundle, in close while the fuse burns, and back as it blows
function Views.dynamite(s: Scene): View
	local a = round(s.from)
	local close = ramp(s.t, s.delay * 0.3, s.delay * 0.62)
	local boom = ramp(s.t, s.delay * 0.86, s.delay + 0.12)
	local far = mix(mix(math.max(out(s.at) + 9, back(s, 11)), back(s, 9), close), back(s, 18), boom)
	return view(a + s.side * mix(mix(0.25, 0.6, close), 0.75, boom), mix(mix(5, 2.2, close), 4.5, boom), far,
		s.at:Lerp(s.to, 0.35):Lerp(middle(s), boom), mix(mix(70, 52, close), 80, boom))
end

-- tips up after the anvil, then drops with it
function Views.anvil(s: Scene): View
	local top = s.half.Y * 2
	local hit = ramp(s.t, s.delay, s.delay + 0.25)
	local look = upTo(s.at, top + 13):Lerp(Vector3.new(0, top * 0.75, 0), 0.35)
	return view(round(s.from) + s.side * mix(0.65, 1, ramp(s.t, 0, s.delay)), 2.4, back(s, mix(15, 13, hit)), look:Lerp(middle(s), hit), mix(76, 62, hit), s.side * 0.04 * (1 - hit))
end

-- rides beside the rocket, then breaks off to watch the blast
function Views.rocket(s: Scene): View
	local boom = ramp(s.t, s.delay * 0.92, s.delay + 0.3)
	local along = (s.to - s.from) * Vector3.new(1, 0, 1)
	local way = if along.Magnitude > 0.1 then along.Unit else -s.from.Unit
	-- off to the side, or the player and the smoke would be in the way
	local eye = s.at - way * 5 + Vector3.new(-way.Z, 0, way.X) * s.side * 6
	local a = round(s.from)
	-- the short way round from behind the rocket to the blast
	local chase = a + (round(eye) - a + math.pi) % (2 * math.pi) - math.pi
	return view(mix(chase, a + s.side * (0.6 + 0.15 * s.t), boom), mix(s.at.Y + 3.4, 4.5, boom), mix(math.max(out(eye), wide(s) + 7), back(s, 17), boom),
		s.at:Lerp(s.to, 0.6):Lerp(middle(s), boom), mix(84, 68, boom), s.side * 0.09 * (1 - boom))
end

-- drawn in, tilting, until it snaps shut
function Views.blackhole(s: Scene): View
	local pull = ramp(s.t, s.delay * 0.2, s.delay)
	local snap = ramp(s.t, s.delay + 0.12, s.delay + 0.35)
	return view(round(s.from) + s.side * (0.35 + 0.55 * s.t), mix(6, 3.4, pull), back(s, mix(mix(16, 10, pull), 15, snap)), s.to:Lerp(middle(s), 0.25 + 0.4 * snap),
		mix(mix(72, 56, pull), 76, snap), s.side * 0.16 * pull * (1 - snap))
end

-- up after the bomb, round the closing target, low under the fall, then far back for the cloud
function Views.nuke(s: Scene): View
	local d, a, top = s.delay, round(s.from), s.half.Y * 2
	local circle, under, boom = ramp(s.t, d * 0.14, d * 0.34), ramp(s.t, d * 0.48, d * 0.66), ramp(s.t, d * 0.97, d + 0.5)
	local swing = ramp(s.t, d * 0.14, d) * 1.75 + math.max(0, s.t - d) * 0.16
	local height = mix(mix(mix(3, 13, circle), 2, under), 3 + 5 * ramp(s.t, d + 0.2, d + 1.6), boom)
	local far = mix(mix(mix(out(s.from) + 7, back(s, 15), circle), back(s, 14), under), back(s, 26), boom)
	local up = upTo(s.at, top + mix(9, 16, circle))
	local look = up:Lerp(Vector3.new(0, top * 0.35, 0), circle):Lerp(up:Lerp(Vector3.new(0, top * 0.6, 0), 0.4), under)
	look = look:Lerp(Vector3.new(0, 6 + 5 * ramp(s.t, d, d + 1.2), 0), boom)
	return view(a + s.side * swing, height, far, look, mix(mix(mix(74, 64, circle), 80, under), 76, boom), s.side * 0.06 * under * (1 - boom))
end

CombatShot.Views = Views

-- keeps a view inside the room
function CombatShot.fit(v: View): View
	v.height = math.clamp(v.height, CombatShot.Lowest, CombatShot.Highest)
	v.far = math.clamp(v.far, 6, CombatShot.Furthest)
	return v
end

-- one step of a spring that never overshoots, whatever the frame rate: the new value and speed
function CombatShot.spring(value: number, speed: number, goal: number, rate: number, dt: number): (number, number)
	local off = value - goal
	local push = (speed + rate * off) * dt
	local fade = math.exp(-rate * dt)
	return goal + (off + push) * fade, (speed - rate * push) * fade
end

return CombatShot
