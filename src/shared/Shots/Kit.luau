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
	free: boolean?, -- there is no toy: it lands on the floor or a wall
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
} :: { [string]: { string } }

local WHITE = Color3.new(1, 1, 1)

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

-- fire turning into smoke; x runs from 0 to 1
local FIRE = {
	{ 0, Color3.fromRGB(255, 244, 190) }, { 0.12, Color3.fromRGB(255, 205, 70) }, { 0.28, Color3.fromRGB(255, 120, 36) },
	{ 0.45, Color3.fromRGB(190, 60, 50) }, { 0.62, Color3.fromRGB(96, 84, 112) }, { 1, Color3.fromRGB(70, 64, 92) },
}
function Kit.fire(x: number): (Color3, string)
	local color = FIRE[#FIRE][2]
	for i = 2, #FIRE do
		if x < FIRE[i][1] then
			local a, b = FIRE[i - 1], FIRE[i]
			color = (a[2] :: Color3):Lerp(b[2] :: Color3, (x - (a[1] :: number)) / ((b[1] :: number) - (a[1] :: number)))
			break
		end
	end
	return color, if x < 0.42 then "Neon" else "Plastic"
end

Kit.BlastTime = 1.3

-- a fireball of blocks that swells, cools to smoke, rises and shrinks away
function Kit.blast(put: Put, shot: Shot, t: number, at: Vector3, radius: number)
	if t < 0 or t > Kit.BlastTime then
		return
	end
	if t < 0.24 then
		local clear = if shot.calm then 0.75 else 0.1
		put("flash", "NeonBall", CFrame.new(at), Vector3.one * radius * (0.5 + 1.1 * Kit.out(t / 0.24)), Color3.fromRGB(255, 226, 150), Kit.mix(clear, 1, t / 0.24))
	end
	local n = Kit.count(shot, 46)
	for i = 1, n do
		local late = Kit.rand(shot.seed, i) * 0.08
		local x = Kit.ramp(t, late, Kit.BlastTime * (0.7 + 0.3 * Kit.rand(shot.seed, i + 50)))
		if x > 0 and x < 1 then
			local far = radius * (0.3 + 0.75 * Kit.rand(shot.seed, i + 20))
			local spot = at + Kit.direction(i, n) * far * Kit.out(math.min(1, x * 1.9)) + Vector3.new(0, radius * 0.55 * x * x, 0)
			local size = radius * (0.17 + 0.17 * Kit.rand(shot.seed, i + 30)) * math.min(1, x * 9) * (1 - Kit.ramp(x, 0.35, 1) ^ 1.5)
			local color, look = Kit.fire(math.clamp(x + (Kit.rand(shot.seed, i + 60) - 0.5) * 0.3, 0, 1)) -- some cool sooner
			put("fire" .. i, look, CFrame.new(spot) * Kit.tumble(shot.seed, i, t), Vector3.one * math.max(size, 0.05), color, if look == "Neon" then 0 else 0.1)
		end
	end
	-- dust racing out along the pad
	if at.Y - shot.floor < radius * 1.3 then
		local ring = Kit.count(shot, 14)
		for i = 1, ring do
			local x = Kit.ramp(t, 0.03, 0.75)
			if x > 0 and x < 1 then
				local a = i / ring * math.pi * 2 + shot.seed
				local size = radius * 0.2 * (1 - x)
				local spot = Vector3.new(at.X, shot.floor + size / 2, at.Z) + Vector3.new(math.cos(a), 0, math.sin(a)) * radius * 1.9 * Kit.out(x)
				put("dust" .. i, "Plastic", CFrame.new(spot) * CFrame.Angles(0, a * 3, 0), Vector3.one * math.max(size, 0.05), Color3.fromRGB(214, 200, 230), 0.25)
			end
		end
	end
end

function Kit.blastCues(cues: { Cue }, at: number, position: Vector3, scale: number, sound: string?)
	table.insert(cues, { at = at, kind = "effect", name = "explosion", position = position, scale = scale })
	table.insert(cues, { at = at, kind = "light", position = position, color = Color3.fromRGB(255, 160, 60), range = 26 * scale, bright = 5, life = 0.5 })
	table.insert(cues, { at = at, kind = "sound", name = sound or "boom" })
end

-- draws the parts of a held model (Models/Tools) as one thing that flies. `only` keeps the parts
-- in that group; `middle` is the point of the model that ends up at `cframe`.
function Kit.model(put: Put, id: string, parts: { any }, only: string?, middle: Vector3, cframe: CFrame, scale: number)
	for i, part in parts do
		if not only or part.group == only then
			local rot = part.rot or { 0, 0, 0 }
			local look = (if part[4] == "Neon" then "Neon" elseif part[4] == "Metal" then "Metal" else "")
				.. (if part[5] == "Ball" then "Ball" elseif part[5] == "Cylinder" then "Tube" else "")
			look = if look == "" then "Plastic" elseif look == "MetalBall" then "Ball" else look
			put(id .. i, look, cframe
				* CFrame.new((Vector3.new(part[2][1], part[2][2], part[2][3]) - middle) * scale)
				* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3])),
				Vector3.new(part[1][1], part[1][2], part[1][3]) * scale, Color3.fromRGB(part[3][1], part[3][2], part[3][3]))
		end
	end
end

return Kit
