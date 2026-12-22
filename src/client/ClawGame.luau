-- The claw machine as the player sees it: toys in the pit, steering, the drop, the timing game, the
-- lift, the fall down the shaft, then the reveal. It reacts at once by applying the shared rules
-- (Shared/Claw) to the same numbers it sends; the server's answer is what counts.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Claw = require(Shared:WaitForChild("Claw"))
local Config = require(Shared:WaitForChild("Config"))
local DevFlags = require(Shared:WaitForChild("DevFlags"))
local GlowLooks = require(Shared:WaitForChild("GlowLooks"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))
local ClawThemes = require(Shared:WaitForChild("Models"):WaitForChild("ClawThemes"))

local ClawHud = require(script.Parent.ClawHud)
local Delivery = require(script.Parent.Delivery)
local CombatCam = require(script.Parent.CombatCam)
local Drift = require(script.Parent.Drift)
local Fx = require(script.Parent.Fx)
local Grips = require(script.Parent.Grips)
local Hud = require(script.Parent.Hud)
local Highlighter = require(script.Parent.Highlighter)
local Machine = require(script.Parent.Machine)
local Motion = require(script.Parent.Motion)
local Particles = require(script.Parent.Particles)
local Reveal = require(script.Parent.Reveal)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local ToyModel = require(script.Parent.ToyModel)

local K = Config.Claw
local OPEN, LOOSE, SHUT = 0.36, 0.2, 0.05 -- prong angles, in radians
local BEATS = { Perfect = "beat_perfect", Good = "beat_good", Miss = "beat_miss" }
local OPEN_WAIT = 2 -- seconds a paid game waits for the machine before the coins go back
local OVER_PIT = 1.4 -- studs of trolley travel per tick of the motor sound

local ClawGame = {}

local player = Players.LocalPlayer
local send: (string, any?) -> ()
local setFrozen: (boolean) -> ()

type Toy = any -- a ToyModel

local pit: any = nil -- what the server says is in the machine
local shown: { [number]: { prize: Claw.Prize, toy: Toy } } = {}
local pitHidden = false
local shownAt: CFrame? = nil -- where the machine stood for `shown`: a bigger room moves it
local folder: Folder? = nil
local game_: any = nil -- while playing
local opening: any = nil -- a game paid for, while the machine is not all here

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

local function shape(prize: Claw.Prize): Claw.Shape
	return Claw.shape(K, ToyModel.data(prize.id), prize.size)
end

-- A press belongs to the game if it began before the game ended. The weapon is back in the hand while
-- that finger is still down, and the won toy is right under it: see `spent`.
local AFTER = 0.3 -- seconds after the game, or after the finger is lifted, before a press may swing
local overAt = -math.huge
local pressed: { [any]: boolean } = {} -- the game's presses that are still down

local function pressOf(input: InputObject): any
	local kind = input.UserInputType
	return if kind == Enum.UserInputType.Touch then input elseif kind == Enum.UserInputType.MouseButton1 then kind else nil
end

local function watchPresses()
	UserInputService.InputBegan:Connect(function(input)
		local press = pressOf(input)
		if not press then
			return
		end
		-- the press that ends the game may be heard here just after it did
		if game_ or os.clock() - overAt < 0.05 then
			pressed[press] = true
		else
			table.clear(pressed) -- a new one: whatever was still held has been let go unheard
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local press = pressOf(input)
		if press and pressed[press] then
			pressed[press] = nil
			overAt = os.clock()
		end
	end)
end

-- whether a press now still belongs to a claw game, so it must not swing a weapon
function ClawGame.spent(): boolean
	return game_ ~= nil or os.clock() - overAt < AFTER or next(pressed) ~= nil
end

function ClawGame.playing(): boolean
	return game_ ~= nil
end

-- the pit ------------------------------------------------------------------------

local function clearPit()
	for _, slot in shown do
		slot.toy:destroy()
	end
	shown = {}
	shownAt = nil
end

local function standing(prize: Claw.Prize): CFrame
	return pit.origin * CFrame.new(prize.x, K.Floor + 0.07, prize.z) * CFrame.Angles(0, math.rad(prize.yaw), 0)
end

-- brings the toys on show in line with the server's list, `limit` toys at a time
local function fillPit(limit: number)
	if not pit then
		return
	end
	if shownAt ~= pit.origin then
		clearPit()
		shownAt = pit.origin
	end
	if not folder then
		local made = Instance.new("Folder")
		made.Name = "ClawToys"
		made.Parent = if pitHidden then nil else Workspace
		folder = made
	end
	for i, prize in pit.toys do
		local slot = shown[i]
		local same = slot and slot.prize.id == prize.id and slot.prize.x == prize.x and slot.prize.z == prize.z
		if not same then
			if limit <= 0 then
				return
			end
			limit -= 1
			if slot then
				slot.toy:destroy()
			end
			shown[i] = {
				prize = prize,
				toy = ToyModel.new(folder :: Folder, prize.id, shape(prize).scale, standing(prize), prize.trait, prize.size, "label"),
			}
		end
	end
