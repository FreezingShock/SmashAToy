-- The Toy Cannon as the player sees it: toys sliding past on five shelves, holding to charge a shot, the
-- ball's flight, then the toy it hit flying into the trapdoor with the camera behind it, into the claw
-- machine's own reveal. Any phase after a shot ends early on a click.
--
-- Where everything is follows from the server's clock, so this flies the ball at once by the shared rules
-- (Shared/Cannon) and only sends the aim; the server flies it again, and its answer is what counts.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Booth = require(Shared:WaitForChild("Models"):WaitForChild("Cannons"):WaitForChild("Booth"))
local Cannon = require(Shared:WaitForChild("Cannon"))
local ClawThemes = require(Shared:WaitForChild("Models"):WaitForChild("ClawThemes"))
local Config = require(Shared:WaitForChild("Config"))
local DevFlags = require(Shared:WaitForChild("DevFlags"))
local Drop = require(Shared:WaitForChild("Drop"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local CannonHud = require(script.Parent.CannonHud)
local ClawHud = require(script.Parent.ClawHud)
local CombatCam = require(script.Parent.CombatCam)
local Delivery = require(script.Parent.Delivery)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Insert = require(script.Parent.Insert)
local Machine = require(script.Parent.Machine)
local Motion = require(script.Parent.Motion)
local Pace = require(script.Parent.Pace)
local Particles = require(script.Parent.Particles)
local PlayStage = require(script.Parent.PlayStage)
local Reveal = require(script.Parent.Reveal)
local Theme = require(script.Parent.Theme)
local ToyModel = require(script.Parent.ToyModel)
local Unbuilt = require(script.Parent.Unbuilt)

local K = Config.Cannon
local RULES = Economy.Cannon
local C = Theme.Colors
local SCALE = Vector3.new(K.Scale[1], K.Scale[2], -K.Scale[3])
local WIND = { wide = 5.4, low = K.Deck + 1.5, high = K.Deck + 6.5, z = -1 } -- where its lines blow
local OPEN_WAIT = 2 -- seconds a paid round waits for the machine before the fuse goes back
local DOTS = 14 -- of the aiming line
local FAR = 0.55 -- how much of the way the line shows; the rest is up to the player
local LABEL_ROOM, LABEL_LEAN = 4.25, 0.8 -- a label stays this near the middle, clear of the tunnels, by moving this far at most
local KEY_TURN = 0.8 -- radians a second with keys or a stick
local LAZY = 0.55 -- charge of a ball that fires itself because nobody held
-- from further back with a narrow view: the toys are big, no row hides the one behind it, and little of the deck shows
local EYE, LOOK, FOV = Vector3.new(0, 12.4, 13.4), Vector3.new(0, 4.3, -2.3), 40

local CannonGame = {}

local player = Players.LocalPlayer
local send: (string, any?) -> ()
local setFrozen: (boolean) -> ()

local range: any = nil -- what the server says is in the machine
local shown: { [number]: { toy: Cannon.Toy, model: any } } = {}
local shownAt: CFrame? = nil
local folder: Folder? = nil
local toysHidden = false
local game_: any = nil
local opening: any = nil

function CannonGame.playing(): boolean
	return game_ ~= nil
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- a place of the rules, in the machine's space
local function place(at: Vector3): Vector3
	return Vector3.new(0, K.Deck, K.Mouth) + at * SCALE
end

-- the toys on the shelves ---------------------------------------------------------------------------

local function clearToys()
	for _, slot in shown do
		slot.model:destroy()
	end
	shown = {}
	shownAt = nil
end

local function standing(toy: Cannon.Toy, seconds: number): CFrame
	local at = place(Cannon.toyAt(Economy, toy, seconds))
	return range.origin * CFrame.new(at.X, Booth.shelf(RULES.rows[toy.row]), at.Z)
end

local function makeToy(toy: Cannon.Toy, at: CFrame): any
	local scale = Drop.size(K, ToyModel.data(toy.id), toy.size)
	local model = ToyModel.new(folder :: Folder, toy.id, scale, at, toy.trait, toy.size, "label", 1.75, true)
	-- a lit plate marks one rarer than the machine, or not won yet
	local rarity = toy.rarity or range.tier
	if rarity > range.tier or toy.new then
		local look = Rarity.Info[Economy.ToyTiers[rarity].rarity]
		model:base(Color3.fromRGB(look.trim[1], look.trim[2], look.trim[3]), 1.4)
	end
	return model
end

-- brings the toys on show in line with the server's list, `limit` toys at a time
local function fillShelves(limit: number)
	if shownAt ~= range.origin then
		clearToys()
		shownAt = range.origin
	end
	if not folder then
		local made = Instance.new("Folder")
		made.Name = "CannonToys"
		made.Parent = if toysHidden then nil else Workspace
		folder = made
	end
	for i, toy in range.toys do
		local slot = shown[i]
		if not slot or slot.toy ~= toy then
			if limit <= 0 then
				return
			end
			limit -= 1
			if slot then
				slot.model:destroy()
			end
			shown[i] = { toy = toy, model = makeToy(toy, standing(toy, 0)) }
		end
	end
end

function CannonGame.setToys(data: any)
	range = data
	if #data.toys == 0 then
		clearToys()
	end
end

-- out of sight while the machine turns into its next stage
function CannonGame.showToys(on: boolean)
	toysHidden = not on
	if folder then
		folder.Parent = if on then Workspace else nil
	end
end

-- the machine's moving parts --------------------------------------------------------------------------

local function rig(machine: Model, origin: CFrame): any
	local out: any = { rest = {} }
	for _, name in { "Barrel", "Ring", "Bumper", "Doors" } do
		out[name] = {}
		for _, part in PlayStage.partsOf(machine, name) do
			out.rest[part] = part.CFrame
			table.insert(out[name], { part = part, offset = origin:ToObjectSpace(part.CFrame), side = if part.Name == "DoorL" then -1 else 1 })
		end
	end
	return out
end

-- the way the barrel points on screen: the machine is squeezed, so it is not the rules' own angle
local function facing(yaw: number): number
	return math.atan2(math.sin(yaw) * K.Scale[1], math.cos(yaw) * K.Scale[3])
end

-- Everything that moves in a frame is collected here and moved in one go: a full machine of rich toys is
-- thousands of parts.
local function push(g: any, part: BasePart, cframe: CFrame)
	g.count += 1
	g.parts[g.count], g.frames[g.count] = part, cframe
end

local function moveAll(g: any)
	for i = #g.parts, g.count + 1, -1 do
		g.parts[i], g.frames[i] = nil, nil
	end
	if g.count > 0 then
		Workspace:BulkMoveTo(g.parts, g.frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	g.count = 0
end

local function moveBarrel(g: any)
	local at = CFrame.new(Booth.Pivot) * CFrame.Angles(0, -facing(g.yaw), 0)
	local tremble = if g.held then g.power * 0.035 else 0
	local kick = CFrame.new((math.random() - 0.5) * tremble, -0.12 * g.kick + (math.random() - 0.5) * tremble, 0.75 * g.kick) * CFrame.Angles(0.22 * g.kick, 0, 0)
	local whole = g.origin * at * kick * CFrame.new(-Booth.Pivot)
	for _, item in g.rig.Barrel do
		push(g, item.part, whole * item.offset)
	end
	local up, out = math.sin(math.rad(Booth.Rise)), math.cos(math.rad(Booth.Rise))
	g.tip = (at * kick * CFrame.new(0, up * Booth.Reach, -out * Booth.Reach)).Position
end

local function moveSweepers(g: any, seconds: number)
	for name, at in { Ring = Cannon.ringAt(seconds), Bumper = Cannon.bumperAt(seconds) } do
		local shift = g.origin * CFrame.new(at.X * SCALE.X, 0, 0)
		for _, item in g.rig[name] do
			push(g, item.part, shift * item.offset)
		end
	end
end

-- `open` 0 to 1: the two halves of the trapdoor swing down
local function moveDoors(g: any, open: number)
	for _, item in g.rig.Doors do
		local hinge = CFrame.new(item.side * K.Hatch.w / 2, K.Deck, K.Hatch.z)
		item.part.CFrame = g.origin * hinge * CFrame.Angles(0, 0, item.side * open * math.rad(94)) * hinge:Inverse() * item.offset
	end
end

local function slide(g: any, seconds: number)
	g.frame += 1
	local light = Pace.light()
	for i, slot in g.slots do
		-- a slow device moves half of the toys each frame
		if i ~= g.taken and not (light and (i + g.frame) % 2 == 0) then
			local x = place(Cannon.toyAt(Economy, slot.toy, seconds)).X
			slot.model:lean(math.clamp(math.clamp(x, -LABEL_ROOM, LABEL_ROOM) - x, -LABEL_LEAN, LABEL_LEAN))
			local hop = math.abs(math.sin(seconds * 5 + i * 1.7)) * 0.07
			g.count = slot.model:gather(standing(slot.toy, seconds) * CFrame.new(0, hop, 0) * CFrame.Angles(0, 0, math.sin(seconds * 5 + i * 1.7) * 0.05),
				g.parts, g.frames, g.count)
		end
	end
end

local function round(name: string, size: number, color: Color3): BasePart
	local part = Instance.new("Part")
	part.Name, part.Shape, part.Size = name, Enum.PartType.Ball, Vector3.one * size
	part.Color, part.Material = color, Enum.Material.Neon
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Parent = folder
	return part
end

-- a glowing ball with a ribbon behind it
local function makeBall(color: Color3): any
	local part = round("Cannonball", K.Ball, C.gold)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, K.Ball * 0.4, 0), Vector3.new(0, -K.Ball * 0.4, 0)
	a.Parent, b.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Lifetime, trail.LightEmission, trail.FaceCamera = 0.3, 0.8, true
	trail.Color = ColorSequence.new(C.gold, color)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Enabled = false
	trail.Parent = part
	return { part = part, trail = trail }
end

-- the line of dots: where a ball of this power starts out, without the wind
local function drawAim(g: any)
	local v = Cannon.velocity(Economy, g.yaw, if g.held then g.power else LAZY)
	local far = RULES.rows[#RULES.rows].z * FAR / v.Z
	for i, dot in g.dots do
		-- they creep forward, so the line reads as a direction
		local t = far * ((i - 1 + os.clock() * 2 % 1) / DOTS)
		local at = Cannon.Muzzle + v * t - Vector3.new(0, RULES.gravity * t * t / 2, 0)
		push(g, dot, g.origin * CFrame.new(place(at) + (g.tip - place(Cannon.Muzzle)) * (1 - i / DOTS)))
		dot.Transparency = if t < 0.05 then 1 else 0.15 + 0.6 * i / DOTS
		dot.Color = if g.held then C.green:Lerp(C.red, g.power) else C.text
	end
end

local function hideAim(g: any)
	for _, dot in g.dots do
		dot.Transparency = 1
	end
end

-- phases ------------------------------------------------------------------------------------------------

local function phase(g: any, name: string)
	g.phase, g.since = name, os.clock()
	CannonHud.phase(name)
end

local function scene(g: any, run: () -> ())
	if g.thread then
		task.cancel(g.thread)
	end
	g.thread = task.spawn(function()
		run()
		g.thread = nil
	end)
end

local function viewRange(g: any)
	-- a narrow screen needs a wider look to keep both walls in
	local size = Workspace.CurrentCamera.ViewportSize
	local narrow = math.clamp(1.5 / (size.X / math.max(1, size.Y)), 1, 1.7)
	PlayStage.view(g, EYE, LOOK, math.min(95, FOV * narrow), 7)
end

local function putBack(g: any)
	for part, cframe in g.rig.rest do
		part.CFrame = cframe
	end
end

local function deliver(g: any)
	if game_ ~= g then
		return
	end
	phase(g, "deliver")
	scene(g, function()
		Delivery.run(g.result, function()
			putBack(g)
		end, g.oldView)
		task.defer(CannonGame.leave)
	end)
end

-- the server's word on the win normally arrives while the toy falls
local function waitForResult(g: any): boolean
	local waited = os.clock()
	while not g.result and os.clock() - waited < 6 do
		RunService.RenderStepped:Wait()
	end
	if not g.result then
		task.defer(CannonGame.leave)
	end
	return g.result ~= nil
end

local function showPrize(g: any, quick: boolean)
	phase(g, "done")
	Reveal.show(g.result, quick)
	Motion.over(Config.Claw.AutoClose, function() end)
	task.defer(deliver, g)
end

-- straight to the finished reveal, once a toy is won
local function skipToPrize(g: any)
	phase(g, "skip")
	scene(g, function()
		if waitForResult(g) then
			ClawHud.cover(g.color, 0)
			CannonHud.phase("land")
			Reveal.jump(g.color, g.theme, g.tier, g.prize or g.result)
			showPrize(g, true)
		end
	end)
end

-- the toy flies off its shelf into the trapdoor, and the camera goes down after it
local function take(g: any, index: number, prize: Cannon.Toy)
	phase(g, "land")
	g.taken, g.prize = index, prize
	local slot = g.slots[index]
	local start = slot.model.cframe
	if prize.trait ~= slot.toy.trait then
		slot.model:destroy() -- the plain one is won
		slot.model = makeToy(prize, start)
	end
	slot.model:label(false)
	scene(g, function()
		ClawHud.tip(if UserInputService.TouchEnabled then "Tap to skip" else "Click to skip")
		local from = g.origin:PointToObjectSpace(start.Position)
		local over = Vector3.new(0, K.Deck + 1.3, K.Hatch.z)
		PlayStage.view(g, Vector3.new(from.X * 0.3, 10, 8.2), Vector3.new(from.X * 0.35, 3.6, 1), 54, 6)
		local top = math.max(from.Y, over.Y) + 2.6
		task.delay(K.Open * 0.55, function()
			if g.phase == "land" then
				PlayStage.view(g, Vector3.new(0, 7.6, 6), Vector3.new(0, 3, K.Hatch.z - 0.4), 60, 12)
				Fx.play("claw_open")
			end
		end)
		Motion.over(K.Open, function(t)
			-- up in an arc through `top`, turning over once
			local at = from:Lerp(over, Motion.smooth(t))
			local bow = 4 * (top - (from.Y + over.Y) / 2) * t * (1 - t)
			slot.model:move(g.origin * CFrame.new(at + Vector3.new(0, bow, 0)) * CFrame.Angles(t * math.pi * 2, t * 4, 0))
			moveDoors(g, Motion.into(math.clamp(t * 2 - 1, 0, 1)))
		end)
		Fx.play("claw_prize", 1.2)
		local eye, look = g.eye, g.look
		local began = os.clock()
		Motion.over(K.Dive, function()
			local t = os.clock() - began
			slot.model:move(g.origin * CFrame.new(over - Vector3.new(0, 4 * t + 26 * t * t, 0)) * CFrame.Angles(t * 0.8, 4 + t * 2, 0))
			local f = Motion.smooth(math.min(1, t / (K.Dive - 0.06)))
			local edge = Vector3.new(0, K.Deck + 3, K.Hatch.z + 0.3)
			g.eye = eye:Lerp(edge, f):Lerp(edge:Lerp(Vector3.new(0, K.Deck - 0.4, K.Hatch.z), f), f)
			g.look = look:Lerp(Vector3.new(0, -6, K.Hatch.z - 0.3), math.min(1, f * 1.5))
			PlayStage.view(g, g.eye, g.look, 78, 9)
			ClawHud.cover(g.color, math.clamp((t - (K.Dive - 0.15)) / 0.14, 0, 1))
		end)
		slot.model.model.Parent = nil
		phase(g, "reveal")
		CannonHud.phase("land")
		Reveal.fall(g.color, g.theme, g.tier, prize)
		if waitForResult(g) then
			Reveal.hush()
			showPrize(g, false)
		end
	end)
end

local function nextBall(g: any)
	g.ball += 1
	g.held, g.power = nil, 0
	g.gust = g.winds[g.ball]
	PlayStage.clearWind(g)
	phase(g, "aim")
	viewRange(g)
	CannonHud.ball(g.ball, g.gust / RULES.wind)
	if g.gust ~= 0 then
		Fx.play("arrow_push", 1.2)
	end
end

-- the ball has touched a toy, or landed without one
local function land(g: any)
	local flight, index = g.flight, g.flight.hit
	local at = g.origin * place(flight.path[#flight.path])
	g.shot.part.Transparency, g.shot.trail.Enabled = 1, false
	if index then
		local toy = g.slots[index].toy
		local gold = not RULES.rows[toy.row].traits
		Particles.play("drop", at, { color = g.color, tier = g.tier })
		Particles.play("confetti", at, { color = if gold then C.gold else g.color, scale = 0.7 })
		Fx.play(if gold then "arrow_gold" else "claw_grab", 1.1)
		CannonHud.floater(if gold then "GOLD ROW!" else "HIT!", if gold then C.gold else C.green, at)
		g.shake = 0.45
		take(g, index, toy)
		return
	end
	Particles.play("land", at, { color = C.soft, scale = 0.4 })
	Fx.play("claw_missed")
	g.shake = 0.15
	if g.ball < RULES.balls then
		CannonHud.floater("MISS!", C.red, at)
		phase(g, "miss")
	else
		CannonHud.floater("ONE FOR YOU ANYWAY!", C.gold, at)
		take(g, Cannon.consolation(Economy, g.toys, g.firedAt - g.start + flight.seconds))
	end
end

local function fire(g: any)
	local time = math.min(now(), g.deadline)
	local held = if g.held then math.max(0, time - g.held) else RULES.charge * LAZY
	g.held = nil
	local yaw = Cannon.aim(Economy, g.yaw)
	send("cannonFire", { time = time, yaw = yaw, held = held })
	local shot = { yaw = yaw, power = Cannon.power(Economy, held), at = time - g.start }
	g.firedAt, g.flight = time, Cannon.fly(Economy, g.toys, shot, g.gust)
	g.deadline = time + g.flight.seconds + K.Between + K.Aim
	g.ringed, g.bumped = false, false
	hideAim(g)
	phase(g, "fly")
	g.kick, g.shake = 1, 0.2 + shot.power * 0.3
	local out = g.origin * g.tip
	Particles.play("explosion", out, { color = C.orange, accent = C.gold, scale = 0.14 })
	Particles.play("muzzle", out, { color = C.text, scale = 0.7 })
	Fx.play("fist_slam", 1.25 - shot.power * 0.3)
	Fx.play("arrow_fly", 0.9 + shot.power * 0.3)
	g.shot.part.CFrame = CFrame.new(out)
	g.shot.part.Transparency, g.shot.trail.Enabled = 0, true
end

local function stepFlight(g: any)
	local flight = g.flight
	local t = now() - g.firedAt
	local at = place(Cannon.along(flight, t))
	at += (g.tip - place(Cannon.Muzzle)) * math.max(0, 1 - t / 0.25) -- it leaves the barrel, wherever that points
	g.shot.part.CFrame = g.origin * CFrame.new(at)
	-- in after the ball
	local f = Motion.smooth(math.clamp(t / flight.seconds, 0, 1))
	PlayStage.view(g, EYE + Vector3.new(at.X * 0.25, -0.4 * f, -2.6 * f), LOOK:Lerp(at, 0.35 * f), g.want.fov, 6)
	if flight.ring and t >= flight.ring and not g.ringed then
		g.ringed = true
		CannonHud.floater(`GOLD RING +{math.round(RULES.ringValue * 100)}%`, C.gold, g.origin * at)
		Particles.play("push_gold", g.origin * at, { scale = 0.9 })
		Fx.play("arrow_gold", 1.2)
	end
	if flight.bump and t >= flight.bump and not g.bumped then
		g.bumped = true
		CannonHud.floater("BONK!", C.red, g.origin * at)
		Particles.play("brace", g.origin * at, { color = C.red, scale = 0.7 })
		Fx.play("claw_touch", 1.4)
		g.shake = 0.3
	end
	if t >= flight.seconds then
		land(g)
	end
end

-- input -------------------------------------------------------------------------------------------------

-- where the barrel should point for a place on the screen, in pixels: the spot on the slope of toys under it
local function aimAt(g: any, at: Vector2)
	local ray = Workspace.CurrentCamera:ViewportPointToRay(at.X, at.Y)
	local from = (g.origin:PointToObjectSpace(ray.Origin) - Vector3.new(0, K.Deck, K.Mouth)) / SCALE
	local way = g.origin:VectorToObjectSpace(ray.Direction) / SCALE
	-- the rows climb evenly from the first to the last
	local rows = RULES.rows
	local first, last = rows[1], rows[#rows]
	local climb = (last.y - first.y) / (last.z - first.z)
	local rate = way.Y - way.Z * climb
	local t = if math.abs(rate) > 1e-4 then (first.y + (from.Z - first.z) * climb - from.Y) / rate else -1
	local spot = if t > 0 then from + way * t else from + way * 100 -- over the top: just that way
	g.target = Cannon.aim(Economy, math.atan2(spot.X, math.max(1, spot.Z)))
end

local function charge(g: any, by: string)
	if g.phase == "aim" and not g.held then
		g.held, g.by = now(), by
		Fx.play("claw_lined", 0.8)
	end
end

local function release(g: any)
	if g.phase == "aim" and g.held then
		if now() - g.held < K.Tap then
			g.held, g.power = nil, 0
			ClawHud.tip(if UserInputService.TouchEnabled then "Keep holding to charge, then let go." else "Keep it held down to charge, then let go.")
		else
			fire(g)
		end
	end
end

-- a click while nothing is being aimed ends the phase it is in
local function skip()
	local g = game_
	if not g or os.clock() - g.since < K.Skip then
		return
	end
	if g.phase == "insert" then
		Insert.skip(g)
	elseif g.phase == "fly" then
		-- to the end of the flight as it stands
		if g.flight.ring and not g.ringed then
			g.ringed = true
			CannonHud.floater(`GOLD RING +{math.round(RULES.ringValue * 100)}%`, C.gold, g.origin * place(Cannon.along(g.flight, g.flight.ring)))
		end
		land(g)
	elseif g.phase == "miss" then
		nextBall(g)
	elseif g.phase == "land" or g.phase == "reveal" then
		skipToPrize(g)
	elseif g.phase == "done" then
		if Reveal.finished() then
			deliver(g)
		else
			Reveal.finish()
		end
	elseif g.phase == "deliver" and os.clock() - g.since >= Config.Claw.SkipAfter then
		CannonGame.leave()
	end
end

local function pressed(by: string)
	local g = game_
	if g and g.phase == "aim" then
		charge(g, by)
	else
		skip()
	end
end

-- for the film kit (Film.luau): the button held down or let go, and what the game is doing
function CannonGame.press(down: boolean)
	local g = game_
	if down then
		pressed("film")
	elseif g then
		release(g)
	end
end
function CannonGame.phase(): string?
	return game_ and game_.phase
end

-- F, B or the SKIP button: all the way to the prize if this ball wins one
local function skipAll()
	local g = game_
	if not g or os.clock() - g.since < K.Skip then
		return
	end
	if g.phase == "fly" then
		skip()
	end
	if g.phase == "land" or g.phase == "reveal" then
		skipToPrize(g)
	end
end

local LEFT = { [Enum.KeyCode.A] = true, [Enum.KeyCode.Left] = true, [Enum.KeyCode.DPadLeft] = true }
local RIGHT = { [Enum.KeyCode.D] = true, [Enum.KeyCode.Right] = true, [Enum.KeyCode.DPadRight] = true }

local function onKey(_: string, inputState: Enum.UserInputState, input: InputObject?)
	local g = game_
	local key = if input then input.KeyCode else Enum.KeyCode.Space
	local down = inputState == Enum.UserInputState.Begin
	if not g then
		return Enum.ContextActionResult.Pass
	end
	if key == Enum.KeyCode.Thumbstick1 then
		local x = (input :: InputObject).Position.X
		g.stick = if math.abs(x) > 0.15 and inputState ~= Enum.UserInputState.End then x else 0
	elseif LEFT[key] then
		g.left = down
	elseif RIGHT[key] then
		g.right = down
	elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonB then
		if down then
			skipAll()
		end
	elseif down then
		pressed("key")
	elseif g.by == "key" then
		release(g)
	end
	return Enum.ContextActionResult.Sink
end

local function stepAim(g: any, dt: number)
	local finger = ClawHud.pointer()
	local _, _, scale = ClawHud.page()
	local turn = (if g.right then 1 else 0) - (if g.left then 1 else 0) + g.stick
	if finger then
		aimAt(g, finger * scale)
	elseif turn ~= 0 then
		g.target = Cannon.aim(Economy, g.target + turn * KEY_TURN * dt)
		g.mouse = UserInputService:GetMouseLocation()
	elseif UserInputService.MouseEnabled and not g.held then
		-- the barrel follows a mouse that moves, before it is pressed
		local mouse = UserInputService:GetMouseLocation()
		if g.mouse and (mouse - g.mouse).Magnitude > 2 then
			aimAt(g, mouse)
			g.mouse = mouse
		end
		g.mouse = g.mouse or mouse
	end
	g.yaw = Motion.lerp(g.yaw, g.target, Motion.follow(18, dt))
	if g.held then
		local power = Cannon.power(Economy, now() - g.held)
		local tick = math.floor(power * 8)
		if tick ~= g.tick then
			g.tick = tick
			Fx.play("claw_motor", 0.8 + power * 0.9)
		end
		g.power = power
	end
	CannonHud.power(g.power)
	CannonHud.clock(g.deadline - now())
	if now() >= g.deadline then
		fire(g)
	elseif g.held and g.by == "finger" and not finger then
		release(g)
	end
end

-- start and stop --------------------------------------------------------------------------------------------

local function open(data: any, machine: Model)
	range.toys = data.toys
	fillShelves(math.huge)
	CombatCam.stop()
	local origin: CFrame = range.origin
	local camera = Workspace.CurrentCamera
	local rarity = Economy.ToyTiers[data.tier].rarity
	local trim, theme = Rarity.Info[rarity].trim, ClawThemes[rarity]
	local g: any = {
		origin = origin, machine = machine, rig = rig(machine, origin), hiddenCharacters = {}, nextHide = 0, frame = 0, parts = {}, frames = {}, count = 0,
		tier = data.tier, stage = data.stage, start = data.start, deadline = data.start + Config.Insert.Time + K.Aim, toys = data.toys, winds = data.winds, slots = shown,
		color = Color3.fromRGB(trim[1], trim[2], trim[3]), theme = theme,
		ball = 0, gust = 0, yaw = 0, target = 0, power = 0, kick = 0, stick = 0, tip = place(Cannon.Muzzle), dots = {},
		shake = 0, eye = origin:PointToObjectSpace(camera.CFrame.Position),
		look = origin:PointToObjectSpace(camera.CFrame.Position + camera.CFrame.LookVector * 12), fov = camera.FieldOfView or 70,
		oldFov = camera.FieldOfView or 70, oldView = camera.CFrame,
	}
	for i = 1, DOTS do
		g.dots[i] = round("AimDot", 0.2, C.text)
	end
	g.shot = makeBall(g.color)
	for _, slot in shown do
		slot.model:restless(true)
	end
	game_ = g
	Delivery.hold()
	setFrozen(true)
	ProximityPromptService.Enabled = false
	Hud.setBusy(true)
	camera.CameraType = Enum.CameraType.Scriptable
	local page, compact, scale = Hud.stage()
	ClawHud.open(page, compact, scale, rarity, g.color, skip, function()
		pressed("finger")
	end)
	ClawHud.setAiming(false)
	ContextActionService:BindActionAtPriority("ToyCannon", onKey, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.F, Enum.KeyCode.A, Enum.KeyCode.D,
		Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight, Enum.KeyCode.Thumbstick1)
	hideAim(g)
	phase(g, "insert")
	Insert.start(g, "fuse", function(fuse)
		g.fuse = fuse
		-- it sits in the breech from here on, and turns with the barrel
		for _, part in if fuse then fuse:GetDescendants() else {} do
			if part:IsA("BasePart") then
				table.insert(g.rig.Barrel, { part = part, offset = origin:ToObjectSpace(part.CFrame) })
			end
		end
		CannonHud.open(rarity, g.color, skipAll)
		Fx.play("claw_start")
		nextBall(g)
	end)
end

-- the server has taken the fuse: open the game, or say that it cannot be shown to get it back
function CannonGame.start(data: any)
	if game_ then
		send("cannonNoshow")
		return
	end
	opening = data
	local began = os.clock()
	local function whole(): Model?
		return range and Machine.complete(Machine.cannon(range.room))
	end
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
		send("cannonNoshow")
	end
end

function CannonGame.leave()
	opening = nil
	local g = game_
	if not g then
		return
	end
	game_ = nil
	if g.thread then
		task.cancel(g.thread)
	end
	Insert.stop(g)
	ContextActionService:UnbindAction("ToyCannon")
	Delivery.stop()
	Reveal.close()
	CannonHud.close()
	ClawHud.close()
	Hud.setBusy(false)
	if g.fuse then
		g.fuse:Destroy()
	end
	g.shot.part:Destroy()
	for _, dot in g.dots do
		dot:Destroy()
	end
	PlayStage.clearWind(g)
	putBack(g)
	PlayStage.showCharacters(g)
	clearToys() -- they were moved about; the server's new toys come in one by one
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = g.oldFov
	camera.CameraType = Enum.CameraType.Custom
	ProximityPromptService.Enabled = true
	setFrozen(false)
end

function CannonGame.onResult(data: any)
	if game_ then
		game_.result = data
		if DevFlags.skip("cutscenes") then
			task.defer(CannonGame.leave)
		end
	end
end

local function inView(at: Vector3): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return (Workspace.CurrentCamera.CFrame.Position - at).Magnitude < K.IdleRange
		or (root ~= nil and (root.Position - at).Magnitude < K.IdleRange)
end

function CannonGame.update(dt: number)
	dt = math.clamp(dt, 1 / 240, 1 / 20)
	local g = game_
	if not g then
		if range and #range.toys > 0 and not toysHidden and Machine.cannon(range.room) and Unbuilt.inRoom(range.room, "cannon") and inView(range.origin.Position) then
			fillShelves(1)
		elseif next(shown) then
			clearToys()
		end
		return
	end
	if os.clock() > g.nextHide then
		g.nextHide = os.clock() + 0.25
		PlayStage.hideCharacters(g)
	end
	if g.phase == "reveal" or g.phase == "done" then
		Reveal.update(dt)
		return
	elseif g.phase == "deliver" then
		if Delivery.inRoom() then
			Delivery.update()
		else
			Reveal.update(dt)
		end
		return
	end
	local seconds = now() - g.start
	g.kick *= math.exp(-7 * dt)
	moveBarrel(g)
	moveSweepers(g, seconds)
	slide(g, seconds)
	if g.phase == "aim" and not g.result then
		drawAim(g)
	end
	moveAll(g)
	if g.phase == "insert" then
		Insert.step(g)
	elseif g.phase == "aim" then
		if g.result then
			skipToPrize(g) -- the server saw a hit this screen did not
			return
		end
		stepAim(g, dt)
	elseif g.phase == "fly" then
		stepFlight(g)
	elseif g.phase == "miss" and os.clock() - g.since >= K.Between then
		nextBall(g)
	end
	if game_ ~= g then
		return
	end
	if g.gust ~= 0 then
		PlayStage.stepWind(g, folder :: Folder, dt, g.gust * 2.6, WIND)
	end
	PlayStage.stepCamera(g, dt)
end

function CannonGame.init(sender: (string, any?) -> (), freeze: (boolean) -> ())
	send, setFrozen = sender, freeze
end

return CannonGame
