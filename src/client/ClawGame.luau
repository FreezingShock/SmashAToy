-- The claw machine as the player sees it: toys in the pit, picking one, the trip to it, the cards, the
-- lift, the reveal in its hand, then the fall down the hole. It reacts at once by applying the shared rules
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
local Layout = require(Shared:WaitForChild("MapLayout"))
local DevFlags = require(Shared:WaitForChild("DevFlags"))
local GlowLooks = require(Shared:WaitForChild("GlowLooks"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rules = require(Shared:WaitForChild("Drift"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))
local ClawThemes = require(Shared:WaitForChild("Models"):WaitForChild("ClawThemes"))

local ClawIdle = require(script.Parent.ClawIdle)
local ClawHeld = require(script.Parent.ClawHeld)
local ClawHud = require(script.Parent.ClawHud)
local ClawPick = require(script.Parent.ClawPick)
local ClawReveal = require(script.Parent.ClawReveal)
local ClawTally = require(script.Parent.ClawTally)
local ClawRig = require(script.Parent.ClawRig)
local ClawStage = require(script.Parent.ClawStage)
local Delivery = require(script.Parent.Delivery)
local CombatCam = require(script.Parent.CombatCam)
local Drift = require(script.Parent.Drift)
local CannonGame = require(script.Parent.CannonGame)
local ChuteGame = require(script.Parent.ChuteGame)
local DropGame = require(script.Parent.DropGame)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Highlighter = require(script.Parent.Highlighter)
local Insert = require(script.Parent.Insert)
local Machine = require(script.Parent.Machine)
local Motion = require(script.Parent.Motion)
local Particles = require(script.Parent.Particles)
local Peek = require(script.Parent.Peek)
local PlayStage = require(script.Parent.PlayStage)
local Sight = require(script.Parent.Sight)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local ToyModel = require(script.Parent.ToyModel)
local Unbuilt = require(script.Parent.Unbuilt)

local K = Config.Claw
local CHEER = 14 -- seconds the machine is happy about a win: still so when the player looks back at it
local OPEN_WAIT = 2 -- seconds a paid game waits for the machine before the coins go back
local OVER_PIT = 1.4 -- studs of trolley travel per tick of the motor sound

local hide, view = PlayStage.hide, PlayStage.view
local OPEN, SHUT, hubFrame, pose = ClawRig.Open, ClawRig.Shut, ClawRig.hub, ClawRig.pose
local hideCharacters, stepCamera = PlayStage.hideCharacters, PlayStage.stepCamera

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
local grab: (any, number?) -> ()

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

local function shape(prize: Claw.Prize): Claw.Shape
	return Claw.shape(K, ToyModel.data(prize.id), prize.size)
end

-- true during Toy Drop and the Toy Cannon as well: whatever stays out of the claw's way stays out of theirs
function ClawGame.playing(): boolean
	return game_ ~= nil or DropGame.playing() or CannonGame.playing() or ChuteGame.playing()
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
		local same = slot
			and slot.prize.id == prize.id
			and slot.prize.x == prize.x
			and slot.prize.z == prize.z
			and slot.prize.trait == prize.trait
			and slot.prize.new == prize.new
		if same then
			slot.prize = prize
		else
			if limit <= 0 then
				return
			end
			limit -= 1
			if slot then
				slot.toy:destroy()
			end
			shown[i] = {
				prize = prize,
				toy = ToyModel.new(
					folder :: Folder,
					prize.id,
					shape(prize).scale,
					standing(prize),
					prize.trait,
					prize.size,
					"label",
					2.1,
					true
				),
			}
			local rarity = prize.rarity or pit.tier
			if rarity ~= pit.tier or prize.new then
				shown[i].toy:base(rgb(Rarity.Info[Economy.toy(rarity).rarity].trim), if prize.new then 2.3 else 1.9)
			end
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
	stroke.Color = Theme.Colors.text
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

local LANDED, LANDED_FIRST = 0.3, 0.6 -- seconds the camera stays on a toy that has landed on the pad
local FAR_ZOOM, NEAR_ZOOM = 22, 16 -- studs: past the first, a first play's end is brought in to the second
local SHADE = 0.6 -- how dark the other toys go in a new player's first play

local spotlight: { Part } = {} -- the gold column and floor disc over that one toy

local function beam(at: Vector3, high: number, wide: number, see: number)
	local part = Instance.new("Part")
	part.Name, part.Shape = "Spot", Enum.PartType.Cylinder
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Size = Vector3.new(high, wide, wide)
	part.Color, part.Material, part.Transparency = Theme.Colors.gold, Enum.Material.Neon, see
	part.CFrame = CFrame.new(at + Vector3.new(0, high / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	part.Parent = folder
	table.insert(spotlight, part)
end

-- every toy but `index` steps back into the dark and a spotlight stands on that one; nil brings all of them up again
local function shade(index: number?)
	for _, part in spotlight do
		part:Destroy()
	end
	table.clear(spotlight)
	if index and shown[index] then
		local at = shown[index].toy.cframe.Position
		beam(at, 0.12, 3, 0.15)
		beam(at, 7, 2.6, 0.82)
	end
	for i, slot in shown do
		slot.toy:shade(if index and i ~= index then SHADE else 0)
	end
end

-- lights toy `index` as the one the claw is for, or nothing
local function light(g: any, index: number?)
	if index == g.over then
		return
	end
	for _, i in { g.over or false, index or false } :: { any } do
		if i and shown[i] then
			shown[i].toy:focus(i == index)
		end
	end
	g.over = index
	-- the first play has one toy to see: in gold at full strength, with the rest dark
	local only = g.first and g.phase == "aim"
	shade(if only then index else nil)
	Highlighter.set(
		"claw",
		if index and shown[index]
			then {
				model = shown[index].toy.body,
				colors = if only then GlowLooks.of(Theme.Colors.gold) else g.glow,
				priority = Highlighter.Priority.claw,
				speed = if only then 1.2 else 0.6,
				strength = if only then 1 else 0.3,
			}
			else nil
	)
end

-- the coins a whole toy sells for, as the reveal says it when the dice change nothing
local function worth(g: any, prize: Claw.Prize): number
	local state = Hud.state()
	return Economy.toy(prize.rarity or g.tier).value
		* Economy.Worth
		* g.bonus
		* Traits.value(prize.trait, prize.size)
		* (if state then state.sellRate or 1 else 1)
end

-- a ring on toy `index`, `wide` studs across
local function circle(g: any, ring: Part, index: number, wide: number)
	local prize = g.toys[index]
	ring.Size = Vector3.new(wide, 0.05, wide)
	ring.CFrame = g.origin * CFrame.new(prize.x, K.Floor + g.shapes[index].height + 0.12, prize.z)
end

-- everything the panel and the medals say of toy `index`, looked up once for each
local function ranks(g: any): { number }
	if not g.ranks then
		local order = {}
		for i in g.toys do
			order[i] = i
		end
		table.sort(order, function(a, b)
			local x, y = worth(g, g.toys[a]), worth(g, g.toys[b])
			return if x == y then a < b else x > y
		end)
		g.ranks = {}
		for place, i in order do
			g.ranks[i] = place
		end
	end
	return g.ranks
end

-- the toy that pays the most
local function best(g: any): number
	return Claw.favorite(Economy, g.toys, g.tier)
end

local function shares(g: any): { number }
	if not g.odds[g.picked] then
		g.odds[g.picked] = Claw.call(K, Economy, g.toys, g.tier, g.picked, Rules.luck(Economy, g.dice))
	end
	return g.odds[g.picked]
end

-- the panel of the lit toy with its chance, and the medals over the best three
local function show(g: any)
	local page, compact, scale = ClawHud.page()
	if not page then
		return
	end
	local layer = page:FindFirstChild("Aim") :: Frame
	g.panel = g.panel or ClawPick.panel(layer, compact, g.first)
	g.marks = g.marks or ClawPick.marks(layer, compact)
	if not g.first then
		ClawHud.price(g.price)
	end
	local prize, odds, place = g.toys[g.picked], shares(g), ranks(g)
	g.panel({
		key = `{g.picked}`,
		title = Traits.title(ToyModel.data(prize.id).name, prize.trait, prize.size),
		tier = prize.rarity or g.tier,
		trait = prize.trait,
		size = prize.size,
		worth = math.floor(worth(g, prize) + 1e-6),
		place = place[g.picked],
		chance = odds[g.picked],
	})
	local marks = {}
	for i, toy in g.toys do
		local point = Workspace.CurrentCamera:WorldToScreenPoint(
			g.origin * Vector3.new(toy.x, K.Floor + g.shapes[i].height + 0.35, toy.z)
		)
		local foot = Workspace.CurrentCamera:WorldToScreenPoint(g.origin * Vector3.new(toy.x, K.Floor + 0.1, toy.z + 0.95))
		-- a first play has one toy to see
		marks[i] = {
			at = Vector2.new(point.X, point.Y) - page.AbsolutePosition,
			place = if g.first and i ~= g.picked then 99 else place[i],
			picked = i == g.picked,
			worth = math.floor(worth(g, toy) + 1e-6),
			tier = toy.rarity or g.tier,
			chance = if g.first then nil else odds[i],
			foot = Vector2.new(foot.X, foot.Y) - page.AbsolutePosition,
		}
	end
	g.marks(marks, scale)
end

-- the ring breathes on the picked toy
local function stepGuides(g: any)
	circle(g, g.ring, g.picked, 2.3 + 0.18 * math.sin(os.clock() * 6))
	g.ringStroke.Color = Theme.Colors.gold
	light(g, g.picked)
	show(g)
end

-- camera -----------------------------------------------------------------------------------

local function viewPit(g: any)
	-- leans after the claw, or it would leave the top of the screen over the back row
	local _, compact = ClawHud.page()
	-- a phone is closer in, with the toys over the panel: they are what there is to choose from
	view(
		g,
		Vector3.new(g.x * 0.1, 16.6, 9.4),
		Vector3.new(g.x * 0.08, 4.4, (if compact then 1.65 else 1.0) + math.min(g.z, 0) * 0.2),
		if compact then 39 else 46,
		6
	)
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
	g.index, g.answer, g.dealing = nil, nil, nil
	g.over = nil
	g.picked = best(g)
	g.ring.Parent = folder
	labels(g.first) -- else the plates over the toys show their traits
	ClawHud.setAiming(true)
	if g.golden then
		ClawHud.pop("LUCKY PLAY! BETTER TOYS", Theme.Colors.gold, 1.6)
		Fx.play("card_stamp")
	end
	viewPit(g)
end

local play: (any) -> ()

-- the machine as it stands when nobody plays
local function putBack(g: any)
	ClawRig.rest(g)
	hide(g.hidden, false)
end

-- A toy that lands on the pad is the next thing to smash, so every such play ends at the pad's edge, a swing from
-- it. From the machine no view was sure to show it: the claw stands behind the player and signs stand between.
local function endAtPad(g: any, root: BasePart, pad: Vector3)
	local spot = Delivery.standing(Layout.smashBay.padSize / 2 + Config.Attack.Edge)
	if not spot then
		return
	end
	root.CFrame = spot
	root.AssemblyLinearVelocity = Vector3.zero
	g.oldView = CFrame.lookAt(spot.Position + Vector3.new(0, 6, 0), pad + Vector3.new(0, 3, 0))
	-- zoomed far out, the camera would stand outside the Arcade with a wall over the toy
	if g.oldZoom > FAR_ZOOM then
		local last = math.huge
		Sight.closer(NEAR_ZOOM, g.oldZoom, function(): boolean
			local state = Hud.state()
			local toy = state and state.toy
			local left = toy and toy.left or 0
			local same = left > 0 and left <= last -- it is still the toy that was won
			last = left
			return same and (root.Position - pad).Magnitude < 30
		end)
	end
end

-- the claw has let go of it: the machine takes the toy to its place, then the game is over
local function deliver(g: any)
	if game_ ~= g then
		return
	end
	phase(g, "deliver")
	scene(g, function()
		local landed = Delivery.run(g.result, function()
			putBack(g)
		end, g.oldView, g.first)
		if landed then
			-- it is on the pad: a beat on it, then the player's own view comes back facing it, ready to smash
			local pad = Delivery.pad()
			if pad then
				Particles.play("drop", pad + Vector3.new(0, 0.5, 0), { color = g.color, tier = g.tier })
				Fx.play("claw_prize")
				Motion.over(if g.first then LANDED_FIRST else LANDED, function() end)
			end
			g.oldView = Workspace.CurrentCamera.CFrame
			local body = Players.LocalPlayer.Character
			local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
			if pad and root then
				endAtPad(g, root, pad)
			end
		end
		local first = g.first
		task.defer(function()
			ClawGame.leave()
			if first and landed then
				Hud.banner({ kind = "smashIt", sub = "Click or tap your new toy", seconds = 1.6 })
			end
		end)
	end)
end

-- the play ------------------------------------------------------------------------------------------
-- GRAB, then nothing more to press: a light runs over the toys and stops on one, the claw slams onto it and brings it
-- up to the camera, the dice hit it and its price climbs, and it is off to the pad. One scene, one toy, one number.

local DIM = 0.55 -- how dark the toys are that the light is not on
local LENS = { x = 0.9, z = 1.1, lower = 2.1 } -- where the toy hangs before the camera, and how low the claw: the middle of the window

local function lamp(name: string, high: number, wide: number, see: number): Part
	local part = Instance.new("Part")
	part.Name, part.Shape = name, Enum.PartType.Cylinder
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Size = Vector3.new(high, wide, wide)
	part.Material, part.Transparency = Enum.Material.Neon, see
	part.Parent = folder
	return part
end

local TRAIL = { 0.05, 0.62, 0.84 } -- how clear the disc is under the toy the light is on, and under the last two

-- the light stands on toy `index` in `color`; the two before it go on glowing a little
local function shine(g: any, index: number, color: Color3)
	if not g.lamps then
		g.lamps = { lamp("Spot", 9, 2.3, 0.86) }
		for i, see in TRAIL do
			g.lamps[i + 1] = lamp("Spot", 0.14, 2.9 - 0.2 * i, see)
		end
	end
	g.trail = g.trail or {}
	table.insert(g.trail, 1, { index = index, color = color })
	g.trail[#TRAIL + 1] = nil
	for i, part in g.lamps do
		local one = g.trail[math.max(1, i - 1)]
		part.Parent = if one then folder else nil
		if one then
			local at = shown[one.index].toy.cframe.Position
			part.Color = one.color
			part.CFrame = CFrame.new(at.X, g.origin.Y + K.Floor + (if i == 1 then 4.5 else 0.1), at.Z)
				* CFrame.Angles(0, 0, math.pi / 2)
		end
	end
end

local function dark(g: any)
	for _, part in g.lamps or {} do
		part:Destroy()
	end
	g.lamps, g.trail = nil, nil
	if g.stage then
		g.stage.destroy()
		g.stage = nil
	end
	if g.key then
		g.key:Destroy()
		g.key = nil
	end
end

local function colorOf(prize: Claw.Prize, own: number): Color3
	return rgb(Rarity.Info[Economy.toy(prize.rarity or own).rarity].trim)
end

-- the light jumps to toy `index`: the one before goes dark again, this one hops
local function hopTo(g: any, index: number, step: number)
	local before = g.lit
	if before and before ~= index then
		local older = g.trail and g.trail[2]
		if older and older.index ~= index then
			shown[older.index].toy:shade(DIM)
		end
		shown[before].toy:shade(DIM * 0.55)
		shown[before].toy:move(standing(shown[before].prize))
	end
	g.lit, g.litAt = index, os.clock()
	shown[index].toy:shade(0)
	shine(g, index, colorOf(shown[index].prize, g.tier))
	Fx.play("claw_over", 0.8 + step * 0.06)
end

-- how long something takes: after a press everything is quicker, and nothing is left out
local function haste(g: any, seconds: number): number
	return seconds * (if g.hurried then K.Chase.Hurry else 1)
end

-- one frame of the light's show, `t` of the way through: the lit toy jumps once, and the camera comes closer
local function follow(g: any, t: number)
	local f = math.clamp((os.clock() - g.litAt) / 0.16, 0, 1)
	shown[g.lit].toy:move(standing(shown[g.lit].prize) + Vector3.new(0, 0.45 * math.sin(f * math.pi), 0))
	view(g, Vector3.new(g.x * 0.12, 16.4 - 2.4 * t, 10 + 1.2 * t), Vector3.new(g.x * 0.14, 4.6, 0.6), 50 - 7 * t, 6)
	RunService.RenderStepped:Wait()
end

-- The light starts on the called toy, flickers over those next to it, then wanders from toy to neighbor, slower and slower,
-- until it stops. The server rolled where, and the way there.
local function chase(g: any)
	local pace = K.Chase
	for _, slot in shown do
		slot.toy:shade(DIM)
	end
	hopTo(g, g.picked, 0)
	local near, began, n = Claw.beside(K)[g.picked], os.clock(), 0
	while not g.dealing or os.clock() - began < haste(g, pace.Scatter) do
		if os.clock() - began > K.Drift.Lost then
			task.defer(ClawGame.leave)
			return
		end
		if os.clock() - began >= n * pace.Scatter / #near then
			local slot = shown[near[n % #near + 1]]
			slot.toy:shade(0.1)
			Particles.play("push", slot.toy.cframe.Position + Vector3.new(0, 0.6, 0), { color = colorOf(slot.prize, g.tier), scale = 0.4 })
			task.delay(0.12, function()
				if game_ == g and g.phase == "chase" and shown[g.lit] and slot.prize ~= shown[g.lit].prize then
					slot.toy:shade(DIM)
				end
			end)
			n += 1
		end
		follow(g, 0)
	end
	local hops = Claw.hops(K)
	began = os.clock()
	for step, index in g.dealing.path do
		while os.clock() - began < haste(g, hops[step]) do
			follow(g, (os.clock() - began) / haste(g, pace.Time))
		end
		hopTo(g, index, step)
	end
	local index = g.dealing.lit
	g.index = index
	-- it stands: everything stops for a breath
	local prize = shown[index].prize
	local color = colorOf(prize, g.tier)
	g.called = index == g.picked
	shown[index].toy:move(standing(prize))
	g.shake = 0.3
	Particles.play(
		if g.called then "beat_perfect" else "beat_good",
		shown[index].toy.cframe.Position + Vector3.new(0, 1, 0),
		{ color = if g.called then Theme.Colors.gold else color, accent = color }
	)
	Fx.play(if g.called then "beat_perfect" else "claw_lined")
	ClawHud.pop(
		if g.called then "YOUR PICK!" else string.upper(ToyModel.data(prize.id).name) .. "!",
		if g.called then Theme.Colors.gold else color:Lerp(Theme.Colors.text, 0.3),
		haste(g, pace.Hold + pace.Slam)
	)
	Motion.over(haste(g, pace.Hold), function(t)
		view(g, Vector3.new(prize.x * 0.45, 12.6, prize.z + 9.4), Vector3.new(prize.x * 0.9, 5, prize.z), 40 - 3 * t, 9)
	end)
end

-- the claw's hand is on the toy: from here on it is ClawHeld's
local function takes(g: any): any
	local slot = shown[g.index]
	slot.toy:label(false)
	slot.toy:unbase()
	return ClawHeld.new(g, slot.toy, { id = slot.prize.id, trait = slot.prize.trait, size = slot.prize.size }, hubFrame(g))
end

local function slam(g: any)
	local prize = shown[g.index].prize
	local from, height = g.lower, g.shapes[g.index].height
	g.touchLower = Claw.reach(K, height)
	Fx.play("claw_lower")
	Motion.over(haste(g, K.Chase.Slam * 0.62), function(t)
		g.x, g.z, g.goX, g.goZ = Motion.lerp(g.x, prize.x, t), Motion.lerp(g.z, prize.z, t), 0, 0
		g.lower = Motion.lerp(from, g.touchLower, Motion.into(t))
	end)
	g.shake = 0.6
	Fx.play("claw_touch")
	Fx.play("claw_grab")
	rock(g, prize.x, prize.z, 0.4, g.index)
	Particles.play("grab", shown[g.index].toy.cframe.Position, { color = colorOf(prize, g.tier), tier = g.tier })
	g.hand = takes(g)
	local open = g.prong
	Motion.over(haste(g, K.Chase.Slam * 0.38), function(t)
		g.prong = Motion.lerp(open, SHUT, Motion.back(t))
	end)
end

local STAGE_AT = 7.4 -- studs: once the toy is this near the camera, everything behind it goes dark

-- where the camera looks at the held toy, in the machine's space
local function lens(g: any, close: number)
	if g.hand.front >= 1 then
		g.z = LENS.z - g.hand:out() -- the toy keeps its place however large it gets, the claw makes room behind it
	end
	local tall = g.hand.toy.height
	local y = K.Hub - LENS.lower + g.hand.offset.Y + tall * 0.5
	local away = 5.9 - close
	-- A big toy gets a wider picture and a tiny one a closer one, though never so much that they look alike. It stands in the
	-- middle of the screen (Nate): its name and labels are over it, everything else at the sides, the dice under it.
	local _, compact = ClawHud.page()
	local share = if compact then 0.36 else 0.4
	local fov = math.max(math.clamp(46 + 7 * (math.max(tall, g.hand.toy.wide * g.hand.size) - 1.85), 40, 56),
		2 * math.deg(math.atan(tall / (2 * share * away))))
	if not g.key then -- a soft light from beside the camera, or the toy hangs in the dark
		g.key = lamp("Lamp", 0.05, 0.05, 1)
		Ui.make(
			"PointLight",
			{ Brightness = 3, Range = 10, Color = Color3.fromRGB(255, 244, 226), Shadows = false, Parent = g.key }
		)
	end
	g.key.CFrame = g.origin * CFrame.new(LENS.x - 1.6, y + 1.8, LENS.z + 3.4)
	view(g, Vector3.new(LENS.x * 0.5, y + 0.2, LENS.z + away), Vector3.new(LENS.x, y, LENS.z), fov, 9)
	if not g.stage and (Workspace.CurrentCamera.CFrame.Position - shown[g.index].toy.cframe.Position).Magnitude < STAGE_AT then
		g.stage = ClawStage.new(colorOf(shown[g.index].prize, g.tier), g.origin)
	end
end

local function hoist(g: any)
	g.held = g.hand
	dark(g)
	for i, slot in shown do -- the ones left behind are out of the light
		if i ~= g.index then
			slot.toy:shade(0.78)
		end
	end
	local lower, x, z = g.lower, g.x, g.z
	Fx.play("claw_lift", 1.3)
	Motion.over(haste(g, K.Chase.Lift), function(t)
		local f = Motion.out(t)
		g.lower = Motion.lerp(lower, LENS.lower, f)
		g.x, g.z = Motion.lerp(x, LENS.x, f), Motion.lerp(z, LENS.z, f)
		g.hand.front = Motion.smooth(math.clamp(t * 1.5 - 0.5, 0, 1)) -- first out of the pit, then before the claw
		g.hand:settle(f)
		g.z -= g.hand:out()
		lens(g, 0)
	end)
end

local function middle(g: any): Vector3
	local slot = shown[g.index]
	return slot.toy.cframe.Position + Vector3.new(0, slot.toy.height / 2, 0)
end

-- where the dice hit: the front of the toy, as the player sees it
local function front(g: any): Vector3
	local at = middle(g) - Vector3.new(0, g.hand.toy.height * 0.22, 0) -- under its face
	return at + (Workspace.CurrentCamera.CFrame.Position - at).Unit * 0.8
end

-- what the toy pays once the first `count` dice have hit it
local function tallied(g: any, count: number): number
	local cards = table.move(g.dealing.cards, 1, count, 1, {})
	local prize = g.toys[g.index] -- as it stood in the pit: the one in the claw has changed by now
	local value = worth(g, prize) * (g.dealing.grade or 1)
	local into = Rules.become(cards, prize, prize.rarity or g.tier, function()
		return prize.id
	end)
	local trait = into.trait
	for _, card in cards do
		if card.id == "trait" and Traits.value(card.trait) > Traits.value(trait) then
			trait = card.trait
		end
	end
	local before = Economy.toy(prize.rarity or g.tier).value * Traits.value(prize.trait, prize.size)
	return math.floor(
		value
				* Rules.value(Economy, cards, g.dealing.gold, prize.rarity)
				* Economy.toy(into.tier).value
				* Traits.value(trait, into.size)
				/ before
			+ 1e-6
	)
end

-- the toy in the claw turns into `look`, where everyone can see it, and gets the label for it under its price
local function turn(g: any, look: ClawHeld.Look)
	local trait, tier = Traits.get(look.trait), look.rarity or g.tier
	local color = if trait and look.trait ~= g.hand.look.trait
		then rgb(trait.color)
		else rgb(Rarity.Info[Economy.toy(tier).rarity].trim)
	if not g.hand:turn(look, folder :: Folder, color) then
		return
	end
	local prize = table.clone(shown[g.index].prize)
	prize.id, prize.trait, prize.size, prize.rarity = look.id, look.trait, look.size, tier
	shown[g.index] = { prize = prize, toy = g.hand.toy }
	g.shake = 0.5
	Fx.play("circle_in")
	Fx.play("up_built")
	if g.tally then
		g.tally.wear(look)
	end
end

-- the dice: they fall in along the bottom and fly into the toy one after another, which gains with each
local function dice(g: any)
	local page, compact = ClawHud.page()
	if not page then
		return
	end
	phase(g, "drift")
	g.tally = ClawTally.new(page, compact, tallied(g, 0), tallied(g, #g.dealing.cards))
	g.tally.wear(g.hand.look)
	Drift.open({
		quiet = true,
		dice = g.dice,
		tier = g.tier,
		toys = g.toys,
		claw = function()
			return front(g)
		end,
		onHit = function(_, card, color, count)
			-- the toy takes the blow: it swings on its cable, and the light behind it takes the die's color
			local big = Rules.rank(card) > 0
			g.shake = if big then 0.5 else 0.22
			g.sx = math.max(g.sx - 0.7, -0.9) -- never so far that the toy leaves the screen
			g.sz = (if count % 2 == 0 then 1 else -1) * (if big then 1.1 else 0.7)
			if g.stage then
				g.stage.hit(color)
			end
			Fx.play(if card.id == "gold" then "arrow_gold" else "brace_perfect", 1 + 0.08 * count)
			-- behind the toy, so that what flies out comes from round it and the toy stays in sight (Nate)
			Particles.play("dice_hit", middle(g) + Workspace.CurrentCamera.CFrame.LookVector * 1.2, { color = color, scale = if big then 1.4 else 1 })
			local worthNow = tallied(g, count)
			turn(g, ClawHeld.after(g.dealing.cards, count, g.toys, g.index, g.dealing.into, g.tier))
			if g.tally then
				g.tally.set(worthNow, color)
			end
		end,
		onSkip = function() end,
	})
	-- timed from here, not from the press: a slow connection takes nothing from them
	Drift.deal(g.dealing.cards, Rules.hits(K, g.dealing.cards, now(), K.Chase.Rush))
	if g.hurried then
		Drift.hurry()
	end
	while not Drift.done() do
		lens(g, 0.6 * math.clamp((os.clock() - g.since) / 1.6, 0, 1))
		Drift.step()
		if g.tally then
			g.tally.visible(not Drift.showing()) -- a huge roll has the screen to itself
		end
		RunService.RenderStepped:Wait()
	end
end

-- The claw swings over to the hole, opens, and the toy drops down it. The price goes with it.
local function letGo(g: any)
	phase(g, "drop")
	dark(g)
	if g.words then
		ClawReveal.close(g.words)
	end
	g.hand:finish()
	g.hand.toy:paint(nil)
	g.hand.spin %= math.pi * 2
	local x, z, lower, twist, front = g.x, g.z, g.lower, g.hand.spin, g.hand.front
	for i, slot in shown do
		slot.toy:shade(0)
		if i ~= g.index then
			slot.toy:move(standing(slot.prize))
		end
	end
	Fx.play("claw_motor", 1.2)
	Motion.over(haste(g, K.Chase.Carry), function(t)
		local f = Motion.smooth(t)
		g.x, g.z = Motion.lerp(x, K.Hole.x, f), Motion.lerp(z, K.Hole.z, f)
		g.lower = Motion.lerp(lower, K.CarryLower, f)
		g.hand.spin = Motion.lerp(twist, if twist > math.pi then math.pi * 2 else 0, f)
		table.move(g.hand.fits, 1, #g.hand.fits, 1, g.fit)
		g.hand:present(front * (1 - Motion.smooth(math.min(1, t * 1.4)))) -- back into the claw
		view(g, Vector3.new(K.Hole.x * 0.25, 13.8, K.Hole.z + 8.8), Vector3.new(K.Hole.x * 0.72, 6.6, K.Hole.z), 46, 11)
	end)
	local toy, small = shown[g.index].toy, g.hand:narrow()
	local size, from = g.hand.size, toy.cframe
	g.held = nil
	Fx.play("claw_open")
	Particles.play("push", from.Position, { color = g.color, scale = 0.7 })
	local fall = K.Hub - K.CarryLower - K.Floor + 5 -- to well under the edge of the hole
	Motion.over(haste(g, K.Chase.Fall), function(t)
		g.prong = Motion.lerp(SHUT, OPEN, Motion.back(math.min(1, t * 3.5)))
		toy:stretch(size * Motion.lerp(1, small, math.min(1, t * 2.5)))
		toy:move(CFrame.new(0, -fall * t * t, 0) * from * CFrame.Angles(t * 0.5, t * 1.1, 0))
	end)
	toy.model.Parent = nil
	Fx.play("beat_miss")
	Fx.play("claw_prize", 1.1)
	Particles.play("coins", g.origin * Vector3.new(K.Hole.x, K.Floor + 0.3, K.Hole.z), { scale = 0.6 })
end

-- The reveal, the same for every play (Nate): what the toy has become, in the claw's hand (client/ClawReveal). Then the claw
-- lets go, and the hole is only the way out.
local function stamp(g: any)
	Drift.close()
	if not g.settled then
		g.settled = true
		send("settle")
	end
	local waited = os.clock()
	while not g.result do
		if os.clock() - waited > 6 then
			task.defer(ClawGame.leave)
			return
		end
		RunService.RenderStepped:Wait()
	end
	phase(g, "reveal")
	local result = g.result
	local look = { id = result.id, trait = result.trait, size = result.size, rarity = result.tier }
	turn(g, look) -- already so, unless a press skipped the dice
	while g.hand.change do -- what the last die did is seen through
		lens(g, 0.6)
		RunService.RenderStepped:Wait()
	end
	g.words = { seat = g.tally } -- the counter becomes the reveal's first card
	if g.tally then
		g.tally.seat()
		g.tally = nil
	end
	ClawReveal.play(g.words, {
		held = g.hand,
		stage = g.stage,
		result = result,
		machine = g.tier,
		hurry = if g.hurried then 1 / K.Chase.Hurry else 1,
		middle = function()
			return middle(g)
		end,
		lens = function(close)
			lens(g, 0.6 + 0.7 * close)
		end,
		twist = function(angle)
			g.hand.spin = angle
		end,
		shake = function(by)
			g.shake = math.max(g.shake, by)
		end,
	})
	g.asked = os.clock()
	Motion.over(K.Chase.Stamp * (if ClawReveal.special(result, g.tier) then 2 else 1), function(t)
		lens(g, 0.6 + 0.2 * t)
	end)
	letGo(g)
	task.defer(deliver, g)
end

play = function(g: any)
	scene(g, function()
		chase(g)
		if g.index then
			slam(g)
			hoist(g)
			dice(g)
			stamp(g)
		end
	end)
end

-- the toy is simply up there in the claw, for a second press while the light or the claw is still at it
local function lift(g: any)
	local index = g.dealing.lit
	for i, slot in shown do
		slot.toy:shade(0)
		if i ~= index then
			slot.toy:move(standing(slot.prize))
		end
	end
	dark(g)
	g.index, g.called = index, index == g.picked
	if not g.held then
		g.lower = Claw.reach(K, g.shapes[index].height)
		g.x, g.z, g.prong, g.ax, g.az = g.toys[index].x, g.toys[index].z, SHUT, 0, 0
		shown[index].toy:move(standing(shown[index].prize))
		g.hand = g.hand or takes(g)
		g.held = g.hand
	end
	g.hand.front = 1
	g.hand:settle(1)
	g.lower, g.x, g.z = LENS.lower, LENS.x, LENS.z - g.hand:out()
	lens(g, 0.6)
	g.eye, g.look, g.fov = g.want.eye, g.want.look, g.want.fov
end

-- A press while the show runs. The first one makes everything quick, with nothing left out. The next one goes on to the
-- stamp, past whatever is still to come but a huge roll.
local function hurry(g: any)
	if not g.hurried then
		g.hurried, g.hurriedAt = true, os.clock()
		Drift.hurry()
		return
	end
	if not g.dealing or g.settled or os.clock() - g.hurriedAt < K.SkipAfter / 2 or Rules.top(g.dealing.cards) >= 5 then
		return
	end
	if g.phase ~= "drift" then
		lift(g)
	end
	scene(g, function()
		if not g.tally then
			local page, compact = ClawHud.page()
			g.tally = page and ClawTally.new(page, compact, tallied(g, #g.dealing.cards), tallied(g, #g.dealing.cards))
		end
		stamp(g)
	end)
end

-- the player's pick, or the one already lit: tells the server, and the light starts
grab = function(g: any, index: number?)
	if g.phase ~= "aim" or os.clock() - g.since < K.SkipAfter / 2 then
		return
	end
	-- the first tap on a toy only calls it, so its chance is seen before anything is paid; a second one, GRAB! or SPACE pays
	if index and index ~= g.picked then
		g.picked = index
		Fx.play("claw_over")
		return
	end
	send("drop", { toy = g.picked, time = now() })
	shade(nil)
	Highlighter.set("claw", nil)
	g.over = nil
	g.ring.Parent = nil
	labels(false)
	g.pressed = 1
	ClawHud.setAiming(false)
	phase(g, "chase")
	play(g)
end

-- input ---------------------------------------------------------------------------------------

local DIRECTIONS: { [Enum.KeyCode]: { number } } = {
	[Enum.KeyCode.W] = { 0, -1 },
	[Enum.KeyCode.Up] = { 0, -1 },
	[Enum.KeyCode.DPadUp] = { 0, -1 },
	[Enum.KeyCode.S] = { 0, 1 },
	[Enum.KeyCode.Down] = { 0, 1 },
	[Enum.KeyCode.DPadDown] = { 0, 1 },
	[Enum.KeyCode.A] = { -1, 0 },
	[Enum.KeyCode.Left] = { -1, 0 },
	[Enum.KeyCode.DPadLeft] = { -1, 0 },
	[Enum.KeyCode.D] = { 1, 0 },
	[Enum.KeyCode.Right] = { 1, 0 },
	[Enum.KeyCode.DPadRight] = { 1, 0 },
}

local function highlight(g: any, index: number)
	if g.phase == "aim" and index ~= g.picked then
		g.picked = index
		Fx.play("claw_over")
	end
end

local function step(g: any, dx: number, dz: number)
	if g.phase == "aim" then
		highlight(g, Claw.step(g.toys, g.picked, dx, dz))
	end
end

-- the toy a finger or the mouse is on, from a place in the screen's own pixels
local function toyAt(g: any, at: Vector2): number?
	local camera = Workspace.CurrentCamera
	local best: number?, least = nil, camera.ViewportSize.Y * 0.1
	for i, prize in g.toys do
		local middle = g.origin * Vector3.new(prize.x, K.Floor + g.shapes[i].height / 2, prize.z)
		local point, visible = camera:WorldToScreenPoint(middle)
		local off = (Vector2.new(point.X, point.Y) - at).Magnitude
		if visible and off < least then
			best, least = i, off
		end
	end
	return best
end

-- any press that is not a pick
local function press()
	local g = game_
	if not g then
		return
	end
	-- A new player's first play is shown whole: they are still tapping where the hand was, and no press may skip any
	-- of it until the words stand under the toy.
	if g.first and g.phase ~= "aim" and not (g.phase == "reveal" and g.asked and os.clock() - g.asked >= 0.3) then
		return
	end
	if g.phase == "insert" then
		Insert.skip(g)
	elseif g.phase == "aim" then
		grab(g)
	elseif g.phase == "chase" or g.phase == "drift" then
		if os.clock() - g.since >= 0.25 then
			hurry(g)
		end
	elseif g.phase == "reveal" and g.words and os.clock() - g.since >= 0.25 then
		if g.words.done then
			g.hurried = true
			scene(g, function()
				letGo(g)
				task.defer(deliver, g)
			end)
		elseif g.words.finish then
			g.words.finish()
		else
			g.words.hurried = true -- still on the way up: from here on at once
		end
	elseif g.phase == "drop" and os.clock() - g.since >= 0.2 then
		scene(g, function() end)
		task.defer(deliver, g)
	elseif g.phase == "deliver" and os.clock() - g.since >= K.SkipAfter then
		ClawGame.leave()
	end
end

-- a click or a tap: on the lit toy it grabs, on another it lights that one, anywhere else it only skips
local function tap(at: Vector2)
	local g = game_
	if not g then
		return
	end
	if g.phase ~= "aim" then
		press()
		return
	end
	local page, _, scale = ClawHud.page()
	local index = page and toyAt(g, at * scale + page.AbsolutePosition)
	if index then
		grab(g, index)
	end
end

-- The trolley on a spring to toy `g.picked`: quick, a touch past it, then still. The claw under it swings
-- (ClawRig.swing), the stick leans the way it goes, and the prongs draw in while it moves.
local function glide(g: any, dt: number)
	local prize = g.toys[g.picked]
	local toX, toZ = Claw.limit(K, prize.x, prize.z)
	local x, z = g.x, g.z
	ClawRig.glide(g, toX, toZ, dt)
	local speed = math.sqrt(g.goX * g.goX + g.goZ * g.goZ)
	local share = math.min(speed / 8, 1)
	g.stick = g.stick:Lerp(
		if share > 0.1 then Vector2.new(g.goX, g.goZ) / speed * share else Vector2.zero,
		Motion.follow(16, dt)
	)
	g.prong = Motion.lerp(g.prong, OPEN + (SHUT - OPEN) * 0.4 * share, Motion.follow(14, dt))
	g.travel += math.sqrt((g.x - x) ^ 2 + (g.z - z) ^ 2)
	if g.travel > OVER_PIT then
		g.travel = 0
		Fx.play("claw_motor", 1 + 0.4 * share)
	end
end

local REPEAT = 0.26 -- seconds between two steps while a thumb or a stick is held one way

-- A held direction walks from toy to toy: one step at once, then one every REPEAT.
local function walk(g: any)
	local pull: Vector2 = g.pull or Vector2.zero
	if pull.Magnitude < 0.5 then
		g.way = nil
		return
	end
	local dx, dz =
		if math.abs(pull.X) > math.abs(pull.Y) then math.sign(pull.X) else 0,
		if math.abs(pull.X) > math.abs(pull.Y) then 0 else math.sign(pull.Y)
	local way = `{dx}{dz}`
	if way ~= g.way or os.clock() >= g.stepAt then
		g.stepAt = os.clock() + (if way ~= g.way then REPEAT * 1.4 else REPEAT)
		g.way = way
		step(g, dx, dz)
	end
end

local function stepAim(g: any, dt: number)
	walk(g)
	ClawHud.aim(g.deadline - now())
	if g.deadline - now() <= 0 then
		if g.price then
			send("back") -- time running out buys nothing
		else
			grab(g)
		end
		return
	end
	Peek.toy(g.picked)
	glide(g, dt)
	viewPit(g)
	stepGuides(g)
end

-- start and stop ---------------------------------------------------------------------------------

local function whole(): Model?
	return pit and Machine.whole(pit.room)
end

local function open(data: any, machine: Model)
	Unbuilt.play(machine, "claw")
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
		origin = origin,
		body = machine,
		rig = ClawRig.new(machine, origin),
		hidden = hidden,
		hiddenCharacters = {},
		nextHide = 0,
		tier = data.tier,
		dice = data.dice,
		bonus = data.bonus or 1,
		golden = data.golden,
		first = data.first,
		color = rgb(info.trim),
		theme = machineTheme,
		deadline = data.deadline,
		toys = pit.toys,
		shapes = shapes(),
		rocking = {},
		odds = {},
		facts = {}, -- by picked toy
		price = if data.ticket
			then "{ticket} 1 TICKET"
			elseif (data.fee or 0) > 0 then "{coin} " .. Ui.priceText(data.fee)
			else nil,
		goX = 0,
		goZ = 0,
		x = K.Hole.x,
		z = K.Hole.z,
		picked = 1,
		lower = K.AimLower,
		prong = OPEN,
		travel = 0,
		lastX = K.Hole.x,
		lastZ = K.Hole.z,
		lastVx = 0,
		lastVz = 0,
		ax = 0,
		az = 0,
		sx = 0,
		sz = 0,
		stick = Vector2.zero,
		pressed = 0,
		shake = 0,
		sag = 0,
		tipX = 0,
		tipZ = 0,
		eye = origin:PointToObjectSpace(camera.CFrame.Position),
		look = look,
		fov = camera.FieldOfView or 70,
		oldFov = camera.FieldOfView or 70,
		oldView = camera.CFrame,
		oldZoom = (camera.CFrame.Position - camera.Focus.Position).Magnitude,
	}
	game_ = g
	Delivery.hold()
	PlayStage.face(origin)
	g.ring, g.ringStroke = reticle()
	g.ring.Parent = nil -- until picking starts
	g.glow = GlowLooks.dim(g.color) -- the toy under the claw, in its rarity
	setFrozen(true)
	ProximityPromptService.Enabled = false
	Hud.setBusy(true)
	camera.CameraType = Enum.CameraType.Scriptable
	local page, compact, scale = Hud.stage()
	ClawHud.open(page, compact, scale, press, tap, g.first, function(pull)
		g.pull = pull
	end)
	if not (g.first and data.ticket) then
		ClawHud.price(g.price)
	end
	ContextActionService:BindActionAtPriority(
		"Claw",
		function(_, inputState, input)
			if inputState == Enum.UserInputState.Begin then
				local key = if input then input.KeyCode else Enum.KeyCode.Space
				local way = DIRECTIONS[key]
				if way then
					step(g, way[1], way[2])
				elseif key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonA then
					press()
				elseif g.phase == "aim" and key == Enum.KeyCode.ButtonB then
					local back = ClawHud.page()
					if back and back:FindFirstChild("Back", true) then
						send("back")
					end
				elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonB then
					press()
				end
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		3000,
		Enum.KeyCode.Space,
		Enum.KeyCode.F,
		Enum.KeyCode.ButtonA,
		Enum.KeyCode.ButtonB,
		Enum.KeyCode.W,
		Enum.KeyCode.A,
		Enum.KeyCode.S,
		Enum.KeyCode.D,
		Enum.KeyCode.Up,
		Enum.KeyCode.Down,
		Enum.KeyCode.Left,
		Enum.KeyCode.Right,
		Enum.KeyCode.DPadUp,
		Enum.KeyCode.DPadDown,
		Enum.KeyCode.DPadLeft,
		Enum.KeyCode.DPadRight
	)
	ClawHud.setAiming(false)
	phase(g, "insert")
	Insert.start(g, data.item, function()
		hide(hidden, true)
		Fx.play("claw_start")
		startAiming(g)
		if g.price and not g.first then
			ClawHud.back(function()
				if g.phase == "aim" then
					send("back")
				end
			end)
		end
	end)
end

-- the server has started a play: open the game, or say that it cannot be shown to get the fee back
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
	game_ = nil
	if g.thread then
		task.cancel(g.thread)
	end
	ContextActionService:UnbindAction("Claw")
	Insert.stop(g)
	dark(g)
	Drift.close()
	Delivery.stop()
	if g.words then
		ClawReveal.close(g.words)
	end
	ClawHud.close()
	Hud.setBusy(false)
	g.ring:Destroy()
	Highlighter.set("claw", nil)
	shade(nil)
	putBack(g)
	PlayStage.showCharacters(g)
	-- the won toy's spot is refilled from the server's new list; anything knocked stands up again
	for _, i in { g.index or false, g.answer and g.answer.second or false } :: { any } do
		if i and shown[i] and g.result then
			shown[i].toy:destroy()
			shown[i] = nil
		end
	end
	labels(true)
	for i in g.rocking do
		if shown[i] then
			shown[i].toy:move(standing(shown[i].prize))
		end
	end
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = g.oldFov
	Sight.giveBack(g.oldView)
	ProximityPromptService.Enabled = true
	setFrozen(false)
end

-- for the film kit (Film.luau), which plays a game by itself: the button, and what the game is doing
ClawGame.press = press
function ClawGame.phase(): string?
	return game_ and game_.phase
end

-- whether every word of the reveal stands under the toy
function ClawGame.revealed(): boolean
	return game_ ~= nil and game_.phase == "reveal" and game_.asked ~= nil
end

-- server messages -----------------------------------------------------------------------------------

function ClawGame.onDrift(data: any)
	local g = game_
	if not g or g.dealing then
		return
	end
	Insert.now(g)
	g.dealing = data
	if g.phase == "aim" then
		-- The server picked by itself while this screen stood still (a phone in the background): go along with it.
		g.picked, g.lower, g.prong = data.toy, K.AimLower, OPEN
		ClawHud.setAiming(false)
		phase(g, "chase")
		play(g)
	end
end

function ClawGame.onGrab(data: any)
	local g = game_
	if g then
		g.answer = data
	end
end

function ClawGame.onResult(data: any)
	if game_ then
		game_.result = data
		ClawIdle.cheer(game_.body, CHEER) -- from the win on, however much of the show is seen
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
		if pit and Machine.find(pit.room) and Unbuilt.inRoom(pit.room, "claw") and inView(pit.origin.Position) then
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
	if g.phase == "deliver" then
		Delivery.update()
		return
	end
	if g.phase == "insert" then
		Insert.step(g)
	elseif g.phase == "aim" then
		stepAim(g, dt)
	elseif g.phase == "chase" and g.lit and not g.index then
		-- the claw runs after the light
		local prize = g.toys[g.lit]
		ClawRig.glide(g, prize.x, prize.z, dt)
	end
	g.pressed *= math.exp(-6 * dt)
	ClawRig.swing(g, dt)
	if g.held then
		g.held:step()
	end
	pose(g)
	stepRocking(g, dt)
	stepCamera(g, dt)
	if g.stage and g.index then
		g.stage.step(middle(g)) -- after the camera, which it stands before
	end
end

function ClawGame.init(sender: (string, any?) -> (), freeze: (boolean) -> ())
	send, setFrozen = sender, freeze
	Delivery.init(sender)
	Hud.setClawReady(function()
		return whole() ~= nil
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			if game_ then
				game_.pull = Vector2.new(input.Position.X, -input.Position.Y)
			end
		elseif input.UserInputType == Enum.UserInputType.MouseMovement and game_ and game_.phase == "aim" then
			local index = toyAt(game_, Vector2.new(input.Position.X, input.Position.Y))
			if index then
				highlight(game_, index)
			end
		end
	end)
end

return ClawGame