end

function ClawGame.setPit(data: any)
	pit = data
end

-- the pit's toys are out of sight while the machine turns into its next stage
function ClawGame.showToys(on: boolean)
	pitHidden = not on
	if folder then
		folder.Parent = if on then Workspace else nil
	end
end

-- machine parts --------------------------------------------------------------------

local function partsOf(model: Instance, name: string): { BasePart }
	local out = {}
	local group = model:FindFirstChild(name)
	for _, part in if group then group:GetDescendants() else {} do
		if part:IsA("BasePart") then
			table.insert(out, part)
		end
	end
	return out
end

-- hidden for this player only, so the camera can look into the pit
local function hide(objects: { Instance }, hidden: boolean)
	for _, object in objects do
		if object:IsA("BasePart") or object:IsA("Decal") then
			(object :: any).LocalTransparencyModifier = if hidden then 1 else 0
		elseif object:IsA("SurfaceGui") then
			object.Enabled = not hidden
		end
	end
end

local function hideCharacters(g: any)
	for _, other in Players:GetPlayers() do
		local model = other.Character
		local root = model and model:FindFirstChild("HumanoidRootPart")
		if model and root and (root.Position - g.origin.Position).Magnitude < 24 then
			g.hiddenCharacters[model] = true
			hide(model:GetDescendants(), true)
		end
	end
end

local function rig(machine: Model, origin: CFrame): any
	local out = { swing = {}, prongs = {}, stick = {}, button = {}, rest = {}, parts = {}, frames = {} }
	local hub = CFrame.new(0, K.Hub, 0)
	for _, part in partsOf(machine, "Claw") do
		local offset = origin:ToObjectSpace(part.CFrame)
		out.rest[part] = part.CFrame
		local prong = tonumber(string.match(part.Name, "^Prong(%d)$"))
		if part.Name == "Bridge" then
			out.bridge, out.bridgeOffset = part, offset
		elseif part.Name == "Trolley" then
			out.trolley, out.trolleyOffset = part, offset
		elseif part.Name == "Cable" then
			out.cable, out.cableSize = part, part.Size
		elseif prong then
			local hinge = CFrame.Angles(0, math.rad(K.Prongs[prong]), 0) * CFrame.new(K.Hinge.r, K.Hinge.y, 0)
			table.insert(out.prongs, { part = part, hinge = hinge, offset = (hub * hinge):ToObjectSpace(offset) })
		else
			table.insert(out.swing, { part = part, offset = hub:ToObjectSpace(offset) })
		end
	end
	for _, name in { "Stick", "Button" } do
		for _, part in partsOf(machine, name) do
			out.rest[part] = part.CFrame
			table.insert(out[string.lower(name)], { part = part, offset = origin:ToObjectSpace(part.CFrame) })
		end
	end
	return out
end

-- the hub's position in the world
local function hubFrame(g: any): CFrame
	return g.origin * CFrame.new(g.x, K.Pivot, g.z) * CFrame.Angles(g.ax, 0, g.az) * CFrame.new(0, K.Hub - K.Pivot - g.lower, 0)
end

local function pose(g: any)
	local r = g.rig
	local n = 0
	local function put(part: BasePart, cframe: CFrame)
		n += 1
		r.parts[n], r.frames[n] = part, cframe
	end
	local hub = hubFrame(g)
	put(r.bridge, g.origin * CFrame.new(g.x, 0, 0) * r.bridgeOffset)
	put(r.trolley, g.origin * CFrame.new(g.x, 0, g.z) * r.trolleyOffset)
	local length = K.Pivot - K.Hub + g.lower
	r.cable.Size = Vector3.new(r.cableSize.X, length, r.cableSize.Z)
	put(r.cable, hub * CFrame.new(0, length / 2, 0))
	for _, item in r.swing do
		put(item.part, hub * item.offset)
	end
	for _, item in r.prongs do
		put(item.part, hub * item.hinge * CFrame.Angles(0, 0, g.prong) * item.offset)
	end
	local base = CFrame.new(K.Stick.x, K.Floor, K.Stick.z)
	local tilt = base * CFrame.Angles(g.stick.Y * 0.42, 0, -g.stick.X * 0.42) * base:Inverse()
	for _, item in r.stick do
		put(item.part, g.origin * tilt * item.offset)
	end
	for _, item in r.button do
		put(item.part, g.origin * CFrame.new(0, -0.22 * g.pressed, 0) * item.offset)
	end
	Workspace:BulkMoveTo(r.parts, r.frames, Enum.BulkMoveMode.FireCFrameChanged)
	if g.held then
		-- the toy hangs from the palm, tipped toward its heavy side
		local palm = CFrame.new(0, -K.PalmBelow, 0)
		g.held.toy:move(hub * palm * CFrame.Angles(g.tipX * g.sag, 0, g.tipZ * g.sag) * palm:Inverse() * g.held.offset)
	end
end

