-- The reveal, inside the claw machine: the prize falls down the shaft into the prize chamber,
-- lands on a turntable in the dark, the lights climb the rarity ladder, then everything goes off
-- and the toy spins in front of its rarity's rays with its name, grade and worth.
--
-- The chamber is built on this client only, far under the map, the first time it is needed.
-- The name stays in the top quarter and the cards at the sides, so nothing covers the toy.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local ClawHud = require(script.Parent.ClawHud)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local ToyModel = require(script.Parent.ToyModel)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local K = Config.Claw
local Reveal = {}

local HOME = CFrame.new(K.ChamberAt[1], K.ChamberAt[2], K.ChamberAt[3])
local STAND = 1.15 -- top of the turntable
local HOVER = 0.75 -- how far the toy floats above it
local MIDDLE = STAND + HOVER + K.RevealSize / 2
local TUBE = 4.6 -- half the width of the shaft
local TUBE_LOW, TUBE_HIGH = 15, 66
local BACK = -13 -- the wall behind the toy
local RAYS = 14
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

local function disc(name: string, y: number, height: number, width: number, color: Color3, extra: { [string]: any }?): Part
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

local function emitter(at: Vector3, props: { [string]: any }): ParticleEmitter
	local holder = part("Emitter", Vector3.new(0.2, 0.2, 0.2), CFrame.new(at), C.text, { Transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = holder
	return e
end

local function build()
	room = { folder = Instance.new("Folder"), body = {}, trim = {}, glow = {}, rungs = {}, rays = {}, gears = {} }
	room.folder.Name = "PrizeChamber"
	local dark, deep = Theme.hex("1B1538"), Theme.hex("0F0B22")

	part("Ground", Vector3.new(100, 1, 60), CFrame.new(0, -0.5, 4), deep, { Reflectance = 0.08 })
	part("BackWall", Vector3.new(100, 46, 1), CFrame.new(0, 20, BACK - 1), dark)
	-- riveted panels and light strips, like the inside of the cabinet
	for i = -3, 3 do
		if i ~= 0 then
			local x = i * 9.5
			table.insert(room.body, part("Column", Vector3.new(1.6, 40, 1.4), CFrame.new(x, 19, BACK + 0.4), dark))
			table.insert(room.glow, part("Strip", Vector3.new(0.3, 40, 0.2), CFrame.new(x, 19, BACK + 1.2), C.blue, NEON))
		end
	end
	table.insert(room.trim, part("Skirting", Vector3.new(100, 1, 0.6), CFrame.new(0, 0.5, BACK + 0.2), dark))

	-- gears turning at the sides
	for i, spec in { { -14.6, 9.4, 3.1, 1 }, { -18.9, 4.6, 2.5, -1 }, { 14.6, 9.4, 3.1, -1 }, { 18.9, 4.6, 2.5, 1 } } do
		local x, y, radius, way = spec[1], spec[2], spec[3], spec[4]
		local gear = { at = CFrame.new(x, y, BACK + 2.2), way = way / radius * 1.4, parts = {} :: { Turner } }
		local function tooth(name: string, size: Vector3, offset: CFrame, color: Color3, group: { BasePart }, extra: { [string]: any }?)
			local p = part(name, size, gear.at * offset, color, extra)
			table.insert(gear.parts, { part = p, offset = offset })
			table.insert(group, p)
			return p
		end
		local flat = CFrame.Angles(0, math.pi / 2, 0)
		tooth("Gear", Vector3.new(0.7, radius * 1.7, radius * 1.7), flat, C.edge, if i % 2 == 1 then room.trim else room.body).Shape = Enum.PartType.Cylinder
		tooth("GearHub", Vector3.new(0.9, radius * 0.6, radius * 0.6), flat, C.blue, room.glow, NEON).Shape = Enum.PartType.Cylinder
		for t = 1, 8 do
			local turn = CFrame.Angles(0, 0, t / 8 * math.pi * 2)
			tooth("Tooth", Vector3.new(radius * 0.42, radius * 0.42, 0.7), turn * CFrame.new(radius * 0.95, 0, 0), C.edge,
				if i % 2 == 1 then room.trim else room.body)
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
	local function plate(name: string, width: number, forward: number, color: Color3, extra: { [string]: any }?): Part
		local p = part(name, Vector3.new(0.12, width, width), room.sun * CFrame.new(0, 0, forward) * CFrame.Angles(0, math.pi / 2, 0), color, extra)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	room.halo = plate("Halo", 14.6, 0.2, C.text, NEON)
	room.plate = plate("Plate", 13.6, 0.35, deep)

	-- turntable
	table.insert(room.body, disc("TableBase", 0.45, 0.9, 9, dark))
	table.insert(room.trim, disc("TableRim", 0.8, 0.3, 9.4, dark))
	room.ring = disc("TableRing", 0.98, 0.1, 8.4, C.text, NEON)
	disc("TableTop", 1.05, 0.14, 7.4, deep)
	-- a wave that runs out over the floor when things land
	room.wave = disc("Wave", 0.06, 0.06, 1, C.text, NEON)
	room.wave.Transparency = 1

	-- the shaft above: square like the hole it continues
	local tall = TUBE_HIGH - TUBE_LOW
	local middle = (TUBE_HIGH + TUBE_LOW) / 2
	for _, s in { -1, 1 } do
		table.insert(room.body, part("ShaftWall", Vector3.new(0.6, tall, TUBE * 2 + 1.2), CFrame.new(s * (TUBE + 0.3), middle, 0), dark))
		table.insert(room.body, part("ShaftWall", Vector3.new(TUBE * 2, tall, 0.6), CFrame.new(0, middle, s * (TUBE + 0.3)), dark))
		for y = TUBE_LOW, TUBE_HIGH - 4, 5 do
			table.insert(room.rungs, part("Rung", Vector3.new(0.4, 0.5, TUBE * 2), CFrame.new(s * (TUBE - 0.1), y, 0), C.text, NEON))
			table.insert(room.rungs, part("Rung", Vector3.new(TUBE * 2, 0.5, 0.4), CFrame.new(0, y, s * (TUBE - 0.1)), C.text, NEON))
		end
	end

	room.key = lamp(Vector3.new(-7, 13, 13), 46)
	room.fill = lamp(Vector3.new(9, 6, 12), 40)
	room.back = lamp(Vector3.new(0, 9, -6), 34)

	local pop = { Lifetime = NumberRange.new(0.9, 1.9), Speed = NumberRange.new(16, 34), SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -26, 0), Drag = 1.6, Size = NumberSequence.new(0.55, 0), LightEmission = 0.4,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-220, 220) }
	room.confetti = emitter(Vector3.new(0, MIDDLE, -1.5), pop)
	-- embers drifting up behind the toy for as long as it is shown
	room.embers = emitter(Vector3.new(0, 1, -6), { Lifetime = NumberRange.new(2.4, 4), Speed = NumberRange.new(3, 6), Rate = 0,
		SpreadAngle = Vector2.new(50, 50), Size = NumberSequence.new(0.4, 0), LightEmission = 0.9 })
	room.embers.Enabled = true
	room.folder.Parent = Workspace
