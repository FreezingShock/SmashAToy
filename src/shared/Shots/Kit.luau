--!strict
-- What the weapon shots in this folder are drawn with. A shot is pure math: given the seconds since
-- it left the hand, it says where every piece is. client/Shots.luau plays it with real parts and
-- tools/weapons films it, so the preview and the game cannot differ.
--
-- A shot module has:
--   length(shot)          seconds until everything is gone
--   frame(shot, t, put)   draws one moment; a piece not put this frame is hidden
--   at(shot, t)           optional: where the flying thing is, for the camera (CombatShot)
--   follows(shot, t)     optional: true while `from` should keep up with the hand
--   cues(shot)            particles, sounds, lights and shakes, each at a time (see Cue)

local Tiers = require(script.Parent.Parent.Tiers)
local ToolKit = require(script.Parent.Parent.Models.ToolKit) :: any
local ToolModels = require(script.Parent.Parent.Models.ToolModels) :: any

local Kit = {}

export type Bit = { at: Vector3, color: Color3 }

export type Shot = {
	from: Vector3, -- the muzzle, or the hand that throws
	to: Vector3, -- the point on the toy that gets hit
	delay: number, -- seconds from launch to the break
	center: Vector3, -- the middle of the toy
	half: Vector3, -- half the toy's size
	floor: number, -- height of the pad
	bits: { Bit }, -- some of the toy's blocks, nearest the hit first
	seed: number,
	detail: number, -- 0 to 1: how many pieces, fewer on phones
	tier: number?, -- the weapon's stage, 0 to 5
	free: boolean?, -- there is no toy: it lands on the floor or a wall
	pale: boolean?, -- CRYSTAL in the pale colors only the nuke's blast has
	calm: boolean, -- Reduce flashing is on: no flicker and nothing bright and big
}

export type Put = (id: string, look: string, cframe: CFrame, size: Vector3, color: Color3, transparency: number?) -> ()

-- at: seconds after the launch. Fields used by each kind:
--   effect   name, position, color, scale, amount       (Particles.play)
--   follow   name, id (a piece put by `frame`), life    (Particles.attach)
--   sound    name (Shared/Sounds.luau), pitch, step (which note of a row, for sounds marked `once`)
--   light    position, color, range, bright, life
--   shake    amount; the break itself already shakes the screen (Tools.shake)
export type Cue = { at: number, kind: string, [string]: any }

-- look -> material, shape
Kit.Looks = {
	Plastic = { "SmoothPlastic", "Block" },
	Metal = { "Metal", "Block" },
	Neon = { "Neon", "Block" },
	Ball = { "SmoothPlastic", "Ball" },
	NeonBall = { "Neon", "Ball" },
	Tube = { "SmoothPlastic", "Cylinder" }, -- its length is along X
	NeonTube = { "Neon", "Cylinder" },
	MetalTube = { "Metal", "Cylinder" },
	MetalBall = { "Metal", "Ball" },
} :: { [string]: { string } }

-- Pictures (ParticleIds) that shine: smooth where blocks are not. `way` is how one lies:
--   face    always toward the camera; size.X by size.Y
--   flat    in the plane of its CFrame, seen from both sides; size.X by size.Z
--   along   a streak down its CFrame's Z that turns its side to the camera; size.X wide, size.Z long
-- `over` ones are drawn in front of what stands near them, so the floor does not cut a big flash off.
-- `shine` 1 adds light to what is behind it, 0 covers it. They cost more to fill than a block when
-- they are big on screen, so a shot has at most Kit.MostSheets of them.
Kit.Sheets = {
	Glow = { sprite = "glow", way = "face", shine = 1 },
	Halo = { sprite = "ring", way = "face", shine = 1 },
	Spark = { sprite = "star", way = "face", shine = 1 },
	Smoke = { sprite = "puff", way = "face", shine = 0.1 },
	Flash = { sprite = "glow", way = "face", shine = 1, over = true },
	Wave = { sprite = "ring", way = "face", shine = 1, over = true },
	Flare = { sprite = "star", way = "face", shine = 1, over = true },
	Ring = { sprite = "ring", way = "flat", shine = 1 },
	Pool = { sprite = "glow", way = "flat", shine = 1 },
	Ray = { sprite = "glow", way = "along", shine = 1 },
} :: { [string]: { sprite: string, way: string, shine: number, over: boolean? } }
Kit.MostSheets = 34

local WHITE = Color3.new(1, 1, 1)
Kit.WHITE = WHITE