-- toys near the claw rock when it lands or pulls one out
local function rock(g: any, x: number, z: number, strength: number, except: number?)
	for i, slot in shown do
		local dx, dz = slot.prize.x - x, slot.prize.z - z
		local distance = math.sqrt(dx * dx + dz * dz)
		if i ~= except and distance < 2.9 and distance > 0.01 then
			g.rocking[i] = { t = 0, x = dz / distance, z = -dx / distance, size = strength * (1 - distance / 4) }
		end
	end
end

local function stepRocking(g: any, dt: number)
	for i, r in g.rocking do
		r.t += dt
		local slot = shown[i]
		local done = r.t > 0.9 or not slot
		local angle = if done then 0 else r.size * math.exp(-4 * r.t) * math.sin(r.t * 19)
		if slot and i ~= g.index then
			slot.toy:move(standing(slot.prize) * CFrame.Angles(r.x * angle, 0, r.z * angle))
		end
		if done then
			g.rocking[i] = nil
		end
	end
end

-- guides -------------------------------------------------------------------------------

-- a ring under the claw showing where it will land
local function reticle(): (Part, UIStroke)
	local part = Instance.new("Part")
	part.Name = "Reticle"
	part.Anchored, part.CanCollide, part.CanQuery, part.CastShadow = true, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(2.2, 0.05, 2.2)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	local circle = Instance.new("Frame")
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(0.5, 0.5)
	circle.Size = UDim2.fromScale(0.78, 0.78)
	circle.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = circle
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 9
	stroke.Parent = circle
	circle.Parent = gui
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(16, 16)
	dot.BorderSizePixel = 0
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	local round = corner:Clone()
	round.Parent = dot
	dot.Parent = gui
	gui.Parent = part
	part.Parent = folder
	return part, stroke
end

local function shapes(): { Claw.Shape }
	local out = {}
	for i, prize in pit.toys do
		out[i] = shape(prize)
	end
	return out
end

local function stepGuides(g: any)
	local index, distance = Claw.touch(K, pit.toys, g.shapes, g.x, g.z)
	local prize = index and pit.toys[index]
	local height = if index then g.shapes[index].height else 0
	g.ring.CFrame = g.origin * CFrame.new(g.x, K.Floor + height + 0.12, g.z)
	local aim = if index then Claw.aim(Economy, distance, g.level) else nil
	g.ringStroke.Color = if not aim then Theme.Colors.text elseif aim == "Perfect" then Theme.Colors.gold else Theme.Colors.green
	if index ~= g.over then
		g.over = index
		Highlighter.set("claw", if index and shown[index]
			then { model = shown[index].toy.body, colors = g.glow, priority = Highlighter.Priority.claw, speed = 0.6, strength = 0.3 }
			else nil)
		if index then
			Fx.play("claw_over")
		end
	end
	if aim == "Perfect" and g.wasAim ~= "Perfect" then
		Fx.play("claw_lined")
	end
	g.wasAim = aim
	ClawHud.aim(g.deadline - now(), if prize then Traits.title(ToyModel.data(prize.id).name, prize.trait, prize.size) else nil,
		if prize then math.floor(Economy.ToyTiers[g.tier].value * Economy.Worth * g.bonus * Traits.value(prize.trait, prize.size) + 0.5) else nil,
		if prize then Traits.oneIn(prize.trait, prize.size) else nil, prize and prize.trait, prize and prize.size)
end

-- camera -----------------------------------------------------------------------------------

-- moves toward a view given in the machine's space; quick to follow and safe to interrupt
local function view(g: any, eye: Vector3, look: Vector3, fov: number, rate: number)
	g.want = { eye = eye, look = look, fov = fov, rate = rate }
end

local function stepCamera(g: any, dt: number)
	local camera = Workspace.CurrentCamera
	local want = g.want
	local f = Motion.follow(want.rate, dt)
	g.eye, g.look = g.eye:Lerp(want.eye, f), g.look:Lerp(want.look, f)
	g.fov = Motion.lerp(g.fov, want.fov, f)
	g.shake *= math.exp(-9 * dt)
	local jolt = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * g.shake * Settings.get("shake")
	camera.CFrame = CFrame.lookAt(g.origin * (g.eye + jolt), g.origin * (g.look + jolt))
	camera.FieldOfView = g.fov
end

local function viewPit(g: any)
	view(g, Vector3.new(g.x * 0.1, 17.4, 9.6), Vector3.new(g.x * 0.08, 4.4, 1.35), 50, 6)
end

-- scenes -------------------------------------------------------------------------------------

-- runs one scene at a time; starting another stops the last
local function scene(g: any, run: () -> ())
	if g.thread then
		task.cancel(g.thread)
	end
	g.thread = task.spawn(function()
		run()
		g.thread = nil
	end)
end

local function phase(g: any, name: string)
	g.phase, g.since = name, os.clock()
end

-- the floating trait names, which would cover the claw at work
local function labels(on: boolean)
	for _, slot in shown do
		slot.toy:label(on)
	end