end

local function lights(key: number, fill: number, back: number, color: Color3)
	room.key.Brightness, room.fill.Brightness, room.back.Brightness = key, fill, back
	room.fill.Color, room.back.Color = color:Lerp(C.text, 0.55), color
end

local function dress(theme: any, color: Color3, accent: Color3)
	for _, role in { "body", "trim", "glow" } do
		for _, p in room[role] do
			p.Color = rgb(theme[role])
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
	room.embers.Color = ColorSequence.new(color, accent)
	room.embers.Rate = 0
end

-- the toy and camera -------------------------------------------------------------------

local function begin(color: Color3, theme: any, tier: number, prize: any)
	if not room then
		build()
	end
	if now_ and now_.toy then
		now_.toy:destroy()
	end
	-- a trait shines in its own color beside the rarity's
	local special = Traits.color(prize.trait, prize.size)
	local accent = rgb(special or theme.glow)
	dress(theme, color, accent)
	local g = ToyModel.data(prize.id).grid
	local toy = ToyModel.new(room.folder, prize.id, K.RevealSize / math.max(g[1], g[2], g[3]), HOME * CFrame.new(0, 50, 0),
		prize.trait, prize.size, "glow")
	now_ = { color = color, accent = accent, theme = theme, tier = tier, toy = toy, y = 50, spin = 0, spinSpeed = 0, tumble = 0, lit = 0,
		rays = 0, turn = 0, shake = 0, eye = Vector3.new(0, 58, 1.2), look = Vector3.new(0, 40, 0), fov = 82, stage = "fall", done = false }
	return now_
end