function Kit.rand(seed: number, i: number): number
	return (math.sin(seed * 12.9898 + i * 78.233) * 43758.5453) % 1
end

-- 0 before a, 1 after b
function Kit.ramp(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end

function Kit.out(x: number): number
	return 1 - (1 - x) ^ 3
end

function Kit.mix(a: number, b: number, x: number): number
	return a + (b - a) * x
end

-- how many of `n` pieces to draw
function Kit.count(shot: Shot, n: number): number
	return math.max(1, math.floor(n * shot.detail + 0.5))
end

-- a throw that takes `time` to get from a to b
function Kit.arc(a: Vector3, b: Vector3, time: number, gravity: number, t: number): Vector3
	local up = (b.Y - a.Y) / time + gravity * time / 2
	local x = t / time
	return Vector3.new(Kit.mix(a.X, b.X, x), a.Y + up * t - gravity * t * t / 2, Kit.mix(a.Z, b.Z, x))
end

-- the direction from a to b, even when they are the same point
function Kit.toward(a: Vector3, b: Vector3): Vector3
	local d = b - a
	return if d.Magnitude > 1e-3 then d.Unit else -Vector3.zAxis
end

-- looking from a to b; copes with straight up and down
function Kit.aim(a: Vector3, b: Vector3): CFrame
	local d = b - a
	if d.Magnitude < 1e-3 then
		return CFrame.new(a)
	end
	if math.abs(d.Unit.Y) > 0.999 then
		return CFrame.new(a) * CFrame.Angles(if d.Y > 0 then math.pi / 2 else -math.pi / 2, 0, 0)
	end
	return CFrame.lookAt(a, b)
end

-- a stick from a to b
function Kit.stick(put: Put, id: string, look: string, a: Vector3, b: Vector3, thick: number, color: Color3, clear: number?)
	put(id, look, Kit.aim((a + b) / 2, b), Vector3.new(thick, thick, (b - a).Magnitude + thick * 0.5), color, clear)
end

-- a jagged line, thinner at the end, with a wide soft glow round a white core
function Kit.bolt(put: Put, id: string, a: Vector3, b: Vector3, pieces: number, bend: number, seed: number, thick: number, color: Color3, clear: number)
	local last = a
	for i = 1, pieces do
		local x = i / pieces
		local point = a:Lerp(b, x)
		if i < pieces then
			point += (Vector3.new(Kit.rand(seed, i), Kit.rand(seed, i + 40), Kit.rand(seed, i + 80)) - Vector3.one * 0.5) * (2 * bend)
		end
		local w = thick * (1 - x * 0.4)
		Kit.stick(put, id .. "g" .. i, "Neon", last, point, w, color, 1 - (1 - clear) * 0.45)
		Kit.stick(put, id .. "c" .. i, "Neon", last, point, w * 0.38, WHITE, clear)
		last = point
	end
end

-- directions spread evenly over a ball
function Kit.direction(i: number, n: number): Vector3
	local y = 1 - (i - 0.5) / n * 2
	local r = math.sqrt(math.max(0, 1 - y * y))
	local a = i * 2.39996
	return Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
end

function Kit.tumble(seed: number, i: number, t: number): CFrame
	return CFrame.Angles(Kit.rand(seed, i) * 6 + t * (Kit.rand(seed, i + 7) * 8 - 4), Kit.rand(seed, i + 3) * 6, t * (Kit.rand(seed, i + 11) * 8 - 4))
end

-- one picture; see Kit.Sheets
function Kit.sheet(put: Put, id: string, look: string, at: Vector3, wide: number, color: Color3, clear: number)
	if clear < 0.99 and wide > 0.05 then
		put(id, look, CFrame.new(at), Vector3.new(wide, wide, wide), color, math.max(clear, 0))
	end
end

-- a ring or a pool of light lying in a plane (Y is its normal)
function Kit.flat(put: Put, id: string, look: string, cframe: CFrame, wide: number, color: Color3, clear: number)
	if clear < 0.99 and wide > 0.05 then
		put(id, look, cframe, Vector3.new(wide, 0.05, wide), color, math.max(clear, 0))
	end
end

-- a streak of light from a to b
function Kit.ray(put: Put, id: string, a: Vector3, b: Vector3, wide: number, color: Color3, clear: number)
	local long = (b - a).Magnitude
	if clear < 0.99 and long > 0.05 and wide > 0.01 then
		put(id, "Ray", Kit.aim((a + b) / 2, b), Vector3.new(wide, wide, long), color, math.max(clear, 0))
	end
end

-- the light of a big flash: with Reduce flashing on it is only ever a faint one
function Kit.calm(shot: Shot, clear: number): number
	return if shot.calm then math.max(clear, 0.8) else clear
end

local rgb = Color3.fromRGB
-- A new weapon plays every effect in full, in its own colors halfway to BASIC's grey (as WeaponGlow does for
-- the held ones). What has little color to lose, white light and black smoke, stays as it is.
local GREY = Color3.fromRGB(table.unpack(Tiers.get(0).main))
function Kit.grey(color: Color3): Color3
	local most, least = math.max(color.R, color.G, color.B), math.min(color.R, color.G, color.B)
	return color:Lerp(GREY, 0.5 * math.min(1, (most - least) * 2))