end

local function startAiming(g: any)
	phase(g, "aim")
	g.index, g.answer = nil, nil
	g.over, g.wasAim = nil, nil
	g.ring.Parent = folder
	labels(true)
	ClawHud.setAiming(true)
	viewPit(g)
end

local startReveal: (any) -> ()

-- the machine as it stands when nobody plays
local function putBack(g: any)
	for part, cframe in g.rig.rest do
		part.CFrame = cframe
	end
	g.rig.cable.Size = g.rig.cableSize
	hide(g.hidden, false)
end

-- the reveal has been read: the claw takes the toy to its place, then the game is over
local function deliver(g: any)
	if game_ ~= g then
		return
	end
	phase(g, "deliver")
	scene(g, function()
		Delivery.run(g.result, function()
			putBack(g)
		end, g.oldView)
		task.defer(ClawGame.leave)
	end)
end

local function stopTrail(g: any)
	if g.trail then
		g.trail:stop()
		g.trail = nil
	end
end

local function carry(g: any)
	phase(g, "carry")
	ClawHud.endGrip()
	local slot = shown[g.index]
	local prize = slot.prize
	g.held = { toy = slot.toy, offset = hubFrame(g):ToObjectSpace(slot.toy.cframe) }
	-- off-centre grabs hang crooked, weak squeezes a little more
	local dx, dz = prize.x - g.x, prize.z - g.z
	local loose = 0.18 + 0.14 * g.weak
	g.tipX, g.tipZ, g.sag = dz * loose, -dx * loose, 0
	-- the prongs take the strain
	Motion.over(0.16, function(t)
		g.lower = g.touchLower - 0.1 * math.sin(t * math.pi * 3)
		g.shake = math.max(g.shake, 0.05)
	end)
	rock(g, g.x, g.z, 0.22, g.index)
	Particles.play("grab", slot.toy.cframe.Position, { color = g.color, tier = g.tier })
	g.trail = Particles.attach("carry", slot.toy.parts[1], { color = g.color, trait = slot.prize.trait, scale = 0.6 })
	Fx.play("claw_grab")
	local from = g.lower
	Motion.over(K.LiftTime, function(t)
		g.lower = Motion.lerp(from, K.CarryLower, Motion.back(t))
		g.sag = Motion.back(math.min(1, t * 1.6))
		view(g, Vector3.new(g.x * 0.5, 15.2, 11), Vector3.new(g.x * 0.7, 6.8, g.z * 0.6), 50, 5)
		if math.floor(t * 9) ~= g.tick then
			g.tick = math.floor(t * 9)
			Fx.play("claw_lift", 1 + t)
		end
	end)
	ClawHud.tip(if UserInputService.TouchEnabled then "Tap to skip" else "Click to skip")
	-- across to the shaft; the sway comes from the trolley's own movement
	local x0, z0 = g.x, g.z
	local x1, z1 = K.Hole.x, K.Hole.z
	local distance = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
	Motion.over(math.max(0.45, distance * 1.35 / K.CarrySpeed), function(t)
		local s = Motion.smooth(t)
		g.x, g.z = Motion.lerp(x0, x1, s), Motion.lerp(z0, z1, s)
		if t < 0.55 then
			view(g, Vector3.new(g.x * 0.5, 15.2, 11), Vector3.new(g.x * 0.8, 6.4, g.z * 0.7), 50, 4)
		else
			view(g, Vector3.new(x1 * 0.8, 15.4, z1 + 5), Vector3.new(x1, 5, z1), 50, 4)
		end
	end)
	Motion.over(0.32, function() end)

	-- let go
	stopTrail(g)
	Fx.play("claw_open")
	local toy = g.held.toy
	local start = toy.cframe
	g.held = nil
	task.spawn(function()
		Motion.over(0.14, function(t)
			g.prong = Motion.lerp(SHUT, OPEN, t)
		end)
	end)
	view(g, Vector3.new(x1, 11.5, z1 + 1.1), Vector3.new(x1, 0, z1), 58, 7)
	local centre = g.origin * CFrame.new(x1, 0, z1)
	local landed = false
	local height = (g.origin:ToObjectSpace(start)).Position.Y
	local began = os.clock()
	Motion.over(0.56, function()
		local t = os.clock() - began
		local y = height - 34 * t * t
		local side = Motion.smooth(math.min(1, t / 0.24))
		local flat = Vector3.new(centre.Position.X, 0, centre.Position.Z)
		local at = Vector3.new(start.X, 0, start.Z):Lerp(flat, side)
		toy:move(CFrame.new(at + Vector3.new(0, g.origin.Y + y, 0)) * start.Rotation:Lerp(centre.Rotation, side)
			* CFrame.Angles(t * 0.9, t * 2.2, 0))
		if y < K.Floor and not landed then
			landed = true
			g.shake = 0.35
			Particles.play("drop", g.origin * Vector3.new(x1, K.Floor + 0.4, z1), { color = g.color, tier = g.tier })
			Fx.play("claw_prize")
			-- the camera goes in after it
			view(g, Vector3.new(x1, 1.6, z1 + 0.12), Vector3.new(x1, -8, z1), 82, 11)
		end
		ClawHud.cover(g.color, math.clamp((t - 0.42) / 0.14, 0, 1))
	end)
	toy.model.Parent = nil
	startReveal(g)
