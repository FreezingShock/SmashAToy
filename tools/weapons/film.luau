-- lune run tools/weapons/film <tool> <out.jsonl> [r6 | r15] [seconds] [toy] [view=side|front|loose|free|inside|colossal|player|playerbig|final|finalbig] [pick] [hud.json] [phone]
-- A swung weapon fights in combos round the toy.
-- `pick` is when, in seconds, the character stops hitting and walks round picking the pieces up; the
-- play screen's side of it is then written to hud.json. Lay it over the film with
--   node tools/ui-preview/popups.mjs <hud.json> <out folder> "" <film.mp4>
-- `inside` starts in the middle of the toy and slides to the edge of the pad; `colossal` is that with
-- the biggest size of the toy.
-- `player` is what the player sees: their own camera behind them, and client/CombatCam over it; `playerbig` is that with a Colossal toy.
-- `final` is `player` with the toy finished at second 2: the slow motion, the two cuts and the lit drops.
-- SOUNDS=<json> also writes what was heard: python3 tools/weapons/sound.py <json> <film.mp4> <out.mp4>
-- TIER=0..5 in front picks the tier of the weapon or gloves; PARTICLES=0.4 films the Low setting.
-- `idle` only holds the weapon, close up: the Crystal and Cosmic stages move on their own.
-- `free` is a click with no toy near: a shooter starts side on, turns, and shoots at the floor.
-- A character using a weapon on a toy, frame by frame, from the code the game plays (client/Attack,
-- Cuts, ToyView). Then: NODE_MODULES=... node tools/weapons/render.mjs <out.jsonl> <out.mp4 | out.jpg>
-- TIER=0..5 is the stage of the weapon. MOVE=1 or 2 starts with its second or third attack.
-- The walking animation and Roblox's particles are only roughly stood in for.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local id, out, kind, long, toyId, view, pickAt, hudOut, device = table.unpack(process.args)
local pick = tonumber(pickAt)
kind, toyId, view = kind or "r15", toyId or "burger_frog", view or "side"
local seconds, FPS = tonumber(long) or 3, 30
local V, CF, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3
math.randomseed(5)
local TIER = tonumber(process.env.TIER) or 0 -- how far the weapon has climbed, 0 to 5

local server, client, shared = Mock.loadProject(".")
client.Parent = Mock.game:GetService("ReplicatedStorage")
local function get(parent: any, name: string): any
	return Mock.require(parent:FindFirstChild(name))
end
get(client, "Settings").set("particles", tonumber(process.env.PARTICLES) or 1)
local Tools, Config, Cuts, Economy = get(shared, "Tools"), get(shared, "Config"), get(shared, "Cuts"), get(shared, "Economy")
local AttackPose, ParticleIds = get(shared, "AttackPose"), get(shared, "ParticleIds")
local sprites: { [string]: string } = {}
for name, entry in ParticleIds do
	sprites[entry.id] = name
end
local info = Tools.get(id)
-- the weapon starts with its second or third attack
for _ = 1, if AttackPose.get(id).moves then tonumber(process.env.MOVE) or 0 else 0 do
	local moves = AttackPose.get(id).moves
	table.insert(moves, table.remove(moves, 1))
end

-- a plain avatar ----------------------------------------------------------------
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 9
rawget(player, "_props").Name, rawget(player, "_props").DisplayName = "Player", "Player"
local character = Mock.Instance.new("Model", Mock.workspace)
player.Character = character
player.Parent = Mock.game:GetService("Players")
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local Avatar = require("./avatar")(Mock)
local made = Avatar.new(character, kind)
local tool
if info.bare then
	-- nothing in the hands; GLOVES=0..5 picks the pair worn
	get(server, "GloveView").wear(character, if TIER > 0 then TIER else tonumber(process.env.GLOVES) or 1)
	tool = character
else
	tool = get(server, "ToolView").new(info, TIER)
	tool.Parent = character
	Avatar.hold(made, tool, kind)
end

local settle = Avatar.joints(character)

-- the toy --------------------------------------------------------------------------
local factories = Mock.Instance.new("Folder", Mock.workspace)
factories.Name = "Factories"
local plot = Mock.Instance.new("Model", factories)
plot:SetAttribute("Owner", 9)
local toyFolder = Mock.Instance.new("Folder", plot)
toyFolder.Name = "Toy"
local toy = get(shared:FindFirstChild("Toys"), toyId)
local inside = view == "inside" or view == "colossal" -- starts in the toy, and slides off the pad
local SCALE = get(shared, "Traits").scale(toy.grid, Config.voxel(toy.grid), if view == "colossal" or view == "playerbig" or view == "finalbig" then get(shared, "Traits").size("colossal").scale else 1, Config.MaxToyWidth, Config.MaxToyHeight)
local toyView = get(server, "ToyView").new(toyFolder, toy, CF.new(0, 0, 0), SCALE, true)
toyView.folder:SetAttribute("Floor", toyView.cframe)
local deep = toy.grid[3] * SCALE / 2
local far = AttackPose.get(id).far -- shooters stand back
local start = if inside then V.new(0.8, 3, -2) else V.new(0.8, 3, -(deep + if far then 14 else 6.5))
made.HumanoidRootPart.CFrame = CF.lookAt(start, if view == "free" then start + V.new(1, 0, -0.3) else V.new(0, 3, 0))
local seen = view == "player" or view == "playerbig" or view == "final" or view == "finalbig" -- through the player's own eyes
if view == "free" or view == "idle" or inside or seen then
	Mock.Instance.new("Humanoid", character)
