-- The reveal, inside the claw machine: the prize falls down the shaft into the prize chamber,
-- lands on a turntable in the dark, the lights climb the rarity ladder, everything goes black for a
-- beat, then it all goes off and the toy turns in front of its rarity's rays.
--
-- The chamber is built on this client only, far under the map, the first time it is needed.
-- The words and cards are in RevealCards, the lighting in RevealLight, the particles in Particles.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Effects = require(Shared:WaitForChild("Effects"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))
local ClawThemes = require(Shared:WaitForChild("Models"):WaitForChild("ClawThemes"))

local ClawHud = require(script.Parent.ClawHud)
local Fx = require(script.Parent.Fx)
local LineClaw = require(script.Parent.LineClaw)
local Motion = require(script.Parent.Motion)
local Particles = require(script.Parent.Particles)
local RevealCards = require(script.Parent.RevealCards)
local RevealLight = require(script.Parent.RevealLight)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local ToyModel = require(script.Parent.ToyModel)
local C = Theme.Colors

local K = Config.Claw
local Reveal = {}

local HOME = CFrame.new(K.ChamberAt[1], K.ChamberAt[2], K.ChamberAt[3])
-- a sound for each rarity, as with its effect; one beyond Divine has Divine's
local SOUNDS = { "reveal_1", "reveal_2", "reveal_3", "reveal_show", "reveal_5", "reveal_6", "reveal_7" }
local STAND = 1.15 -- top of the turntable
local HOVER = 0.75 -- how far the toy floats above it
local MIDDLE = STAND + HOVER + K.RevealSize / 2
local TUBE = 4.6 -- half the width of the shaft
local TUBE_LOW, TUBE_HIGH = 15, 66
local BACK = -13 -- the wall behind the toy
local RAYS, BEAMS = 14, 9 -- wide rays, and the thin ones turning against them
local TICKS = 16 -- lights running round the halo
local CUBES = 12 -- blocks circling the turntable
local LADDER = 9.6 -- how far out the two rarity ladders stand
local EYE = Vector3.new(0, MIDDLE + 1.7, 14.4)
local LOOK = Vector3.new(0, MIDDLE + 0.35, 0)
local FOV = 45

type Turner = { part: BasePart, offset: CFrame }

local room: any = nil
local now_: any = nil -- the reveal being shown

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

-- building -----------------------------------------------------------------------------