end

startReveal = function(g: any)
	phase(g, "reveal")
	g.held = nil
	ClawHud.endGrip()
	Reveal.fall(g.color, g.theme, g.tier, shown[g.index].prize)
	-- the server's word on the win normally arrives during the lift
	local waited = os.clock()
	while not g.result and os.clock() - waited < 6 do
		RunService.RenderStepped:Wait()
	end
	if not g.result then
		task.defer(ClawGame.leave)
		return
	end
	Reveal.hush()
	Reveal.show(g.result, false)
	phase(g, "done")
	Motion.over(K.AutoClose, function() end)
	task.defer(deliver, g)
end

-- skips ahead to the finished reveal
local function skipToReveal(g: any)
	if not g.result then
		return
	end
	phase(g, "done")
	stopTrail(g)
	scene(g, function()
		ClawHud.endGrip()
		g.held = nil
		if shown[g.index] then
			shown[g.index].toy.model.Parent = nil
		end
		Reveal.jump(g.color, g.theme, g.tier, shown[g.index].prize)
		Reveal.show(g.result, true)
		Motion.over(K.AutoClose, function() end)
		task.defer(deliver, g)
	end)
end

-- one result of the timing game: the claw bites harder with each good one
local function landBeat(g: any, i: number, count: number, result: string)
	if result == "Miss" then
		g.weak += 1 / count
		Fx.play("beat_miss")
	else
		Fx.play(if result == "Perfect" then "beat_perfect" else "beat_good", 1.12 ^ (i - 1))
	end
	-- the other games light up where the finger is, so nothing goes off behind them
	if g.answer.kind == "rings" then
		Particles.play(BEATS[result], shown[g.index].toy.cframe.Position + Vector3.new(0, 1, 0), { color = Grips.Colors[result], accent = g.color, scale = 0.7 })
	end
	g.shake = if result == "Perfect" then 0.22 else 0.1
	g.grip = Motion.lerp(LOOSE, SHUT, i / count)
	g.punch = 1
end

local steer: () -> Vector2

local function squeeze(g: any)
	phase(g, "squeeze")
	g.weak = 0
	local answer = g.answer
	Grips.announce(answer.kind, answer.count)
	while now() < Grips.shows(answer) do
		RunService.RenderStepped:Wait()
	end
	local toy = shown[g.index].toy
	Grips.start({
		answer = answer,
		at = toy.cframe.Position + Vector3.new(0, toy.height / 2, 0),
		color = g.color, level = g.level, perfect = g.perfect, good = g.good,
		send = function(payload)
			send("press", payload)
		end,
		steer = function()
			return steer()
		end,
		onBeat = function(i, count, result)
			landBeat(g, i, count, result)
		end,
	})
	while not Grips.done() do
		RunService.RenderStepped:Wait()
	end
	ClawHud.tip("")
	Motion.over(0.3, function() end)
	Grips.close()
	carry(g)
end

local function stepSqueeze(g: any, dt: number)
	-- each squeeze clamps past its mark, then eases back
	g.punch *= math.exp(-10 * dt)
	g.prong = g.grip - 0.09 * g.punch
	Grips.step(dt)
end

-- comes up with nothing and hands control back
local function missed(g: any)
	Fx.play("claw_missed")
	ClawHud.pop("NOTHING THERE!", Theme.Colors.blue, 1.1)
	Motion.over(0.16, function(t)
		g.prong = Motion.lerp(OPEN, SHUT, t)
	end)
	local from = g.lower
	Motion.over(K.DropTime * 0.8, function(t)
		g.lower = Motion.lerp(from, K.AimLower, Motion.smooth(t))
		g.prong = Motion.lerp(SHUT, OPEN, t)
	end)
	while now() < g.freeAt do
		RunService.RenderStepped:Wait()
	end
	startAiming(g)
end