function Reveal.update(dt: number)
	local s = now_
	if not s then
		return
	end
	s.spin += s.spinSpeed * dt
	s.turn += dt * (if Settings.on("calm") then 0.06 else 0.22)
	local bob = if s.stage == "show" then math.sin(os.clock() * 1.8) * 0.12 else 0
	local half = s.toy.height / 2
	local jitter = if s.stage == "charge" then Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * s.tremble else Vector3.zero
	-- shorter toys are lifted so every toy's middle sits in the middle of the view
	s.toy:move(HOME * CFrame.new(jitter + Vector3.new(0, s.y + half + bob, 0)) * CFrame.Angles(s.tumble, s.spin, 0) * CFrame.new(0, -half, 0))
	for i, ray in room.rays do
		local angle = CFrame.Angles(0, 0, s.turn + i / RAYS * math.pi * 2)
		ray.CFrame = HOME * room.sun * angle * CFrame.new(0, 13 * s.rays + 1, 0)
		ray.Transparency = 1 - 0.5 * s.rays
	end
	for _, gear in room.gears do
		local turned = gear.at * CFrame.Angles(0, 0, s.turn * gear.way * 5)
		for _, item in gear.parts do
			item.part.CFrame = HOME * turned * item.offset
		end
	end
	s.shake *= math.exp(-7 * dt)
	local jolt = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * s.shake * Settings.get("shake")
	local camera = Workspace.CurrentCamera
	camera.CFrame = CFrame.lookAt(HOME * (s.eye + jolt), HOME * (s.look + jolt * 0.6))
	camera.FieldOfView = s.fov
end

local function wave(color: Color3, width: number, seconds: number)
	if Settings.on("calm") then
		return
	end
	local w = room.wave
	w.Color, w.Size, w.Transparency = color, Vector3.new(0.06, 8, 8), 0.1
	TweenService:Create(w, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { Size = Vector3.new(0.06, width, width), Transparency = 1 }):Play()
end

-- scenes ---------------------------------------------------------------------------------