end
if view == "free" or view == "idle" then
	toyView.folder.Parent = nil
end
settle()

-- particles, very simply -----------------------------------------------------------------
local bits = {}
local function emit(e, count: number, from, inward: boolean?, turn, on)
	local reach = if inward then e.Parent.Size.X / 2 else 0
	for _ = 1, count do
		local spread = if inward then math.pi else math.rad(e.SpreadAngle.X)
		local tilt, round = math.acos(1 - math.random() * (1 - math.cos(spread))), math.random() * math.pi * 2
		local way = V.new(math.sin(tilt) * math.cos(round), math.cos(tilt), math.sin(tilt) * math.sin(round))
		if turn then
			way = turn * way
		end
		table.insert(bits, {
			on = if e.LockedToPart then on else nil, -- goes along with it
			at = from + way * reach, velocity = way * (e.Speed.Min + math.random() * (e.Speed.Max - e.Speed.Min)) * (if inward then -1 else 1), age = 0,
			life = e.Lifetime.Min + math.random() * (e.Lifetime.Max - e.Lifetime.Min), pull = e.Acceleration.Y, drag = e.Drag,
			size = e.Size.Keypoints, clear = e.Transparency.Keypoints, color = e.Color.Keypoints[1].Value, sprite = sprites[e.Texture] or "glow",
			light = e.LightEmission > 0.5, along = e.Orientation == roblox.Enum.ParticleOrientation.VelocityParallel,
			flat = e.Orientation == roblox.Enum.ParticleOrientation.VelocityPerpendicular,
			turn = if e.Rotation.Max > 100 then math.random() * 6 else 0, spin = math.rad((math.random() * 2 - 1) * e.RotSpeed.Max),
		})
	end
end
Mock.onEmit = function(e, count)
	local at = e.Parent
	local props = rawget(at, "_props")
	-- the particle module sets one or the other for each burst
	if at.ClassName == "Attachment" and props.WorldCFrame then
		emit(e, count, props.WorldCFrame.Position, false, props.WorldCFrame.Rotation)
	else
		emit(e, count, if at.ClassName == "Attachment" then props.WorldPosition or at.Parent.Position else at.Position)
	end
end
-- emitters that run by themselves
local owed: { [any]: number } = {}
local function stream(dt: number)
	local function run(e, from, inward: boolean?, on)
		if e.ClassName == "ParticleEmitter" and e.Enabled then
			owed[e] = (owed[e] or 0) + e.Rate * dt
			local n = math.floor(owed[e])
			owed[e] -= n
			emit(e, n, from, inward, nil, on)
		end
	end
	for _, child in Mock.workspace:GetChildren() do
		if child:IsA("BasePart") then
			for _, e in child:GetDescendants() do
				run(e, child.Position, child.Name == "ParticleVolume")
			end
		end
	end
	for _, e in character:GetDescendants() do -- on a weapon or a fist
		if e.ClassName == "ParticleEmitter" then
			local at = e.Parent
			local props = rawget(at, "_props")
			local function where()
				return (at.Parent.CFrame * (props.CFrame or CF.new(props.Position or V.zero))).Position
			end
			run(e, where(), false, where)
		end
	end
end
local function along(points, t: number): number
	local a, b = points[1], points[2]
	if t > b.Time then
		a, b = points[2], points[3]
	end
	return a.Value + (b.Value - a.Value) * math.clamp((t - a.Time) / (b.Time - a.Time), 0, 1)
end
local Attack, React, Particles, Fx = get(client, "Attack"), get(client, "React"), get(client, "Particles"), get(client, "Fx")
local CombatCam, Impact, Theme = get(client, "CombatCam"), get(client, "Impact"), get(client, "Theme")
local stepTweens = require("../ui-preview/tweens")(Mock)
local soundsOut = process.env.SOUNDS -- where to write what was heard, for tools/weapons/sound.py
if soundsOut then
	Mock.studio = true -- so the picked versions play, from art/sounds
end
local heard: { any } = {}
local Voxels, Loose, ToyPad, Rules = get(client, "Voxels"), get(server, "Loose"), get(server, "ToyPad"), get(shared, "Rules")
Fx.init()
Attack.init()
get(client, "Facing").init()
get(client, "PadEdge").init()
Voxels.init()