-- the claw goes down at x, z, onto toy `index` or onto nothing
local function plunge(g: any, x: number, z: number, index: number?, at: number)
	g.index = index
	phase(g, "drop")
	Highlighter.set("claw", nil)
	g.ring.Parent = nil
	labels(false)
	ClawHud.setAiming(false)
	Fx.play("claw_lower")
	scene(g, function()
		local x0, z0, from = g.x, g.z, g.lower
		local height = if index then g.shapes[index].height else 0
		g.touchLower = Claw.reach(K, height)
		if index then
			view(g, Vector3.new(x * 0.62, 14.4, z + 7.6), Vector3.new(x * 0.96, 5, z), 44, 5)
		end
		local wound = 0.12 -- a small hop up before the plunge
		Motion.over(K.DropTime, function(t)
			local slide = Motion.smooth(math.min(1, t * 1.6))
			g.x, g.z = Motion.lerp(x0, x, slide), Motion.lerp(z0, z, slide)
			g.pressed = math.max(0, 1 - t * 2)
			g.prong = Motion.lerp(OPEN, OPEN + 0.05, t)
			local dive = math.max(0, (t - wound) / (1 - wound))
			g.lower = if t < wound then from - 0.35 * math.sin(t / wound * math.pi / 2)
				else Motion.lerp(from - 0.35, g.touchLower, Motion.into(dive))
		end)
		g.shake = 0.22
		if not index then
			missed(g)
			return
		end
		-- contact
		Fx.play("claw_touch")
		rock(g, g.x, g.z, 0.16, index)
		Fx.burst(shown[index].toy.cframe.Position + Vector3.new(0, height, 0), Theme.Colors.text, 8)
		Motion.over(0.18, function(t)
			g.prong = Motion.lerp(OPEN, LOOSE, Motion.out(t))
		end)
		g.grip, g.punch = LOOSE, 0
		-- the first ring needs the server's answer; without one the press never arrived
		while not g.answer do
			if now() > at + K.DropTime + K.FirstSqueeze then
				missed(g)
				return
			end
			RunService.RenderStepped:Wait()
		end
		local aim = g.answer.aim
		ClawHud.pop(if aim == "Perfect" then "DEAD CENTER!" elseif aim == "Good" then "NICE GRAB!" else "GOT AN EDGE!",
			if aim == "Perfect" then Theme.Colors.gold elseif aim == "Good" then Theme.Colors.green else Theme.Colors.blue, 0.6)
		squeeze(g)
	end)
end

-- the arrows are over or skipped: tells the server which were braced and goes down where they left it
local function settle(g: any)
	local at = now()
	local braces, x, z = Drift.finish()
	send("settle", { braces = braces, time = at })
	Drift.close()
	local index, _, slid = Claw.settle(K, pit.toys, g.shapes, x, z)
	if slid then
		x, z = pit.toys[index].x, pit.toys[index].z
	end
	plunge(g, x, z, index, at)
end

local function skipDrift(g: any)
	-- only once the cards are known, and never with the press that dropped the claw
	if g.phase == "drift" and g.dealt and os.clock() - g.since >= K.SkipAfter then
		settle(g)
	end
end

-- four random arrows push the claw before it goes down
local function drift(g: any, x: number, z: number)
	phase(g, "drift")
	g.dealt, g.toX, g.toZ = false, x, z
	ClawHud.setAiming(false)
	Fx.play("claw_lower")
	Drift.open({
		level = g.level, tier = g.tier, x = x, z = z,
		claw = function()
			return hubFrame(g).Position
		end,
		onPush = function(toX, toZ, card, fresh)
			g.toX, g.toZ = toX, toZ
			if fresh then
				g.shake = if card.gold then 0.4 else 0.25
				Fx.play("arrow_push", if card.gold then 0.75 else 1)
				Particles.play(if card.gold then "push_gold" else "push", hubFrame(g).Position, { color = Drift.color(card) })
			end
		end,
		onSkip = function()
			skipDrift(g)
		end,
	})
end

local function stepDrift(g: any, dt: number)
	local f = Motion.follow(K.Drift.Follow, dt)
	g.x, g.z = Motion.lerp(g.x, g.toX, f), Motion.lerp(g.z, g.toZ, f)
	g.pressed *= math.exp(-6 * dt)
	-- lower and further back than while aiming, to see the claw swing
	view(g, Vector3.new(g.x * 0.15 - 0.8, 15.6, 15), Vector3.new(g.x * 0.12 - 0.8, 6.6, 0.4), 52, 6)
	stepGuides(g)
	Drift.step()
	if not g.dealt and os.clock() - g.since > K.Drift.Lost then
		-- the drop never reached the server
		Drift.close()
		startAiming(g)
	elseif g.dealt and Drift.done() then
		settle(g)
	end
end

local function drop(g: any)
	local at = now()
	if g.phase ~= "aim" or at < g.freeAt then
		return
	end
	local x, z = Claw.limit(K, g.x, g.z)
	send("drop", { x = x, z = z, time = at })
	local index = Claw.touch(K, pit.toys, g.shapes, x, z)
	if not index and at >= g.deadline - K.LastCall then
		index = Claw.nearest(pit.toys, x, z)
		x, z = pit.toys[index].x, pit.toys[index].z
	end
	g.freeAt = at + K.DropTime * 2
	g.vx, g.vz, g.stick, g.pressed = 0, 0, Vector2.zero, 1
	if index then
		drift(g, x, z)
	else
		plunge(g, x, z, nil, at)
	end
end

-- input ---------------------------------------------------------------------------------------

local thumb = Vector2.zero