end
-- a list of colors for a shot's stage: greyed for a new weapon, bright from the first stage up
function Kit.faded(colors: { Color3 }): (shot: Shot) -> { Color3 }
	local grey = table.create(#colors)
	for i, color in colors do
		grey[i] = Kit.grey(color)
	end
	return function(shot: Shot)
		return if (shot.tier or 0) == 0 then grey else colors
	end
end

-- the colors a stage shoots in: main, second and hot. Stage 0 has the weapon's own, greyed.
local STAGES = {
	{ rgb(90, 214, 255), rgb(150, 170, 255), rgb(240, 252, 255) },
	{ rgb(124, 255, 91), rgb(255, 74, 206), rgb(240, 255, 214) },
	{ rgb(255, 206, 50), rgb(255, 120, 44), rgb(255, 250, 214) },
	{ rgb(255, 44, 180), rgb(0, 206, 255), rgb(255, 190, 236) },
	{ rgb(176, 104, 255), rgb(90, 236, 255), rgb(255, 214, 250) },
}
local PALE = { rgb(255, 130, 236), rgb(100, 236, 255), rgb(255, 244, 255) }
function Kit.tints(shot: Shot, main: Color3, second: Color3, hot: Color3): (Color3, Color3, Color3)
	local own = if shot.pale and shot.tier == 4 then PALE else STAGES[shot.tier or 0]
	if own then
		return own[1], own[2], own[3]
	end
	return Kit.grey(main), Kit.grey(second), Kit.grey(hot)
end

-- every color a stage's sparks may be
Kit.Rainbow = { rgb(255, 84, 110), rgb(255, 170, 50), rgb(255, 238, 90), rgb(110, 255, 140), rgb(80, 214, 255), rgb(170, 110, 255), rgb(255, 100, 220) }
local PRISM = {}
for i, color in ToolKit.Prism do
	PRISM[i] = rgb(color[1], color[2], color[3])
end
function Kit.pick(shot: Shot, i: number, main: Color3, second: Color3): Color3
	if (shot.tier or 0) >= 5 then
		return Kit.Rainbow[(i - 1) % #Kit.Rainbow + 1]
	end
	if shot.tier == 4 and not shot.pale then
		return PRISM[(i - 1) % #PRISM + 1]
	end
	return if i % 2 == 0 then second else main
end

-- Fire turning into smoke; x runs from 0 to 1. Each stage burns in its own colors.
local STEPS = { 0, 0.12, 0.28, 0.45, 0.62, 1 }
local FIRE = {
	[0] = { rgb(255, 244, 190), rgb(255, 205, 70), rgb(255, 120, 36), rgb(190, 60, 50), rgb(96, 84, 112), rgb(70, 64, 92) },
	{ rgb(255, 255, 255), rgb(255, 226, 150), rgb(255, 146, 60), rgb(70, 130, 230), rgb(92, 104, 140), rgb(66, 74, 104) },
	{ rgb(244, 255, 200), rgb(170, 255, 90), rgb(60, 220, 110), rgb(196, 50, 170), rgb(84, 56, 130), rgb(52, 40, 96) },
	{ rgb(255, 255, 224), rgb(255, 232, 90), rgb(255, 176, 30), rgb(206, 104, 30), rgb(132, 96, 84), rgb(96, 72, 80) },
	{ rgb(255, 214, 246), rgb(255, 70, 190), rgb(0, 196, 255), rgb(132, 56, 240), rgb(108, 66, 200), rgb(78, 50, 160) },
	{ rgb(255, 255, 255), rgb(130, 240, 255), rgb(190, 112, 255), rgb(255, 80, 200), rgb(84, 48, 150), rgb(44, 26, 92) },
}
for i, color in FIRE[0] do
	FIRE[0][i] = Kit.grey(color)
end
local PALE_FIRE = { rgb(255, 246, 255), rgb(255, 156, 238), rgb(112, 232, 255), rgb(156, 96, 246), rgb(140, 112, 200), rgb(104, 84, 164) }
function Kit.fire(x: number, tier: number?, pale: boolean?): (Color3, string)
	local ramp = if pale and tier == 4 then PALE_FIRE else FIRE[tier or 0]
	local color = ramp[#ramp]
	for i = 2, #STEPS do
		if x < STEPS[i] then
			color = ramp[i - 1]:Lerp(ramp[i], (x - STEPS[i - 1]) / (STEPS[i] - STEPS[i - 1]))
			break
		end
	end
	return color, if x < 0.54 then "Neon" else "Plastic"
end

Kit.BlastTime = 1.5

-- spikes of light thrown straight out of a middle, long at once and then gone. `turn` leans them.
function Kit.spikes(put: Put, shot: Shot, id: string, t: number, at: Vector3, radius: number, n: number, life: number, main: Color3, second: Color3, turn: CFrame?)
	if t <= 0 or t >= life then
		return
	end
	n = Kit.count(shot, n)
	for i = 1, n do
		local mine = life * (0.6 + 0.4 * Kit.rand(shot.seed, i + 400))
		local x = t / mine
		if x < 1 then
			local a = (i + 0.6 * Kit.rand(shot.seed, i + 410)) / n * math.pi * 2
			local way = Vector3.new(math.cos(a), if turn then 0 else Kit.rand(shot.seed, i + 420) * 1.3 - 0.25, math.sin(a)).Unit
			way = if turn then turn:VectorToWorldSpace(way) else way
			local far = radius * (1.7 + 1.5 * Kit.rand(shot.seed, i + 430))
			Kit.ray(put, id .. i, at + way * far * Kit.out(x) * 0.35, at + way * far * Kit.out(math.min(1, x * 1.6)), radius * 0.42 * (1 - x), Kit.pick(shot, i, main, second), 0.05 + 0.6 * x)
		end
	end
end

-- waves of light racing out: one stands up and faces the camera, the others run along the pad
function Kit.shock(put: Put, shot: Shot, id: string, t: number, at: Vector3, radius: number, life: number, main: Color3, second: Color3)
	local x = Kit.ramp(t, 0, life)
	if t >= 0 and x < 1 then
		Kit.sheet(put, id .. "up", "Wave", at, radius * (0.6 + 3.2 * Kit.out(x)), main, 0.1 + 0.9 * x)
		local floor = CFrame.new(at.X, shot.floor + 0.25, at.Z)
		Kit.flat(put, id .. "low", "Ring", floor, radius * (0.8 + 4.6 * Kit.out(x)), main, x ^ 1.5)
		Kit.flat(put, id .. "pool", "Pool", floor, radius * (2.4 + 2 * x), second, Kit.calm(shot, 0.35 + 0.65 * x))
	end
	local y = Kit.ramp(t, life * 0.22, life * 1.3)
	if y > 0 and y < 1 then
		Kit.flat(put, id .. "low2", "Ring", CFrame.new(at.X, shot.floor + 0.35, at.Z), radius * (0.6 + 3.4 * Kit.out(y)), second, 0.15 + 0.85 * y)
	end
end

-- lumps thrown out on arcs, each pulling a streak of light behind it
function Kit.debris(put: Put, shot: Shot, id: string, t: number, at: Vector3, radius: number, n: number, life: number, main: Color3, second: Color3)
	n = Kit.count(shot, n)
	for i = 1, n do
		local mine = life * (0.65 + 0.35 * Kit.rand(shot.seed, i + 140))
		if t > 0 and t < mine then
			local a = i / n * math.pi * 2 + Kit.rand(shot.seed, i + 150) * 0.9
			local out = radius * (2 + 1.7 * Kit.rand(shot.seed, i + 160))
			local up = radius * (3 + 2.2 * Kit.rand(shot.seed, i + 170))
			local function where(s: number): Vector3
				local y = at.Y + up * s - radius * 4.6 * s * s
				return Vector3.new(at.X + math.cos(a) * out * s, math.max(y, shot.floor + 0.3), at.Z + math.sin(a) * out * s)
			end
			local x = t / mine
			local spot, color = where(t), Kit.pick(shot, i, main, second)
			local size = radius * 0.11 * (0.7 + 0.6 * Kit.rand(shot.seed, i + 180)) * (1 - x ^ 3)
			put(id .. i, "Neon", CFrame.new(spot) * Kit.tumble(shot.seed, i, t * 2), Vector3.one * math.max(size, 0.05), color)
			Kit.ray(put, id .. "t" .. i, where(math.max(0, t - 0.13)), spot, radius * 0.24 * (1 - x), color, 0.1 + 0.7 * x)
		end
	end
end

-- A fireball: a white flash with a star in it, blocks of fire that swell, cool and roll up into smoke,
-- smaller bangs inside it, waves of light, and burning lumps thrown over the pad.
function Kit.blast(put: Put, shot: Shot, t: number, at: Vector3, radius: number)
	if t < 0 or t > Kit.BlastTime then
		return
	end
	local tier = shot.tier or 0
	local main, second, hot = Kit.tints(shot, rgb(255, 176, 56), rgb(255, 96, 40), rgb(255, 246, 206))
	if t < 0.3 then
		local x = t / 0.3
		Kit.sheet(put, "flash", "Flash", at, radius * (1.8 + 2.8 * Kit.out(x)), second, Kit.calm(shot, 0.1 + 0.9 * x))
		Kit.sheet(put, "star", "Flare", at, radius * (1.6 + 2.8 * Kit.out(x)), hot, Kit.calm(shot, 0.1 + 0.9 * x))
		put("heart", "NeonBall", CFrame.new(at), Vector3.one * radius * (0.35 + 0.5 * Kit.out(x)), hot, Kit.mix(if shot.calm then 0.75 else 0, 1, x * x))
	end
	-- light that hangs in the fire until it has cooled
	Kit.sheet(put, "warm", "Glow", at + Vector3.new(0, radius * 0.3 * t, 0), radius * 3.4, second, Kit.calm(shot, 0.35 + 0.65 * Kit.ramp(t, 0.1, 0.95)))
	Kit.shock(put, shot, "shock", t, at, radius, 0.5, main, second)
	Kit.spikes(put, shot, "spike", t, at, radius, 9, 0.3, main, second)
	-- the pad glows where it went off, until the smoke has gone
	if t > 0.5 then
		local x = Kit.ramp(t, 0.5, Kit.BlastTime)
		Kit.flat(put, "scorch", "Pool", CFrame.new(at.X, shot.floor + 0.22, at.Z), radius * 2.6, second, Kit.calm(shot, 0.35 + 0.65 * x))
		Kit.flat(put, "scorchring", "Ring", CFrame.new(at.X, shot.floor + 0.24, at.Z), radius * (1.9 + 0.5 * x), main, 0.4 + 0.6 * x)
	end
	local n = Kit.count(shot, 40)
	for i = 1, n do
		local late = Kit.rand(shot.seed, i) * 0.08
		local x = Kit.ramp(t, late, Kit.BlastTime * (0.66 + 0.34 * Kit.rand(shot.seed, i + 50)))
		if x > 0 and x < 1 then
			local far = radius * (0.25 + 0.75 * Kit.rand(shot.seed, i + 20))
			-- it rolls: the outside curls over as it rises
			local way = Kit.direction(i, n)
			local spot = at + way * far * Kit.out(math.min(1, x * 1.9)) + Vector3.new(0, radius * (0.8 * x * x + 0.18 * math.sin(x * 5 + i)), 0)
			local size = radius * (0.2 + 0.2 * Kit.rand(shot.seed, i + 30)) * math.min(1, x * 9) * (1 - Kit.ramp(x, 0.35, 1) ^ 1.5)
			local color, look = Kit.fire(math.clamp(x * 1.05 + (Kit.rand(shot.seed, i + 60) - 0.5) * 0.3, 0, 1), tier) -- some cool sooner
			put("fire" .. i, look, CFrame.new(spot) * Kit.tumble(shot.seed, i, t), Vector3.one * math.max(size, 0.05), color, if look == "Neon" then 0 else 0.1)
		end
	end
	-- smaller bangs inside the big one
	for i = 1, 3 do
		local x = Kit.ramp(t, 0.08 + i * 0.1, 0.36 + i * 0.1)
		if x > 0 and x < 1 then
			local spot = at + (Vector3.new(Kit.rand(shot.seed, i + 200), Kit.rand(shot.seed, i + 210), Kit.rand(shot.seed, i + 220)) - Vector3.one * 0.4) * radius * 1.5
			Kit.sheet(put, "pop" .. i, "Flash", spot, radius * (1 + 1.4 * Kit.out(x)), main, Kit.calm(shot, x * x))
			Kit.sheet(put, "popring" .. i, "Wave", spot, radius * (0.4 + 1.5 * Kit.out(x)), hot, 0.2 + 0.8 * x)
		end
	end
	Kit.debris(put, shot, "lump", t, at, radius, 8, 1.1, main, second)
	-- smoke that stays a moment longer
	for i = 1, Kit.count(shot, 5) do
		local x = Kit.ramp(t, 0.18 + i * 0.03, Kit.BlastTime)
		if x > 0 and x < 1 then
			local a = i * 2.39996
			local spot = at + Vector3.new(math.cos(a) * radius * 0.6, radius * (0.2 + 1.1 * x), math.sin(a) * radius * 0.6)
			local color = Kit.fire(0.62 + 0.38 * x, tier)
			Kit.sheet(put, "smoke_" .. i, "Smoke", spot, radius * (0.9 + 1.2 * Kit.out(x)), color, 0.35 + 0.65 * x)
		end
	end
	-- dust racing out along the pad
	if at.Y - shot.floor < radius * 1.3 then
		local ring = Kit.count(shot, 10)
		local x = Kit.ramp(t, 0.03, 0.75)
		if x > 0 and x < 1 then
			for i = 1, ring do
				local a = i / ring * math.pi * 2 + shot.seed
				local size = radius * 0.2 * (1 - x)
				local spot = Vector3.new(at.X, shot.floor + size / 2, at.Z) + Vector3.new(math.cos(a), 0, math.sin(a)) * radius * 1.9 * Kit.out(x)
				put("dust" .. i, "Plastic", CFrame.new(spot) * CFrame.Angles(0, a * 3, 0), Vector3.one * math.max(size, 0.05), rgb(214, 200, 230), 0.25)
			end
		end
	end
end

function Kit.blastCues(shot: Shot, cues: { Cue }, at: number, position: Vector3, scale: number, sound: string?)
	local main, second = Kit.tints(shot, rgb(255, 176, 56), rgb(255, 96, 40), WHITE)
	table.insert(cues, { at = at, kind = "effect", name = "explosion", position = position, scale = scale, color = main, accent = second })
	table.insert(cues, { at = at + 0.05, kind = "effect", name = "embers", position = position, scale = scale, color = main, accent = second })
	table.insert(cues, { at = at, kind = "light", position = position, color = main, range = 30 * scale, bright = 6, life = 0.6 })
	table.insert(cues, { at = at, kind = "sound", name = sound or "boom" })
end

-- every effect in `cues` that names no color of its own gets the shot's
function Kit.color(cues: { Cue }, main: Color3, accent: Color3): { Cue }
	for _, cue in cues do
		if cue.kind == "effect" or cue.kind == "follow" then
			cue.color, cue.accent = cue.color or main, cue.accent or accent
		end
	end
	return cues
end

-- the held model of a weapon, as it looks at this shot's stage
function Kit.parts(id: string, shot: Shot): { any }
	return ToolModels.dressed(id, shot.tier or 0)
end

-- draws the parts of a held model (Models/Tools) as one thing that flies. `only` keeps the parts
-- in that group; `middle` is the point of the model that ends up at `cframe`. What leaves the hand has to be
-- what was in it: scale 1 as it goes, and any growing comes after (tests/shots compares them).
function Kit.model(put: Put, id: string, parts: { any }, only: string?, middle: Vector3, cframe: CFrame, scale: number)
	for i, part in parts do
		if not only or part.group == only then
			local rot = part.rot or { 0, 0, 0 }
			local look = (if part[4] == "Neon" then "Neon" elseif part[4] == "Metal" then "Metal" else "")
				.. (if part[5] == "Ball" then "Ball" elseif part[5] == "Cylinder" then "Tube" else "")
			look = if look == "" then "Plastic" else look
			put(id .. i, look, cframe
				* CFrame.new((Vector3.new(part[2][1], part[2][2], part[2][3]) - middle) * scale)
				* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3])),
				Vector3.new(part[1][1], part[1][2], part[1][3]) * scale, Color3.fromRGB(part[3][1], part[3][2], part[3][3]), part.clear)
		end
	end
end

return Kit