-- the play screen, for the counters at the top right
local write = require("../ui-preview/write")
local state, screen, images
local screens = {}
if hudOut then
	images = write.images(function(name)
		return get(shared, name)
	end, true)
	rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = device == "phone"
	Mock.workspace.CurrentCamera.ViewportSize = if device == "phone" then roblox.Vector2.new(844, 390) else roblox.Vector2.new(1280, 720)
	local playerGui = Mock.Instance.new("PlayerGui", player)
	local Hud = get(client, "Hud")
	Hud.init(function() end, function() end)
	local data = Rules.newData()
	state = { coins = 6200, bagValue = 312, sellRate = 1.5, toyBonus = 0, bagVoxels = 60, capacity = 330, tier = 1, upgrades = {}, stats = {}, tiers = {},
		bag = 3, bags = 3, stash = {}, stashMax = 9, tools = {}, diceKind = 1, diceWorn = 1, diceCount = 3, toolLevels = {}, settings = {}, won = {}, seen = {}, claimed = {}, grabs = 3, plot = 1, expansion = 0, clawStage = 1,
		keepers = {}, workers = {}, crew = {}, workerRoom = 0, workerTickets = 2, workerSince = 3, workerRolls = 4,
		workers = {}, resting = {}, loose = 0, playing = false, store = { boosts = {}, passes = {}, purchases = {}, member = false, restricted = false, testing = false } }
	for key, upgrade in Economy.Upgrades do
		state.stats[key] = Rules.stat(data, Economy, key)
		state.upgrades[key] = { level = 0, max = #upgrade.cost, cost = upgrade.cost[1] }
	end
	for i, tier in Economy.ToyTiers do
		state.tiers[i] = { rarity = tier.rarity, value = tier.value, playCost = 10, toys = {} }
	end
	Hud.setState(state)
	for _, d in playerGui:GetDescendants() do -- past the title, whose tour would move this film's camera
		if d.ClassName == "TextLabel" and string.match(d.Text or "", "^%s*PLAY$") then
			local button = d
			while button.ClassName ~= "TextButton" do
				button = button.Parent
			end
			button.Activated:Fire()
			break
		end
	end
	screen = { update = Hud.update, set = Hud.setState, root = playerGui:FindFirstChildOfClass("ScreenGui"):FindFirstChild("Root") }
end

-- the pad and the bag, as the server has them
Loose.init(function(_, message, payload)
	Voxels[message](payload)
end)
Voxels.setState(state or { bagVoxels = 0, capacity = 330, sellRate = 1.5 })
local tier = Economy.ToyTiers[Config.Rarity[toy.rarity].tier]
local session = { player = player, pad = toyView, plot = { padPosition = V.zero, padCFrame = CF.identity }, data = Rules.newData(),
	padInfo = { unit = tier.voxels / toyView.grid.total, perVoxel = tier.value * 0.8 / toyView.grid.total } }
local function bag(voxels: number, value: number): (number, number)
	if state then
		state.bagVoxels += voxels
		state.bagValue += value * state.sellRate
	end
	return voxels, value
end

Mock.workspace.CurrentCamera.CFrame = CF.new(start)

-- which run of combos to film: FROM=3 starts at the third; each run is different
local BASE = (tonumber(process.env.FROM) or 0) * (if AttackPose.get(id).combo then AttackPose.get(id).combo.length else 0)

-- the spot the game would pick for a strike of a combo, and the side it comes from
local Aim, Combo = get(shared, "Aim"), get(shared, "Combo")
local PER_SIDE = math.max(1, math.round(Combo.Stay / math.max(info.interval, 0.1)))
local function sideAt(n: number): number
	return (n - BASE) // PER_SIDE
end
local function comboSpot(n: number)
	local grid = toyView.grid
	local spec = AttackPose.get(id).combo
	local angle = math.rad((Combo.route(spec, n, sideAt(n))))
	local from = CF.Angles(0, angle, 0) * V.new(start.X, 0, start.Z).Unit * Config.Attack.Ring + V.new(0, 3, 0)
	local fx, _, fz = toyView:toVoxel(from)
	local best, top = nil, -math.huge
	-- punches land level with the player's chest, as in client/AutoAim
	local level = if info.bare then select(2, toyView:toVoxel(V.new(0, 3.8, 0))) else nil
	for _, spot in Aim.candidates(grid, fx, fz, level or math.min(grid.gy, Aim.Reach / SCALE), 14) do
		local score = Aim.score(grid, info.cut, info.shape, 20, spot, fx, fz)
			- 45 * Aim.blocked(grid, spot, fx, fz, 1.5 / SCALE, 4.5 / SCALE)
			- (if level then 6 * math.abs(spot.y - level) * SCALE else 0)
		if score > top then
			best, top = spot, score
		end
	end
	return toyView.cframe * (V.new(best.x - grid.gx / 2, best.y, best.z - grid.gz / 2) * SCALE), from
end

local struckTimes = 0
local function strike(target, from)
	local x, y, z = toyView:toVoxel(target)
	local fx, _, fz = toyView:toVoxel(from or start)
	-- a combo is filmed on a toy that lasts, so the pieces do not hide it
	-- seen through the player's eyes it breaks as slowly as in the game: a toy that wears away hides nothing
	local n = if combo and seen then 4 elseif combo and view ~= "loose" then math.ceil(3 + info.interval * 6) else math.max(6, math.floor(toyView.grid.total * (if view == "loose" then 0.09 else 0.02) * math.min(info.power, if view == "loose" then 5 else 8)))
	local removed, fallen = toyView:carve(Cuts.pick(toyView.grid, info.cut, { x = x, y = y, z = z, fromX = fx, fromZ = fz }, n, info.shape, math.random))
	ToyPad.spill(session, removed, target, { pieces = info.pieces, fling = info.fling, blast = info.blast })
	ToyPad.spill(session, fallen, target, { pieces = info.pieces, fling = info.fling, falls = true })
	local first = removed[1]
	local shown = if first and info.bites then toyView:position(first.x, first.y, first.z, 1, 1, 1).Position else target
	struckTimes += 1
	local whole = toyView.grid.total - toyView.grid.coreTotal
	local tint, second, stage = Attack.glow(character, id)
	Impact.hit(info, { tint = tint, second = second, stage = stage, position = shown, count = #removed + #fallen, share = (#removed + #fallen) / whole,
		worth = (#removed + #fallen) * session.padInfo.perVoxel, big = struckTimes % 4 == 0,
		color = if first then toyView:style({ x = first.x, y = first.y, z = first.z, w = 1, h = 1, d = 1, p = first.p }).color else Color3.new(1, 1, 1) })
	local jolt = AttackPose.get(id).jolt
	CombatCam.hit(info)
	if Fx.hit then
		Fx.hit(info, (#removed + #fallen) / whole, struckTimes % 4 == 0, CombatCam.calm(), CombatCam.active())
	else
		Fx.shake(info.shake)
		Fx.play("hit_" .. id)
	end
	React.hit(info.shake, if jolt then V.new(0, -jolt[2], jolt[1]) else nil)
	Attack.hit(character, info, shown)
end

-- filming -------------------------------------------------------------------------------
local function round(n: number): number
	return math.round(n * 1000) / 1000
end
local lines: { string } = {}
local parts: { any } = {}
local function put(cf, size, color, shape: string?, material: string?, clear: number?)
	local c = { cf:GetComponents() }
	local matrix = {}
	for i = 4, 12 do
		matrix[i - 3] = round(c[i])
	end
	table.insert(parts, {
		pos = { round(c[1]), round(c[2]), round(c[3]) }, matrix = matrix, size = { round(size.X), round(size.Y), round(size.Z) },
		color = { math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255) },
		shape = shape, material = material, transparency = clear and math.round(clear * 5) / 5,
	})
end
local function putPart(p)
	local clear = math.max(p.Transparency or 0, rawget(p, "_props").LocalTransparencyModifier or 0)
	if clear < 0.99 then
		local shape = if p.Shape then p.Shape.Name else nil
		put(p.CFrame, p.Size, p.Color, if shape == "Block" then nil else shape, if p.Material then p.Material.Name else nil, if clear > 0 then clear else nil)
	end
end
-- the glowing pictures of a shot (client/Shots): Beams that face the camera or lie flat
local sheets: { any } = {}
local function putSheet(p, beam)
	local at, across, up = p.Position, p.CFrame.RightVector, p.CFrame.UpVector -- wide along its attachments' Y, as in Studio
	local long = (beam.Attachment1.Position - beam.Attachment0.Position).Magnitude
	if beam.FaceCamera then
		up = across:Cross(at - Mock.workspace.CurrentCamera.CFrame.Position)
		up = if up.Magnitude > 1e-3 then up.Unit else p.CFrame.UpVector
	end
	across, up = across * long / 2, up * beam.Width0 / 2
	local c = beam.Color.Keypoints[1].Value
	table.insert(sheets, { sprites[beam.Texture] or "glow", { round(at.X), round(at.Y), round(at.Z) }, { round(across.X), round(across.Y), round(across.Z) },
		{ round(up.X), round(up.Y), round(up.Z) }, { round(c.R), round(c.G), round(c.B) }, round(beam.Transparency.Keypoints[1].Value), beam.LightEmission, if (beam.ZOffset or 0) > 0 then 1 else 0 })
end
local ribbons: { [any]: { any } } = {}
local function followTrail()
	for _, trail in character:GetDescendants() do
		if trail.ClassName == "Trail" then
			local ribbon = ribbons[trail] or {}
			ribbons[trail] = ribbon
			local on = trail.Parent
			if trail.Enabled then
				table.insert(ribbon, { a = on.CFrame * trail.Attachment0.CFrame.Position, b = on.CFrame * trail.Attachment1.CFrame.Position, at = Mock.now })
			else
				table.insert(ribbon, { gap = true, at = Mock.now })
			end
			while ribbon[1] and Mock.now - ribbon[1].at > trail.Lifetime do
				table.remove(ribbon, 1)
			end
		end
	end
end
-- a keypoint sequence at `t`, of numbers or colors
local function at(points, t: number): any
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		if t <= b.Time then
			local x = (t - a.Time) / math.max(b.Time - a.Time, 1e-6)
			return if type(a.Value) == "number" then a.Value + (b.Value - a.Value) * x else a.Value:Lerp(b.Value, x)
		end
	end
	return points[#points].Value
end
local bands: { any } = {} -- streaks, as four corners, a color and how see-through each end is
local function drawTrail()
	bands = {}
	-- the revolving streaks: curves, cut into short straight pieces turned to the camera
	local eye = Mock.workspace.CurrentCamera.CFrame.Position
	for _, beam in character:GetDescendants() do
		if beam.ClassName == "Beam" and beam.Enabled ~= false then
			local on = beam.Parent.CFrame
			local first, last = on * beam.Attachment0.CFrame, on * beam.Attachment1.CFrame
			local p = { first.Position, first.Position + first.XVector * beam.CurveSize0, last.Position - last.XVector * beam.CurveSize1, last.Position }
			local before
			for i = 0, 14 do
				local t = i / 14
				local u = 1 - t
				local spot = p[1] * u ^ 3 + p[2] * 3 * u * u * t + p[3] * 3 * u * t * t + p[4] * t ^ 3
				local way = (p[2] - p[1]) * 3 * u * u + (p[3] - p[2]) * 6 * u * t + (p[4] - p[3]) * 3 * t * t
				local side = way:Cross(eye - spot).Unit * (beam.Width0 + (beam.Width1 - beam.Width0) * t) / 2
				local now = { a = spot - side, b = spot + side, clear = at(beam.Transparency.Keypoints, t) }
				if before then
					local c, corners = at(beam.Color.Keypoints, t), {}
					for _, v in { before.a, before.b, now.a, now.b } do
						for _, n in { v.X, v.Y, v.Z } do
							table.insert(corners, round(n))
						end
					end
					table.insert(bands, { corners, { round(c.R), round(c.G), round(c.B) }, round(before.clear), round(now.clear) })
				end
				before = now
			end
		end
	end
	for trail, ribbon in ribbons do
		for i = 2, #ribbon do
			local p, q = ribbon[i - 1], ribbon[i]
			if not p.gap and not q.gap then
				local t, u = math.min(1, (Mock.now - p.at) / trail.Lifetime), math.min(1, (Mock.now - q.at) / trail.Lifetime)
				local c = at(trail.Color.Keypoints, u)
				local corners = {}
				for _, v in { p.a, p.b, q.a, q.b } do
					for _, n in { v.X, v.Y, v.Z } do
						table.insert(corners, round(n))
					end
				end
				table.insert(bands, { corners, { round(c.R), round(c.G), round(c.B) }, round(at(trail.Transparency.Keypoints, t)), round(at(trail.Transparency.Keypoints, u)), trail.LightEmission })
			end
		end
	end
end

local mid = V.new(0, 3.2, -(deep + 2.2))
local cam = if view == "front" then { at = { 9, 7, -(deep + 17) }, look = { 0, 3.4, -(deep + 1) }, fov = 40 }
	else { at = { 15.5, 6.5, mid.Z - 5 }, look = { mid.X, mid.Y + 0.6, mid.Z + 0.6 }, fov = 42 }
if far then
	local tall = math.max(toy.grid[2] * SCALE, 9)
	local back = if id == "nuke" then 1.7 elseif id == "anvil" then 1.25 else 1
	cam = { at = { (16 + tall * 0.8) * back, tall * 0.55 + 4 * back, -(deep + 8) - 5 * back }, look = { 0, tall * (if back > 1 then 0.75 else 0.45), -(deep + 5) }, fov = 48 }
end
if view == "loose" then
	cam = { at = { 17, 9, -(deep + 9) }, look = { 0, 3, -(deep + 1) }, fov = 48 }
end
local combo = AttackPose.get(id).combo
if combo and view ~= "loose" then -- wide enough for the whole way round
	local tall = toy.grid[2] * SCALE
	cam = if view == "free" then { at = { start.X + 15, 7, start.Z - 5 }, look = { start.X, 3.6, start.Z + 0.5 }, fov = 46 }
		else { at = { 21 + tall * 0.6, 9 + tall * 0.6, -(deep + 12) }, look = { 0, tall * 0.45, -1 }, fov = 34 }
	if inside then
		cam = { at = { 30 + tall * 0.5, 12 + tall * 0.6, -(deep + 26) }, look = { 0, tall * 0.4, -5 }, fov = 40 }
	end
end
if view == "idle" then
	cam = { at = { start.X + 5.5, 5, start.Z + 9.5 }, look = { start.X + 0.2, 3.7, start.Z + 2 }, fov = 40 }
end
Mock.workspace.CurrentCamera.CFrame = CF.lookAt(V.new(table.unpack(cam.at)), V.new(table.unpack(cam.look)))
local lens = Mock.workspace.CurrentCamera
if seen then
	-- Roblox's own camera, roughly: it stays behind the player and keeps looking the way it looked
	local filmed = Mock.now
	lens.CFrame = CF.lookAt(V.new(3, 6.5, 0) + start * 1.75, start + V.new(0, 1.5, 0))
	Mock.game:GetService("RunService"):BindToRenderStep("Player", 200, function()
		local way = lens.CFrame.LookVector
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local head = made.HumanoidRootPart.Position + V.new(0, 1.5, 0) + humanoid.CameraOffset
		-- SQUEEZE=1: from 2 to 5 seconds something behind the player pulls Roblox's camera in to their head
		local squeezed = process.env.SQUEEZE and Mock.now - filmed > 2 and Mock.now - filmed < 5
		lens.CFrame = CF.lookAt(head - way * (if squeezed then 0.6 else 13), head)
	end)
	CombatCam.init()
end
local ready, began = Mock.now + 0.35, Mock.now
local hits = 0
local SUB = 4
local FINAL, finished = 2, false
local report = { jumps = 0, hidden = 0, off = 0, edge = 0, far = 0, last = nil :: any, way = nil :: any, cuts = {}, turned = 0, view = nil :: any }
for frame = 1, math.floor(seconds * FPS) do
	for _ = 1, SUB do
		if (view == "final" or view == "finalbig") and not finished and Mock.now - began >= FINAL then
			finished = true
			if view == "finalbig" then -- a last blow that takes most of the toy with it, the busiest it gets
				local x, y, z = toyView:toVoxel(V.new(0, 3, -deep))
				local removed, fallen = toyView:carve(Cuts.pick(toyView.grid, info.cut, { x = x, y = y, z = z, fromX = x, fromZ = z - 1 },
					math.floor(toyView.grid.total * 0.7), info.shape, math.random))
				ToyPad.spill(session, removed, V.new(0, 3, -deep), { pieces = info.pieces, fling = 2.2 })
				ToyPad.spill(session, fallen, V.new(0, 3, -deep), { pieces = info.pieces, fling = 2.2, falls = true })
			end
			local at = toyView.cframe * V.new(0, toy.grid[2] * SCALE / 2, 0)
			session.padInfo.core, session.padInfo.unit = session.padInfo.core or 400, session.padInfo.unit or 1
			ToyPad.finish(session)
			get(client, "FinalSmash").play({ position = at, first = true })
		end
		if view ~= "idle" and Mock.now >= ready and not finished and Mock.now - began < (pick or seconds) - (if combo then 1.6 else 0.5) then
			ready = Mock.now + (if view == "free" then Tools.freeGap(info) + (if combo then 0 else 0.5) else math.max(info.interval, info.cooldown))
			hits += 1
			-- where a player would point: the near side, moving about a little
			local spots = { { 0, 3.4 }, { 0.8, 2.6 }, { -0.9, 4.2 }, { 0.3, 5.2 } }
			local spot = if info.interval < 0.3 and id ~= "nunchucks" then { 0, 3 } else spots[(hits - 1) % #spots + 1]
			if info.bare then
				spot = { spots[(hits - 1) % #spots + 1][1], 3.2 } -- level with the player, as AutoAim does
			end
			local near = deep
			for _, part in toyView.body:GetChildren() do
				local p, s = part.Position, part.Size / 2
				if math.abs(p.X - spot[1]) <= s.X and math.abs(p.Y - spot[2]) <= s.Y then
					near = math.min(near, p.Z - s.Z)
				end
			end
			local target, from = V.new(spot[1], spot[2], near), nil
			if combo and view == "free" then
				Attack.play(character, info, nil, 1, nil, hits - 1)
				continue
			elseif combo then
				target, from = comboSpot(BASE + hits - 1)
				if inside or seen then
					get(client, "PadEdge").keep(toyView.folder, info.interval + 0.3)
				end
			end
			if view == "free" then
				local spot_ = ({ { 0, 6 }, { -5, 4 }, { 4, 8 } })[(hits - 1) % 3 + 1]
				target = V.new(spot_[1], if info.kind == "void" then 3 else 0, spot_[2])
				get(client, "Facing").look(target, AttackPose.get(id).hit + Config.Attack.Face)
			end
			if far and seen then
				get(client, "Facing").look(target, AttackPose.get(id).hit + Config.Attack.Face)
			end
			Attack.play(character, info, target, 1, from, if combo then BASE + hits - 1 else nil)
			if seen then
				if combo then
					local spec, n = AttackPose.get(id).combo, BASE + hits - 1
					get(client, "Combos").side = function()
						return sideAt(n), Combo.coming(spec, n, PER_SIDE - 1 - (n - BASE) % PER_SIDE)
					end
				end
				CombatCam.strike(info, target, from, if combo then BASE + hits - 1 else nil, 1)
			end
			Mock.task.delay(AttackPose.get(id).hit, function()
				if info.delay > 0 then
					Attack.launch(character, info, target, info.delay, view == "free")
				end
				for bite = 1, if view == "free" then 0 else info.bites or 1 do
					Mock.task.delay(info.delay + (bite - 1) * (info.biteGap or 0), strike, target, from)
				end
			end)
		end
		Mock.step(1 / FPS / SUB, 1 / FPS / SUB)
		React.update()
		stepTweens()
		if screen then
			screen.update()
		end
		if pick and Mock.now - began > pick then
			-- round the toy, a little further out than its corner
			local t = Mock.now - began - pick
			local angle, far_ = -math.pi / 2 - t * 1.1, deep + 5.5
			local at = V.new(math.cos(angle) * far_, 3, math.sin(angle) * far_)
			made.HumanoidRootPart.CFrame = CF.lookAt(at, at + V.new(math.sin(angle), 0, -math.cos(angle)))
			if Loose.step(player, at, bag, Config.Debris.CollectRadius) > 0 and screen then
				screen.set(state)
			end
		end
		settle()
		followTrail()
		stream(1 / FPS / SUB)
	end
	for _, one in Mock.heard do
		table.insert(heard, { (frame - 1) / FPS, one.id, one.speed, one.volume or 1 })
	end
	table.clear(Mock.heard)
	parts, sheets = {}, {}
	for _, p in character:GetDescendants() do
		if p:IsA("BasePart") then
			putPart(p)
		end
	end
	for _, p in toyFolder:GetDescendants() do
		if p:IsA("BasePart") then
			putPart(p)
		end
	end
	local lamp = nil
	for _, folder in Mock.workspace:GetChildren() do
		if folder.Name == "Shot" then
			putPart(folder)
			local beam = folder:FindFirstChildOfClass("Beam")
			if beam then
				putSheet(folder, beam)
			end
			local light = folder:FindFirstChildOfClass("PointLight")
			if light then
				local at, c = folder.Position, light.Color
				lamp = { pos = { at.X, at.Y, at.Z }, color = { c.R, c.G, c.B }, bright = light.Brightness }
			end
		elseif folder.Name == "Flare" then
			local light = folder:FindFirstChildOfClass("PointLight")
			if light.Enabled then
				local spot, c = folder.Position, light.Color
				lamp = { pos = { spot.X, spot.Y - 3, spot.Z }, color = { c.R, c.G, c.B }, bright = light.Brightness }
			end
		elseif folder.Name == "Prop" or folder.Name == "Ghosts" then
			for _, p in folder:GetChildren() do
				putPart(p)
			end
		end
	end
	drawTrail()
	local dt = 1 / FPS
	local pictures = {}
	for i = #bits, 1, -1 do
		local b = bits[i]
		b.age += dt
		if b.age >= b.life then
			table.remove(bits, i)
			continue
		end
		b.velocity = (b.velocity + V.new(0, b.pull * dt, 0)) * math.exp(-b.drag * dt)
		b.at = if b.on then b.on() else b.at + b.velocity * dt
		local t, v = b.age / b.life, b.velocity
		table.insert(pictures, {
			b.sprite, round(b.at.X), round(b.at.Y), round(b.at.Z), round(along(b.size, t)), round(along(b.clear, t)), round(b.color.R), round(b.color.G), round(b.color.B),
			if b.light then 1 else 0, if b.flat then 2 elseif b.along then 1 else 0, round(b.turn + b.spin * b.age), round(v.X), round(v.Y), round(v.Z),
		})
	end
	local voxelFolder, tags = Mock.workspace:FindFirstChild("LooseVoxels"), {}
	if view == "final" or view == "finalbig" then
		get(client, "GlowBars").flush() -- in the game, client/Highlighter does this
	end
	local glows = Mock.workspace:FindFirstChild("VoxelGlow")
	for _, d in if (view == "final" or view == "finalbig") and glows then glows:GetChildren() else {} do
		if d.Position.Y < 500 then
			putPart(d)
		end
	end
	for _, d in voxelFolder:GetDescendants() do
		if d:IsA("BasePart") and d.Position.Y < 500 then
			putPart(d)
			local glow = d.Parent:FindFirstChildOfClass("Highlight")
			if glow and glow.Enabled then
				local c = glow.OutlineColor
				parts[#parts].outline = { round(c.R), round(c.G), round(c.B) }
			end
		elseif d.ClassName == "BillboardGui" and d.Enabled then
			local at = d.Adornee.Position + d.StudsOffsetWorldSpace
			local space, stack, rim = d:FindFirstChild("Space"), d:FindFirstChild("Stack"), d:FindFirstChild("Rim")
			local edge = rim:FindFirstChildOfClass("Frame").BackgroundColor3
			table.insert(tags, { at = { round(at.X), round(at.Y), round(at.Z) }, wide = round(d.Size.X.Scale), tall = round(d.Size.Y.Scale),
				value = d.Coins.Number.Text, space = if space.Visible then space.Number.Text else nil, stack = if stack.Visible then stack.Number.Text else nil,
				core = d.Core.Visible, rim = { math.round(edge.R * 255), math.round(edge.G * 255), math.round(edge.B * 255) } })
		end
	end
	-- hit numbers, and the blocks round a hit
	local struck, hitNumbers = Mock.workspace:FindFirstChild("Impacts"), {}
	for _, p in if struck then struck:GetChildren() else {} do
		if p:IsA("BasePart") and p.Position.Y < 500 then
			putPart(p)
		end
	end
	local function rgb(c): { number }
		return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
	end
	for _, n in Impact.shown() do
		local at, keys = n.spot, n.heat.Color.Keypoints
		table.insert(hitNumbers, { at = { round(at.X), round(at.Y), round(at.Z) }, up = n.body.Position.Y.Offset, scale = round(n.scale.Scale), lean = n.body.Rotation,
			clear = round(n.percent.TextTransparency), tall = n.tall, text = n.percent.Text, coins = if n.worth.Visible then n.coins.Text else nil,
			extra = if n.extra.Visible then n.extra.Text else nil, top = rgb(keys[1].Value), bottom = rgb(keys[#keys].Value), gold = rgb(Theme.Colors.gold), blue = rgb(Theme.Colors.blue) })
	end
	if screen then
		table.insert(screens, write.gui(screen.root))
	end
	if seen then
		local Shot, floor = get(shared, "CombatShot"), toyView.folder:GetAttribute("Floor") or toyView.cframe
		local function spot(at)
			return floor:PointToObjectSpace(at)
		end
		-- how it looks to the player: jumps, and frames in which they cannot see themselves
		local head = (Attack.from(character) or start) + V.new(0, 1.5, 0)
		local p, way = lens.CFrame:PointToObjectSpace(head), lens.CFrame.Position - head
		local block = Mock.workspace:Raycast(head, way * 0.98, { FilterDescendantsInstances = { character } })
		report.off += if p.Z > 0 or math.abs(p.Y / p.Z) > 0.7 or math.abs(p.X / p.Z) > 1.24 then 1 else 0
		-- clear of the health bar, the hotbar and the buttons at the side
		report.edge += if p.Z > 0 or p.Y / -p.Z > 0.36 or p.Y / -p.Z < -0.38 or math.abs(p.X / p.Z) > 0.75 then 1 else 0
		report.hidden += if (block and block.Instance:IsDescendantOf(toyView.folder)) or Shot.shaded(spot(head), spot(lens.CFrame.Position)) then 1 else 0
		report.far = math.max(report.far, way.Magnitude)
		local turned = if report.way then math.deg(math.acos(math.clamp(report.way:Dot((lens.CFrame.LookVector * V.new(1, 0, 1)).Unit), -1, 1))) else 0
		report.way = (lens.CFrame.LookVector * V.new(1, 0, 1)).Unit
		local swept = if report.view then math.deg(math.acos(math.clamp(report.view:Dot(lens.CFrame.LookVector), -1, 1))) else 0
		report.turned += if report.last and (lens.CFrame.Position - report.last).Magnitude > 4 then 0 else swept -- between jumps
		report.view = lens.CFrame.LookVector
		if report.last and (lens.CFrame.Position - report.last).Magnitude > 4 then
			table.insert(report.cuts, `{math.floor((lens.CFrame.Position - report.last).Magnitude)} studs {math.floor(turned)} deg {math.floor(lens.CFrame.Position.Y - report.last.Y)} up`)
		end
		report.jumps += if report.last and (lens.CFrame.Position - report.last).Magnitude > 4 then 1 else 0
		report.last = lens.CFrame.Position
		local at, look, up = lens.CFrame.Position, lens.CFrame.Position + lens.CFrame.LookVector * 10, lens.CFrame.UpVector
		cam = { at = { round(at.X), round(at.Y), round(at.Z) }, look = { round(look.X), round(look.Y), round(look.Z) },
			up = { round(up.X), round(up.Y), round(up.Z) }, fov = round(lens.FieldOfView) }
	end
	table.insert(lines, serde.encode("json", { parts = parts, cam = cam, sprites = pictures, lamp = lamp, tags = tags, numbers = hitNumbers, bands = bands, sheets = sheets }))
end
fs.writeFile(out, table.concat(lines, "\n"))
if soundsOut then
	fs.writeFile(soundsOut, serde.encode("json", heard))
end
if hudOut then
	local size = Mock.workspace.CurrentCamera.ViewportSize
	fs.writeFile(hudOut, serde.encode("json", { images = images, size = { size.X, size.Y }, fps = FPS, frames = screens }))
end
print(`{id}: {#lines} frames, {hits} swings`)
if seen then
	print(`camera: {report.jumps} jumps, player hidden in {report.hidden} frames, off screen in {report.off}, at the edge or under the HUD in {report.edge - report.off}, at most {math.floor(report.far)} studs away, turning {math.floor(report.turned / seconds)} degrees a second between jumps; {table.concat(report.cuts, ", ")}`)
end
process.exit(0)