steer = function(): Vector2
	local move = ClawHud.pull()
	local function held(a: Enum.KeyCode, b: Enum.KeyCode): number
		return if UserInputService:IsKeyDown(a) or UserInputService:IsKeyDown(b) then 1 else 0
	end
	move += Vector2.new(
		held(Enum.KeyCode.D, Enum.KeyCode.Right) - held(Enum.KeyCode.A, Enum.KeyCode.Left),
		held(Enum.KeyCode.S, Enum.KeyCode.Down) - held(Enum.KeyCode.W, Enum.KeyCode.Up)
	)
	if thumb.Magnitude > 0.15 then
		move += Vector2.new(thumb.X, -thumb.Y)
	end
	return if move.Magnitude > 1 then move.Unit else move
end

-- any press that is not steering; `at` is where on the page, for a click or tap
local function press(at: Vector2?)
	local g = game_
	if not g then
		return
	end
	local settled = os.clock() - g.since >= K.SkipAfter
	if g.phase == "aim" then
		drop(g)
	elseif g.phase == "drift" then
		Drift.press()
	elseif g.phase == "squeeze" then
		Grips.press(at)
	elseif (g.phase == "carry" or g.phase == "reveal") and settled then
		skipToReveal(g)
	elseif g.phase == "done" and settled then
		if Reveal.finished() then
			deliver(g)
		else
			Reveal.finish()
		end
	elseif g.phase == "deliver" and os.clock() - g.since >= K.SkipAfter then
		ClawGame.leave()
	end
end

local function stepAim(g: any, dt: number)
	if g.deadline - now() <= 0 then
		drop(g)
		return
	end
	local input = steer()
	g.stick = g.stick:Lerp(input, Motion.follow(18, dt))
	local f = Motion.follow(K.Response, dt)
	g.vx = Motion.lerp(g.vx, input.X * K.Speed, f)
	g.vz = Motion.lerp(g.vz, input.Y * K.Speed, f)
	local x, z = Claw.limit(K, g.x + g.vx * dt, g.z + g.vz * dt)
	g.travel += math.abs(x - g.x) + math.abs(z - g.z)
	g.x, g.z = x, z
	if g.travel > OVER_PIT then
		g.travel = 0
		Fx.play("claw_motor")
	end
	viewPit(g)
	stepGuides(g)
end

-- the claw hangs from a cable: it lags behind the trolley and swings when it stops
local function stepSwing(g: any, dt: number)
	local vx, vz = (g.x - g.lastX) / dt, (g.z - g.lastZ) / dt
	local ax, az = (vx - g.lastVx) / dt, (vz - g.lastVz) / dt
	g.lastX, g.lastZ, g.lastVx, g.lastVz = g.x, g.z, vx, vz
	local calm = if g.phase == "drop" or g.phase == "squeeze" then 14 else 2.4
	local push = 0.05
	g.sx += (-24 * g.ax - calm * g.sx + push * math.clamp(az, -60, 60)) * dt
	g.sz += (-24 * g.az - calm * g.sz - push * math.clamp(ax, -60, 60)) * dt
	g.ax = math.clamp(g.ax + g.sx * dt, -0.3, 0.3)
	g.az = math.clamp(g.az + g.sz * dt, -0.3, 0.3)
end

-- start and stop ---------------------------------------------------------------------------------

local function whole(): Model?
	return pit and Machine.whole(pit.room)
end

local function open(data: any, machine: Model)
	fillPit(math.huge)
	CombatCam.stop()
	local origin: CFrame = pit.origin
	local camera = Workspace.CurrentCamera
	local info = Rarity.Info[Economy.ToyTiers[data.tier].rarity]
	local machineTheme = ClawThemes[Economy.ToyTiers[data.tier].rarity]
	local hidden = {}
	for _, name in { "Top", "Front" } do
		local group = machine:FindFirstChild(name)
		for _, d in if group then group:GetDescendants() else {} do
			table.insert(hidden, d)
		end
	end
	local look = origin:PointToObjectSpace(camera.CFrame.Position + camera.CFrame.LookVector * 12)
	local g: any = {
		origin = origin, rig = rig(machine, origin), hidden = hidden, hiddenCharacters = {}, nextHide = 0,
		tier = data.tier, level = data.level, bonus = data.bonus or 1, perfect = data.perfect, good = data.good,
		color = rgb(info.trim), theme = machineTheme, deadline = data.deadline, freeAt = 0,
		shapes = shapes(), rocking = {},
		x = K.Hole.x, z = K.Hole.z, vx = 0, vz = 0, lower = K.AimLower, prong = OPEN, travel = 0,
		lastX = K.Hole.x, lastZ = K.Hole.z, lastVx = 0, lastVz = 0, ax = 0, az = 0, sx = 0, sz = 0,
		stick = Vector2.zero, pressed = 0, shake = 0, weak = 0, grip = LOOSE, punch = 0, sag = 0, tipX = 0, tipZ = 0,
		eye = origin:PointToObjectSpace(camera.CFrame.Position), look = look, fov = camera.FieldOfView or 70,
		oldFov = camera.FieldOfView or 70, oldView = camera.CFrame,
	}
	game_ = g
	Delivery.hold()
	g.ring, g.ringStroke = reticle()
	g.glow = GlowLooks.dim(g.color) -- the toy under the claw, in its rarity
	hide(hidden, true)
	setFrozen(true)
	ProximityPromptService.Enabled = false
	Hud.setBusy(true)
	camera.CameraType = Enum.CameraType.Scriptable
	local page, compact, scale = Hud.stage()
	ClawHud.open(page, compact, scale, Economy.ToyTiers[data.tier].rarity, g.color, press, press)
	ContextActionService:BindActionAtPriority("Claw", function(_, inputState, input)
		if inputState == Enum.UserInputState.Begin then
			local key = if input then input.KeyCode else Enum.KeyCode.Space
			Grips.button(key)
			-- the other pad buttons only answer the circles
			if key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonA then
				press()
			elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonB then
				skipDrift(g)
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.F, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY)
	Fx.play("claw_start")
	startAiming(g)