local function part(name: string, size: Vector3, at: CFrame, color: Color3, extra: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Size, p.CFrame, p.Color = size, HOME * at, color
	for key, value in extra or {} do
		(p :: any)[key] = value
	end
	p.Parent = room.folder
	return p
end

local NEON = { Material = Enum.Material.Neon }
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's length runs along its own X

local function disc(
	name: string,
	y: number,
	height: number,
	width: number,
	color: Color3,
	extra: { [string]: any }?
): Part
	local p = part(name, Vector3.new(height, width, width), CFrame.new(0, y, 0) * UPRIGHT, color, extra)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function lamp(at: Vector3, range: number): PointLight
	local holder = part("Lamp", Vector3.one, CFrame.new(at), C.text, { Transparency = 1 })
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Shadows = range, 0, false
	light.Parent = holder
	return light
end

local function build()
	room = {
		folder = Instance.new("Folder"),
		body = {},
		trim = {},
		glow = {},
		rungs = {},
		rays = {},
		beams = {},
		ticks = {},
		cubes = {},
		ladder = {},
		gears = {},
	}
	room.folder.Name = "PrizeChamber"
	local dark, deep = Theme.hex("1B1538"), Theme.hex("0F0B22")

	part("Ground", Vector3.new(100, 1, 60), CFrame.new(0, -0.5, 4), deep, { Reflectance = 0.08 })
	part("BackWall", Vector3.new(100, 46, 1), CFrame.new(0, 20, BACK - 1), dark)
	-- riveted panels and light strips, like the inside of the cabinet
	for i = -3, 3 do
		if i ~= 0 then
			local x = i * 9.5
			table.insert(room.body, part("Column", Vector3.new(1.6, 40, 1.4), CFrame.new(x, 19, BACK + 0.4), dark))
			table.insert(
				room.glow,
				part("Strip", Vector3.new(0.3, 40, 0.2), CFrame.new(x, 19, BACK + 1.2), C.blue, NEON)
			)
		end
	end
	table.insert(room.trim, part("Skirting", Vector3.new(100, 1, 0.6), CFrame.new(0, 0.5, BACK + 0.2), dark))

	-- gears turning at the sides
	for i, spec in { { -14.6, 9.4, 3.1, 1 }, { -18.9, 4.6, 2.5, -1 }, { 14.6, 9.4, 3.1, -1 }, { 18.9, 4.6, 2.5, 1 } } do
		local x, y, radius, way = spec[1], spec[2], spec[3], spec[4]
		local gear = { at = CFrame.new(x, y, BACK + 2.2), way = way / radius * 1.4, parts = {} :: { Turner } }
		local function tooth(
			name: string,
			size: Vector3,
			offset: CFrame,
			color: Color3,
			group: { BasePart },
			extra: { [string]: any }?
		)
			local p = part(name, size, gear.at * offset, color, extra)
			table.insert(gear.parts, { part = p, offset = offset })
			table.insert(group, p)
			return p
		end
		local flat = CFrame.Angles(0, math.pi / 2, 0)
		tooth(
			"Gear",
			Vector3.new(0.7, radius * 1.7, radius * 1.7),
			flat,
			C.edge,
			if i % 2 == 1 then room.trim else room.body
		).Shape =
			Enum.PartType.Cylinder
		tooth("GearHub", Vector3.new(0.9, radius * 0.6, radius * 0.6), flat, C.blue, room.glow, NEON).Shape =
			Enum.PartType.Cylinder
		for t = 1, 8 do
			local turn = CFrame.Angles(0, 0, t / 8 * math.pi * 2)
			tooth(
				"Tooth",
				Vector3.new(radius * 0.42, radius * 0.42, 0.7),
				turn * CFrame.new(radius * 0.95, 0, 0),
				C.edge,
				if i % 2 == 1 then room.trim else room.body
			)
		end
		table.insert(room.gears, gear)
	end

	-- rays behind the toy, and a dark plate so the toy always stands out from them
	room.sun = CFrame.new(0, MIDDLE - 0.6, BACK + 1.8)
	for i = 1, RAYS do
		local ray = part("Ray", Vector3.new(2.5, 26, 0.1), room.sun, C.text, NEON)
		ray.Transparency = 1
		table.insert(room.rays, ray)
	end
	for _ = 1, BEAMS do
		local beam = part("Beam", Vector3.new(0.5, 30, 0.08), room.sun, C.text, NEON)
		beam.Transparency = 1
		table.insert(room.beams, beam)
	end
	local function plate(name: string, width: number, forward: number, color: Color3, extra: { [string]: any }?): Part
		local p = part(
			name,
			Vector3.new(0.12, width, width),
			room.sun * CFrame.new(0, 0, forward) * CFrame.Angles(0, math.pi / 2, 0),
			color,
			extra
		)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	room.halo = plate("Halo", 14.6, 0.2, C.text, NEON)
	room.plate = plate("Plate", 13.6, 0.35, deep)

	for i = 1, TICKS do
		table.insert(
			room.ticks,
			part(
				"Tick",
				Vector3.new(if i % 4 == 0 then 0.8 else 0.4, if i % 4 == 0 then 0.8 else 0.4, 0.3),
				room.sun,
				C.text,
				NEON
			)
		)
	end
	-- one lamp for each rarity up both sides, lit in turn on the way to the toy's
	for step, rarity in Rarity.Order do
		room.ladder[step] = { color = rgb(Rarity.Info[rarity].trim), lamps = {} }
		for _, side in { -1, 1 } do
			local at = CFrame.new(side * LADDER, 1.6 + step * 1.75, BACK + 2.4)
			part("LampFrame", Vector3.new(2.6, 1.4, 0.5), at * CFrame.new(0, 0, -0.2), deep)
			table.insert(room.ladder[step].lamps, part("LadderLamp", Vector3.new(2.1, 0.9, 0.5), at, dark, NEON))
		end
	end

	-- turntable
	table.insert(room.body, disc("TableBase", 0.45, 0.9, 9, dark))
	table.insert(room.trim, disc("TableRim", 0.8, 0.3, 9.4, dark))
	room.ring = disc("TableRing", 0.98, 0.1, 8.4, C.text, NEON)
	disc("TableTop", 1.05, 0.14, 7.4, deep)
	for i = 1, CUBES do
		local size = 0.22 + i % 3 * 0.1
		table.insert(room.cubes, part("Cube", Vector3.one * size, CFrame.new(0, -4, 0), C.text, NEON))
	end
	-- the particles of the climb and the show hang on this, at the toy's middle
	room.heart = part("Heart", Vector3.new(4, 4, 4), CFrame.new(0, MIDDLE, 0), C.text, { Transparency = 1 })
	-- a wave that runs out over the floor when things land
	room.wave = disc("Wave", 0.06, 0.06, 1, C.text, NEON)
	room.wave.Transparency = 1

	-- the shaft above: square like the hole it continues
	local tall = TUBE_HIGH - TUBE_LOW
	local middle = (TUBE_HIGH + TUBE_LOW) / 2
	for _, s in { -1, 1 } do
		table.insert(
			room.body,
			part("ShaftWall", Vector3.new(0.6, tall, TUBE * 2 + 1.2), CFrame.new(s * (TUBE + 0.3), middle, 0), dark)
		)
		table.insert(
			room.body,
			part("ShaftWall", Vector3.new(TUBE * 2, tall, 0.6), CFrame.new(0, middle, s * (TUBE + 0.3)), dark)
		)
		for y = TUBE_LOW, TUBE_HIGH - 4, 5 do
			table.insert(
				room.rungs,
				part("Rung", Vector3.new(0.4, 0.5, TUBE * 2), CFrame.new(s * (TUBE - 0.1), y, 0), C.text, NEON)
			)
			table.insert(
				room.rungs,
				part("Rung", Vector3.new(TUBE * 2, 0.5, 0.4), CFrame.new(0, y, s * (TUBE - 0.1)), C.text, NEON)
			)
		end
	end

	room.key = lamp(Vector3.new(-7, 13, 13), 46)
	room.fill = lamp(Vector3.new(9, 6, 12), 40)
	room.back = lamp(Vector3.new(0, 9, -6), 34)

	room.folder.Parent = Workspace
end

local function lights(key: number, fill: number, back: number, color: Color3)
	room.key.Brightness, room.fill.Brightness, room.back.Brightness = key, fill, back
	room.fill.Color, room.back.Color = color:Lerp(C.text, 0.55), color
end

-- lights the ladder up to `step`; `power` 1 is full, 0 dark
local function ladder(step: number, power: number)
	-- seven lamps; past Divine they all burn in the toy's own rarity
	local past = if step > #Rarity.Order then rgb(Rarity.Info[Rarity.All[step]].trim) else nil
	for i, rung in room.ladder do
		local color = (past or rung.color):Lerp(Theme.hex("0F0B22"), if i <= step then 1 - power else 0.86)
		for _, p in rung.lamps do
			p.Color = color
		end
	end
end

-- the running particles of the scene, one at a time
local function attach(s: any, name: string?)
	if s.trail then
		s.trail:stop()
		s.trail = nil
	end
	if name then
		s.trail = Particles.attach(name, room.heart, { color = s.color, accent = s.accent, tier = s.tier })
	end
end

local function dress(theme: any, color: Color3, accent: Color3)
	for _, role in { "body", "trim", "glow" } do
		for _, p in room[role] do
			p.Color = rgb(theme[role])
		end
	end
	-- the gears stay in the background
	for _, gear in room.gears do
		for _, item in gear.parts do
			item.part.Color = item.part.Color:Lerp(Theme.hex("0F0B22"), 0.45)
		end
	end
	for _, p in room.rungs do
		p.Color = color
	end
	for i, ray in room.rays do
		ray.Color = if i % 2 == 0 then color else accent
		ray.Transparency = 1
	end
	room.halo.Color, room.halo.Transparency = color, 1
	room.plate.Color = color:Lerp(Theme.hex("0F0B22"), 0.72)
	room.ring.Color = Theme.hex("3A3266")
	for _, group in { room.beams, room.ticks, room.cubes } do
		for i, p in group do
			p.Color = if i % 3 == 0 then color else accent
			p.Transparency = 1
		end
	end
	ladder(0, 1)
end

-- the toy and camera -------------------------------------------------------------------

-- `theme` is the machine's own. A toy shines, climbs and goes off in its own rarity, not the machine's, whose
-- pool holds all seven.
local function begin(color: Color3, theme: any, tier: number, prize: any)
	local own = theme
	if not prize.actor then
		local rarity = ToyModel.data(prize.id).rarity
		tier, color, own =
			table.find(Rarity.All, rarity) :: number,
			rgb(Rarity.Info[rarity].trim),
			ClawThemes[rarity] or ClawThemes.Divine
	end
	if not room then
		build()
	end
	if now_ then
		attach(now_, nil)
		now_.toy:destroy()
	end
	RevealLight.on()
	-- a trait shines in its own color beside the rarity's
	local special = if prize.actor then nil else Traits.color(prize.trait, prize.size)
	-- past Divine no machine has its color, so the second color is its own, paler
	local accent = prize.accent
		or (if special then rgb(special) elseif tier > #Rarity.Order then color:Lerp(C.text, 0.5) else rgb(own.glow))
	dress(theme, color, accent)
	-- `actor` puts something else than a toy in the show: it moves, hides in the dark and leaves as a toy does
	local toy: any
	if prize.actor then
		toy = prize.actor(room.folder, HOME * CFrame.new(0, 50, 0))
	else
		local g = ToyModel.data(prize.id).grid
		toy = ToyModel.new(
			room.folder,
			prize.id,
			K.RevealSize / math.max(g[1], g[2], g[3]),
			HOME * CFrame.new(0, 50, 0),
			prize.trait,
			prize.size,
			"glow"
		)
	end
	now_ = {
		color = color,
		accent = accent,
		theme = theme,
		tier = tier,
		toy = toy,
		faces = prize.actor ~= nil,
		pace = prize.pace or 1,
		y = 50,
		spin = 0,
		spinSpeed = 0,
		tumble = 0,
		lit = 0,
		rays = 0,
		orbit = 0,
		ring = 5.6,
		lift = 0,
		turn = 0,
		shake = 0,
		eye = Vector3.new(0, 58, 1.2),
		look = Vector3.new(0, 40, 0),
		fov = 82,
		whirl = 0.7,
		stage = "fall",
		done = false,
	}
	return now_
end

function Reveal.update(dt: number)
	local s = now_
	if not s then
		return
	end
	if s.stage == "show" and s.settled then
		if s.faces then
			-- somebody looks at you: they only turn a little from side to side
			s.spin += (math.sin(os.clock() * 0.9) * 0.4 - s.spin) * math.min(1, dt * 3)
		else
			-- slows while its face is to the front, hurries round the back
			s.spin += dt * (0.3 + 1.25 * (1 - math.cos(s.spin)) / 2)
		end
	else
		s.spin += s.spinSpeed * dt
	end
	s.orbit += dt * s.whirl * (if Settings.on("calm") then 0.3 else 1)
	s.turn += dt * (if Settings.on("calm") then 0.06 else 0.22)
	local bob = if s.stage == "show" then math.sin(os.clock() * 1.8) * 0.12 else 0
	local half = s.toy.height / 2
	local jitter = if s.stage == "charge"
		then Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * s.tremble
		else Vector3.zero
	-- shorter toys are lifted so every toy's middle sits in the middle of the view
	s.toy:move(
		HOME
			* CFrame.new(jitter + Vector3.new(0, s.y + half + bob, 0))
			* CFrame.Angles(s.tumble, s.spin, 0)
			* CFrame.new(0, -half, 0)
	)
	for i, ray in room.rays do
		local angle = CFrame.Angles(0, 0, s.turn + i / RAYS * math.pi * 2)
		ray.CFrame = HOME * room.sun * angle * CFrame.new(0, 13 * s.rays + 1, 0)
		ray.Transparency = 1 - 0.5 * s.rays
	end
	for i, beam in room.beams do
		beam.CFrame = HOME
			* room.sun
			* CFrame.Angles(0, 0, -s.turn * 1.7 + i / BEAMS * math.pi * 2)
			* CFrame.new(0, 14 * s.rays + 1, 0.05)
		beam.Transparency = 1 - 0.55 * s.rays
	end
	for i, tick in room.ticks do
		tick.CFrame = HOME
			* room.sun
			* CFrame.Angles(0, 0, -s.turn * 2.4 + i / TICKS * math.pi * 2)
			* CFrame.new(0, 7.75, 0.3)
	end
	for i, cube in room.cubes do
		local angle = s.orbit + i / CUBES * math.pi * 2
		local wave_ = math.sin(s.orbit * 1.7 + i * 2)
		-- they only rise behind the table, so none passes in front of the toy
		local behind = (1 + math.sin(angle)) / 2
		cube.CFrame = HOME
			* CFrame.Angles(0, angle, 0)
			* CFrame.new(s.ring + i % 2 * 0.5, 0.7 + (s.lift + 0.6) * behind + wave_ * 0.25, 0)
			* CFrame.Angles(angle * 2, angle, i)
	end
	for _, gear in room.gears do
		local turned = gear.at * CFrame.Angles(0, 0, s.turn * gear.way * 5)
		for _, item in gear.parts do
			item.part.CFrame = HOME * turned * item.offset
		end
	end
	if s.claw then
		-- it holds the toy by the top, wherever the toy is
		local head = HOME.Y + s.y + s.toy.height + 0.5 * s.claw.scale + s.hang
		LineClaw.pose(s.claw, HOME * CFrame.new(0, TUBE_HIGH, 0), head, s.prong)
	end
	s.shake *= math.exp(-7 * dt)
	local jolt = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * s.shake * Settings.get("shake")
	local camera = Workspace.CurrentCamera
	-- the camera breathes a little while the toy is on show
	local sway = if s.settled and not Settings.on("calm")
		then Vector3.new(math.sin(os.clock() * 0.5) * 0.55, math.sin(os.clock() * 0.37) * 0.2, 0)
		else Vector3.zero
	camera.CFrame = CFrame.lookAt(HOME * (s.eye + jolt + sway), HOME * (s.look + jolt * 0.6))
	camera.FieldOfView = s.fov
end

local function show(group: { BasePart }, clear: number)
	for _, p in group do
		p.Transparency = clear
	end
end

local function wave(color: Color3, width: number, seconds: number)
	if Settings.on("calm") then
		return
	end
	local w = room.wave
	w.Color, w.Size, w.Transparency = color, Vector3.new(0.06, 8, 8), 0.1
	TweenService:Create(
		w,
		TweenInfo.new(seconds, Enum.EasingStyle.Quad),
		{ Size = Vector3.new(0.06, width, width), Transparency = 1 }
	):Play()
end

-- `pace` in a prize plays the show that many times as fast (1 when it says nothing)
local function over(s: any, seconds: number, step: (number) -> ())
	Motion.over(seconds / s.pace, step)
end

-- scenes ---------------------------------------------------------------------------------

-- the prize drops through the shaft with the camera behind it, and lands in the dark
function Reveal.fall(color: Color3, theme: any, tier: number, prize: any)
	local s = begin(color, theme, tier, prize)
	color, tier = s.color, s.tier
	lights(0.5, 1.4, 0.6, color)
	s.spinSpeed = 3
	room.heart.CFrame = HOME * CFrame.new(0, s.y, 0)
	attach(s, "rush")
	local rung = 0
	over(s, 0.92, function(t)
		local fallen = Motion.lerp(t, t * t, 0.45)
		s.y = Motion.lerp(50, STAND, fallen)
		s.tumble = (1 - fallen) * 5
		room.heart.CFrame = HOME * CFrame.new(0, s.y, 0)
		-- the camera hangs back, then looks through the end of the shaft
		s.eye = Vector3.new(0, s.y + Motion.lerp(11, 12.5, t), 1.4)
		s.look = Vector3.new(0, s.y, 0)
		ClawHud.cover(color, 1 - t * 5)
		if math.floor(fallen * 9) ~= rung then
			rung = math.floor(fallen * 9)
			Fx.play("reveal_fall", 1 + rung * 0.2)
		end
	end)
	-- touchdown
	attach(s, nil)
	room.heart.CFrame = HOME * CFrame.new(0, MIDDLE, 0)
	Particles.play("land", (HOME * CFrame.new(0, STAND, 0)).Position, { color = color, accent = s.accent, tier = tier })
	Fx.play("reveal_land")
	wave(color, 34, 0.6)
	s.shake = 0.7
	s.tumble = 0
	s.spinSpeed = 0
	-- turn to face the front, whatever way it landed
	local spin = s.spin % (math.pi * 2)
	s.toy:paint(Theme.hex("08060F"))
	lights(0.05, 0.25, 0.9, color)
	local eye, look = s.eye, s.look
	over(s, 0.6, function(t)
		local f = Motion.smooth(t)
		s.spin = Motion.lerp(spin, math.pi * 2, Motion.out(t))
		s.y = STAND + math.abs(math.sin(t * math.pi * 2)) * 0.9 * (1 - t) ^ 1.6
		-- around, not through: out toward the front while coming down
		s.eye = Vector3.new(0, Motion.lerp(eye.Y, EYE.Y, Motion.out(t)), Motion.lerp(eye.Z, EYE.Z + 1.5, f))
		s.look = look:Lerp(LOOK, f)
		s.fov = Motion.lerp(82, FOV, f)
	end)
	s.spin = 0
	s.stage, s.tremble = "charge", 0.03
	attach(s, "charge")
	show(room.cubes, 0)
	show(room.ticks, 0.2)
	-- the lights climb the rarity ladder to this toy's step
	for step = 1, tier do
		local info = Rarity.Info[Rarity.All[step]]
		local rung = math.min(step, #Rarity.Order) -- the room has seven steps
		local tint = rgb(info.trim)
		local last = step == tier
		room.ring.Color = tint
		room.halo.Color, room.halo.Transparency = tint, 0.15
		s.toy:paint(tint:Lerp(Color3.new(0, 0, 0), 0.86))
		lights(0.05, 0.6 + rung * 0.12, 1.2 + rung * 0.3, tint)
		for _, p in room.ticks do
			p.Color = tint
		end
		ladder(step, 1)
		for _, p in room.ladder[rung].lamps do
			Particles.play("rung", p.Position, { color = tint, tier = rung })
		end
		wave(tint, 18 + rung * 4, 0.4)
		-- the blocks close in and rise as it goes up
		s.whirl = 0.9 + rung * 0.55
		local ring, lift = s.ring, s.lift
		s.tremble = 0.03 + rung * 0.012
		s.shake = 0.1 + rung * 0.03
		Fx.play("reveal_step", 1.13 ^ (rung - 1))
		local from = s.eye.Z
		over(s, if last then 0.42 elseif step > #Rarity.Order then 0.16 else 0.25, function(t)
			room.halo.Transparency = 0.15 + 0.7 * t
			s.ring = Motion.lerp(ring, 5.6 - 1.1 * step / tier, Motion.out(t))
			s.lift = Motion.lerp(lift, 5 * step / tier, Motion.out(t))
			s.eye = Vector3.new(0, EYE.Y, Motion.lerp(from, EYE.Z + 1.5 - 2.6 * step / tier, Motion.out(t)))
		end)
	end
end

-- everything goes dark and still for a beat before it goes off
function Reveal.hush()
	local s = now_
	if not s then
		return
	end
	attach(s, nil)
	s.tremble, s.whirl = 0, 0.1
	ladder(s.tier, 0.12)
	room.ring.Color = Theme.hex("1B1538")
	room.halo.Transparency = 1
	show(room.ticks, 1)
	show(room.cubes, 0.75)
	s.toy:paint(Theme.hex("04030A"))
	lights(0, 0.08, 0.35, s.color)
	Fx.play("reveal_dark")
	local from = s.eye
	over(s, 0.26, function(t)
		s.eye = from:Lerp(from - Vector3.new(0, 0, 0.7), Motion.out(t))
	end)
end

-- puts the scene where the reveal starts, for a player who skips
function Reveal.jump(color: Color3, theme: any, tier: number, prize: any)
	local s = if now_ then now_ else begin(color, theme, tier, prize)
	s.y, s.tumble, s.spin, s.spinSpeed = STAND, 0, 0, 0
	s.eye, s.look, s.fov = EYE, LOOK, FOV
end

-- everything goes off at once, then the words come in. `quick` is for a player who skipped.
function Reveal.show(result: any, quick: boolean)
	local s = now_
	if not s then
		return
	end
	s.stage = "show"
	ClawHud.tip("")
	s.toy:paint(nil)
	room.ring.Color = s.color
	room.halo.Color, room.halo.Transparency = s.color, 0.1
	-- low enough that white voxels stay below full white; the front light is neutral, so the rarity's
	-- color only rims the toy from behind
	lights(0.8, 0.3, 0.9, s.color)
	room.key.Color, room.fill.Color = Theme.hex("FFF6E8"), C.text
	wave(s.color, 60, 0.8)
	s.shake = 0.35 + s.tier * 0.09
	room.heart.CFrame = HOME * CFrame.new(0, MIDDLE, 0)
	-- every rarity goes off in its own way, behind the toy
	Particles.play(
		Effects.reveal(Rarity.All[s.tier]),
		(HOME * CFrame.new(0, MIDDLE, -1.5)).Position,
		{ color = s.color, accent = s.accent }
	)
	attach(s, "shine")
	ladder(s.tier, 0.4) -- dimmer from here on, since the cards are in front
	show(room.ticks, 0.05)
	show(room.cubes, 0)
	for i, tick in room.ticks do
		tick.Color = if i % 4 == 0 then C.text else s.accent
	end
	Fx.play(SOUNDS[math.min(s.tier, #SOUNDS)])
	task.spawn(function()
		local from = s.eye
		over(s, 0.75, function(t)
			if now_ ~= s then
				return
			end
			local out = Motion.out(t)
			ClawHud.cover(C.text, 0.9 * (1 - math.min(1, t * 3)))
			s.rays = Motion.back(t)
			-- the toy leaps, whirls and settles into a slow turn
			-- the blocks are thrown out, then fall into a slow ring low round the table
			s.ring = 5.6 + math.sin(t * math.pi) * 5
			s.lift = Motion.lerp(5, 1.4, out)
			s.whirl = Motion.lerp(7, 0.45, out)
			s.y = STAND
				+ (K.RevealSize - s.toy.height) / 2
				+ HOVER * out
				+ math.sin(math.min(1, t * 1.3) * math.pi) * 1.1
			-- timed so its face comes past while the words come in
			s.spin, s.spinSpeed = Motion.lerp(-14, -0.7, out), 0
			s.settled = t >= 1
			s.eye = from:Lerp(EYE, Motion.back(t))
			s.look = LOOK
			s.fov = FOV
		end)
	end)
	-- the ladder at the sides, the ring and the floor climb along with the odds (OddsPlate)
	s.beat = function(step: number, last: boolean)
		if now_ ~= s then
			return
		end
		local tint = rgb(Rarity.Info[Rarity.All[step]].trim)
		local rung = math.min(step, #Rarity.Order)
		ladder(step, if last then 0.4 else 0.9)
		room.ring.Color = tint
		wave(tint, if last then 34 + rung * 5 else 16 + rung * 3, if last then 0.7 else 0.35)
		s.shake = math.max(s.shake, if last then 0.12 + rung * 0.05 else 0.04 + rung * 0.015)
		if last then
			Particles.play("rung", (HOME * CFrame.new(0, MIDDLE, 0)).Position, { color = tint, tier = rung })
		end
	end
	local cards = result.cards or RevealCards.show -- its own words, for what is not a toy
	local function current(): boolean
		return now_ == s
	end
	if quick then
		task.spawn(cards, s, result, current)
		Reveal.finish()
	else
		over(s, 0.22, function() end)
		cards(s, result, current)
	end
end

function Reveal.finish()
	if now_ and now_.finish then
		now_.finish()
	elseif now_ then
		now_.hurried = true -- pressed before the words began: they stand as soon as they are made
	end
end

-- whether a toy is in the prize chamber
function Reveal.on(): boolean
	return now_ ~= nil
end

-- the words are all in, so the next click leaves
function Reveal.finished(): boolean
	return now_ ~= nil and now_.done
end

-- a claw of the ceiling line comes down the shaft, takes the toy off the table and pulls it up out of sight.
-- `covering` is told how far the shaft's wall has come down over the screen, 0 to 1.
function Reveal.lift(covering: (number) -> ())
	local s = now_
	if not s then
		return
	end
	s.stage, s.settled, s.spinSpeed = "lift", false, 0
	attach(s, nil)
	if s.layer then
		s.layer:Destroy()
		s.layer = nil
	end
	ClawHud.tip("")
	s.claw = LineClaw.new(room.folder, K.RevealSize / Config.Conveyor.ToySize)
	s.hang, s.prong = TUBE_LOW, 1
	Fx.play("claw_lower")
	-- the toy turns its face to the front, the short way, while the claw comes down
	local spin = (s.spin + math.pi) % (math.pi * 2) - math.pi
	local y, eye, look, rays = s.y, s.eye, s.look, s.rays
	Motion.over(0.34, function(t)
		local f = Motion.out(t)
		s.hang = Motion.lerp(TUBE_LOW, 0, f)
		s.spin = Motion.lerp(spin, 0, Motion.smooth(t))
	end)
	Fx.play("claw_grab")
	s.shake = 0.16
	Particles.play("grab", (HOME * CFrame.new(0, y + s.toy.height, 0)).Position, { color = s.color, tier = s.tier })
	Motion.over(0.18, function(t)
		s.prong = 1 - Motion.smooth(t)
		s.y = y - 0.12 * math.sin(t * math.pi)
	end)
	Fx.play("claw_lift", 1.2)
	Motion.over(0.5, function(t)
		s.y = y + 11 * t * t
		s.rays = rays * (1 - t)
		-- the camera only starts to look up: the wall coming down does the rest
		s.look = look + Vector3.new(0, 2.2 * Motion.smooth(t), 0)
		s.eye = eye
		covering(math.clamp((t - 0.5) / 0.5, 0, 1))
	end)
end

function Reveal.close()
	local s = now_
	now_ = nil
	if s then
		attach(s, nil)
		s.toy:destroy()
		if s.claw then
			LineClaw.destroy(s.claw)
		end
		if s.layer then
			s.layer:Destroy()
		end
		lights(0, 0, 0, C.text)
		RevealLight.off()
	end
end

return Reveal