-- the prize drops through the shaft with the camera behind it, and lands in the dark
function Reveal.fall(color: Color3, theme: any, tier: number, prize: any)
	local s = begin(color, theme, tier, prize)
	lights(0.5, 1.4, 0.6, color)
	s.spinSpeed = 3
	local rung = 0
	Motion.over(0.92, function(t)
		local fallen = Motion.lerp(t, t * t, 0.45)
		s.y = Motion.lerp(50, STAND, fallen)
		s.tumble = (1 - fallen) * 5
		-- the camera hangs back, then looks through the end of the shaft
		s.eye = Vector3.new(0, s.y + Motion.lerp(11, 12.5, t), 1.4)
		s.look = Vector3.new(0, s.y, 0)
		ClawHud.cover(color, 1 - t * 5)
		if math.floor(fallen * 9) ~= rung then
			rung = math.floor(fallen * 9)
			Fx.play("pickup", 0.6 + rung * 0.12)
		end
	end)
	-- touchdown
	Fx.play("smash", 0.35)
	wave(color, 34, 0.6)
	s.shake = 0.7
	s.tumble = 0
	s.spinSpeed = 0
	-- turn to face the front, whatever way it landed
	local spin = s.spin % (math.pi * 2)
	s.toy:paint(Theme.hex("08060F"))
	lights(0.05, 0.25, 0.9, color)
	local eye, look = s.eye, s.look
	Motion.over(0.6, function(t)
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
	-- the lights climb the rarity ladder to this toy's step
	for step = 1, tier do
		local info = Rarity.Info[Rarity.Order[step]]
		local tint = rgb(info.trim)
		local last = step == tier
		room.ring.Color = tint
		room.halo.Color, room.halo.Transparency = tint, 0.15
		s.toy:paint(tint:Lerp(Color3.new(0, 0, 0), 0.86))
		lights(0.05, 0.6 + step * 0.12, 1.2 + step * 0.3, tint)
		wave(tint, 18 + step * 4, 0.4)
		s.tremble = 0.03 + step * 0.012
		s.shake = 0.1 + step * 0.03
		Fx.play("ping", 0.6 * 1.13 ^ (step - 1))
		local from = s.eye.Z
		Motion.over(if last then 0.42 else 0.25, function(t)
			room.halo.Transparency = 0.15 + 0.7 * t
			s.eye = Vector3.new(0, EYE.Y, Motion.lerp(from, EYE.Z + 1.5 - 2.6 * step / tier, Motion.out(t)))
		end)
	end
end

-- puts the scene where the reveal starts, for a player who skips
function Reveal.jump(color: Color3, theme: any, tier: number, prize: any)
	local s = if now_ then now_ else begin(color, theme, tier, prize)
	s.y, s.tumble, s.spin, s.spinSpeed = STAND, 0, 0, 0
	s.eye, s.look, s.fov = EYE, LOOK, FOV
end

-- cards --------------------------------------------------------------------------------------

local function pop(object: GuiObject, position: UDim2, from: UDim2, seconds: number)
	object.Position = from
	object.Visible = true
	TweenService:Create(object, TweenInfo.new(seconds, Enum.EasingStyle.Back), { Position = position }):Play()
end

local GRADES = { Mint = C.gold, Clean = C.blue, Win = C.green }

local function words(result: any)
	local page, compact = ClawHud.page()
	if not page then
		return
	end
	local s = now_
	local toy = ToyModel.data(result.id)
	local layer = Ui.clear({ Name = "Reveal", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = page })
	local isNew = result.won == 1

	local chips = Ui.clear({ Name = "Chips", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(760, if compact then 28 else 40),
		Visible = false, Parent = layer })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 10), Parent = chips })
	local size = if compact then 15 else 24
	Ui.plate(chips, size)(toy.rarity, s.color).LayoutOrder = 1
	local order = 1
	local trait, grown = Traits.get(result.trait), Traits.size(result.size)
	for _, special in { trait or false, grown or false } :: { any } do
		if special then
			order += 1
			Ui.plate(chips, size)(`{special.name} 1 in {Ui.number(special.oneIn)}`, rgb(special.color)).LayoutOrder = order
		end
	end
	Ui.plate(chips, size)(if isNew then "NEW!" else `YOU OWN {result.won}`, if isNew then C.green else C.edge).LayoutOrder = order + 1

	local name = Ui.text({ Name = "ToyName", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(0.9, 0, 0, if compact then 46 else 84),
		TextScaled = true, TextWrapped = false, Text = Traits.title(toy.name, result.trait, result.size), Visible = false, Parent = layer })
	Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 40 else 70, Parent = name })
	Theme.outline(name, nil, 0.1)
	Theme.shadow(name, if trait or grown then s.accent else s.color, 16)

	-- cards down both sides: what it is worth on the left, what the grab added on the right
	local cards = {}
	local function card(title: string, rim: Color3): Frame
		local frame = Ui.box({ Name = "Card", Size = UDim2.fromOffset(if compact then 158 else 236, if compact then 62 else 104),
			BackgroundColor3 = C.window, BackgroundTransparency = 0.05, Visible = false,
			Parent = layer }, if compact then 12 else 18)
		Ui.border(frame, 3, rim)
		Ui.text({ Position = UDim2.fromOffset(6, if compact then 5 else 10), Size = UDim2.new(1, -12, 0, if compact then 16 else 24),
			FontFace = Theme.Fonts.body, TextSize = if compact then 12 else 18, TextColor3 = C.muted, Text = title, Parent = frame })
		table.insert(cards, frame)
		return frame
	end
	local function big(parent: Instance, text: string, color: Color3): TextLabel
		return Ui.text({ Name = "Value", Position = UDim2.fromOffset(6, if compact then 22 else 36),
			Size = UDim2.new(1, -12, 0, if compact then 34 else 56), FontFace = Theme.Fonts.button, TextWrapped = false,
			TextSize = if compact then 25 else 40, TextColor3 = color, Text = text, Parent = parent })
	end
	local function coins(parent: Instance): TextLabel
		local line = Ui.clear({ Position = UDim2.fromOffset(0, if compact then 22 else 36), Size = UDim2.new(1, 0, 0, if compact then 34 else 56),
			Parent = parent })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6), Parent = line })
		Icons.new("coin", if compact then 26 else 42, line).LayoutOrder = 1
		return Ui.text({ Name = "Value", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
			FontFace = Theme.Fonts.button, TextSize = if compact then 25 else 40, TextColor3 = C.cream, Text = "0", LayoutOrder = 2,
			Parent = line })
	end
	local worth = coins(card("Worth if fully smashed", C.gold))
	local core = coins(card("Of that, in the Core", s.color))
	big(card(`Grab grade, x{result.gradeMult} value`, GRADES[result.grade] or C.green), string.upper(result.grade), GRADES[result.grade] or C.green)
	if isNew then
		big(card("Every sale, forever", C.green), `+{math.round(result.bonus * 1000) / 10}%`, C.green)
	end
	local edge, gap = if compact then 24 else 44, if compact then 10 else 18
	local places, starts = {}, {}
	for i, frame in cards do
		local right, row = i > 2, (i - 1) % 2
		local rows = if right then #cards - 2 else 2
		-- one card alone sits level with the middle of the pair across from it
		local y = (row - (rows - 1) / 2) * (frame.Size.Y.Offset + gap)
		frame.AnchorPoint = Vector2.new(if right then 1 else 0, 0.5)
		places[i] = UDim2.new(if right then 1 else 0, if right then -edge else edge, 0.58, y)
		starts[i] = places[i] + UDim2.fromOffset(if right then 320 else -320, 0)
	end
	s.layer = layer

	local function finish()
		s.done = true
		worth.Text, core.Text = Ui.number(result.value), Ui.number(result.core)
		local press = if game:GetService("UserInputService").TouchEnabled then "Tap to continue" else "Click to continue"
		ClawHud.tip(if result.stored then `Saved in your inventory  •  {press}` else press)
	end
	local top = if compact then 8 else 22
	local chipsAt = UDim2.new(0.5, 0, 0, top)
	local nameAt = UDim2.new(0.5, 0, 0, top + (if compact then 32 else 46))
	s.finish = function()
		if s.done then
			return
		end
		chips.Position, chips.Visible, name.Position, name.Visible = chipsAt, true, nameAt, true
		for i, frame in cards do
			frame.Position, frame.Visible = places[i], true
		end
		finish()
	end

	local function live(): boolean
		return now_ == s and not s.done
	end
	pop(name, nameAt, nameAt - UDim2.fromOffset(0, 60), 0.35)
	Motion.over(0.16, function() end)
	if live() then
		pop(chips, chipsAt, chipsAt - UDim2.fromOffset(0, 60), 0.3)
		Fx.play("ping", 1.26)
	end
	Motion.over(0.3, function() end)
	for i, frame in cards do
		if not live() then
			return
		end
		pop(frame, places[i], starts[i], 0.3)
		Fx.play("smash", 0.9 + i * 0.1)
		if i <= 2 then
			local label, total = if i == 1 then worth else core, if i == 1 then result.value else result.core
			local tick = 0
			Motion.over(if i == 1 then 0.6 else 0.3, function(t)
				if live() then
					label.Text = Ui.number(math.floor(total * Motion.out(t)))
					if math.floor(t * 10) ~= tick then
						tick = math.floor(t * 10)
						Fx.play("pickup", 1.2 + t * 0.8)
					end
				end
			end)
		else
			Fx.play("ping", 1 + i * 0.12)
			Motion.over(0.22, function() end)
		end
	end
	if live() then
		finish()
	end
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
	lights(2.6, 1.3, 2.4, s.color)
	room.key.Color = Theme.hex("FFF6E8")
	wave(s.color, 60, 0.8)
	s.shake = 0.35 + s.tier * 0.09
	-- rarer toys get a bigger party
	local tones = { s.color, s.accent, C.gold, C.text }
	for i, tone in tones do
		task.delay((i - 1) * 0.05, function()
			if now_ == s then
				room.confetti.Color = ColorSequence.new(tone)
				room.confetti:Emit(math.floor((10 + s.tier * 6) * Settings.get("particles")))
			end
		end)
	end
	room.embers.Rate = (8 + s.tier * 4) * Settings.get("particles")
	for i, pitch in { 1, 1.26, 1.5, 2 } do
		task.delay((i - 1) * 0.07, Fx.play, "ping", pitch * (1 + s.tier * 0.02))
	end
	Fx.play("smash", 0.3)
	task.spawn(function()
		local from = s.eye
		Motion.over(0.75, function(t)
			if now_ ~= s then
				return
			end
			local out = Motion.out(t)
			ClawHud.cover(C.text, 0.9 * (1 - math.min(1, t * 3)))
			s.rays = Motion.back(t)
			-- the toy leaps, whirls and settles into a slow turn
			s.y = STAND + (K.RevealSize - s.toy.height) / 2 + HOVER * out + math.sin(math.min(1, t * 1.3) * math.pi) * 1.1
			-- timed so its face comes past while the words come in
			s.spin = Motion.lerp(-14, -1.5, out)
			s.spinSpeed = if t < 1 then 0 else 0.85
			s.eye = from:Lerp(EYE, Motion.back(t))
			s.look = LOOK
			s.fov = FOV
		end)
	end)
	if quick then
		task.spawn(words, result)
		Reveal.finish()
	else
		Motion.over(0.22, function() end)
		words(result)
	end
end

function Reveal.finish()
	if now_ and now_.finish then
		now_.finish()
	end
end

-- the words are all in, so the next click leaves
function Reveal.finished(): boolean
	return now_ ~= nil and now_.done
end

function Reveal.close()
	local s = now_
	now_ = nil
	if s then
		s.toy:destroy()
		if s.layer then
			s.layer:Destroy()
		end
		room.embers.Rate = 0
		lights(0, 0, 0, C.text)
	end
end

return Reveal