end

-- the server has taken the fee: open the game, or say that it cannot be shown to get the fee back
function ClawGame.start(data: any)
	if game_ then
		send("noshow")
		return
	end
	opening = data
	local began = os.clock()
	local machine = whole()
	while not machine and os.clock() - began < OPEN_WAIT do
		RunService.RenderStepped:Wait()
		if opening ~= data then
			return -- called off meanwhile
		end
		machine = whole()
	end
	opening = nil
	if machine then
		open(data, machine)
	else
		send("noshow")
	end
end

function ClawGame.leave()
	opening = nil
	local g = game_
	if not g then
		return
	end
	game_, overAt = nil, os.clock()
	if g.thread then
		task.cancel(g.thread)
	end
	ContextActionService:UnbindAction("Claw")
	stopTrail(g)
	Drift.close()
	Grips.close()
	Delivery.stop()
	send("seen")
	Reveal.close()
	ClawHud.close()
	Hud.setBusy(false)
	g.ring:Destroy()
	Highlighter.set("claw", nil)
	putBack(g)
	for model in g.hiddenCharacters do
		if model.Parent then
			hide(model:GetDescendants(), false)
		end
	end
	-- the won toy's spot is refilled from the server's new list; anything knocked stands up again
	if g.index and shown[g.index] and (g.result or g.held) then
		shown[g.index].toy:destroy()
		shown[g.index] = nil
	end
	labels(true)
	for i in g.rocking do
		if shown[i] then
			shown[i].toy:move(standing(shown[i].prize))
		end
	end
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = g.oldFov
	camera.CameraType = Enum.CameraType.Custom
	ProximityPromptService.Enabled = true
	setFrozen(false)
end

-- server messages -----------------------------------------------------------------------------------

function ClawGame.onDrift(data: any)
	local g = game_
	if g and g.phase == "drift" then
		g.dealt = true
		Drift.deal(data.cards, data.hits)
	end
end

function ClawGame.onGrab(data: any)
	local g = game_
	if g then
		g.answer = data
		g.index = data.index
	end
end

function ClawGame.onEmpty(data: any)
	if game_ then
		game_.deadline = data.deadline
	end
end

function ClawGame.onResult(data: any)
	if game_ then
		game_.result = data
		if DevFlags.skip("cutscenes") then
			task.defer(ClawGame.leave) -- a Studio test: the toy is won, so skip the show
		end
	end
end

-- the player or the camera is close enough to see the toys; the title screen's tour moves only the camera
local function inView(at: Vector3): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return (Workspace.CurrentCamera.CFrame.Position - at).Magnitude < K.IdleRange
		or (root ~= nil and (root.Position - at).Magnitude < K.IdleRange)
end

function ClawGame.update(dt: number)
	dt = math.clamp(dt, 1 / 240, 1 / 20)
	local g = game_
	if not g then
		if pit and Machine.find(pit.room) and inView(pit.origin.Position) then
			fillPit(1)
		elseif next(shown) then
			clearPit()
		end
		return
	end
	if os.clock() > g.nextHide then
		g.nextHide = os.clock() + 0.25
		hideCharacters(g)
	end
	if g.phase == "reveal" or g.phase == "done" then
		Reveal.update(dt)
		return
	end
	if g.phase == "deliver" then
		if Delivery.inRoom() then
			Delivery.update()
		else
			Reveal.update(dt)
		end
		return
	end
	if g.phase == "aim" then
		stepAim(g, dt)
	elseif g.phase == "drift" then
		stepDrift(g, dt)
	elseif g.phase == "squeeze" then
		stepSqueeze(g, dt)
	end
	stepSwing(g, dt)
	pose(g)
	stepRocking(g, dt)
	stepCamera(g, dt)
end

function ClawGame.init(sender: (string, any?) -> (), freeze: (boolean) -> ())
	send, setFrozen = sender, freeze
	watchPresses()
	Hud.setClawReady(function()
		return whole() ~= nil
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			thumb = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
end

return ClawGame
