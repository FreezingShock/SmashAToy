-- Toy Drop as the player sees it: toys in the cups, the chute, the dice, the fall through the pegs with
-- its nudges, then the toy dropping through its trapdoor with the camera behind it, into the claw
-- machine's own reveal. A click hurries whatever is going on; the fall is never cut short, the capsule
-- only gets heavier and heavier until it is down.
--
-- The server sends every random number before the capsule falls, so this plays the fall at once by the
-- shared rules (Shared/Drop) and only sends the nudges back; the server's answer is what counts.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClawThemes = require(Shared:WaitForChild("Models"):WaitForChild("ClawThemes"))
local Config = require(Shared:WaitForChild("Config"))
local DevFlags = require(Shared:WaitForChild("DevFlags"))
local Drop = require(Shared:WaitForChild("Drop"))
local Drift = require(Shared:WaitForChild("Drift"))
local Economy = require(Shared:WaitForChild("Economy"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local ClawHud = require(script.Parent.ClawHud)
local CombatCam = require(script.Parent.CombatCam)
local Delivery = require(script.Parent.Delivery)
local DropHud = require(script.Parent.DropHud)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Insert = require(script.Parent.Insert)
local Machine = require(script.Parent.Machine)
local Motion = require(script.Parent.Motion)
local Particles = require(script.Parent.Particles)
local PlayStage = require(script.Parent.PlayStage)
local Reveal = require(script.Parent.Reveal)
local Sight = require(script.Parent.Sight)
local Theme = require(script.Parent.Theme)
local Throw = require(script.Parent.Drift)
local ToyModel = require(script.Parent.ToyModel)
local Unbuilt = require(script.Parent.Unbuilt)

local K = Config.Drop
local C = Theme.Colors
local GOLD = Color3.fromRGB(255, 205, 50)
local BIGGER = 1.4 -- a gold peg against a plain one
local OPEN_WAIT = 2 -- seconds a paid drop waits for the machine before the capsule goes back
local HOP = 0.34 -- how high the capsule jumps off a peg
local SHOUT = Vector2.new(0.5, 0.44) -- where the dice say what they did, over the pegs
local WIND = { wide = 5, low = 7.2, high = 12.8, z = -0.5 } -- where its lines blow, from the middle

local DropGame = {}

local player = Players.LocalPlayer
local send: (string, any?) -> ()
local setFrozen: (boolean) -> ()

local board: any = nil -- what the server says is in the machine
local shown: { [number]: { cup: Drop.Cup, toy: any } } = {}
local shownAt: CFrame? = nil
local folder: Folder? = nil
local toysHidden = false
local painted: { [BasePart]: { color: Color3, size: Vector3 } } = {} -- gold pegs, as they were before
local paintedFor: any = nil
local game_: any = nil
local opening: any = nil

function DropGame.playing(): boolean
	return game_ ~= nil
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- places in the machine's space --------------------------------------------------------------------

local function columnX(column: number): number
	return (column - Drop.Edge / 2) * K.Step
end

local function cupX(cup: number): number
	return columnX((cup - 1) * 2)
end

local function rowY(row: number): number
	return K.LastRow + (Drop.Rows - row) * K.Row
end

-- the capsule's middle as it touches a peg of that row
local function restY(row: number): number
	return rowY(row) + (K.Peg + K.Ball) / 2 - 0.04
end

local function bounceAt(row: number): number
	return K.First + (row - 1) * K.Beat
end

local LANDS = bounceAt(Drop.Rows) + K.Last

-- the toys in the cups -------------------------------------------------------------------------------

local function clearCups()
	for _, slot in shown do
		slot.toy:destroy()
	end
	shown = {}
	shownAt = nil
end

local function standing(cup: number): CFrame
	return board.origin * CFrame.new(cupX(cup), K.Floor, K.Deep)
end

local function makeToy(cup: Drop.Cup, at: CFrame): any
	local scale = Drop.size(K, ToyModel.data(cup.id), cup.size)
	local model = ToyModel.new(folder :: Folder, cup.id, scale, at, cup.trait, cup.size, "aura", nil, true)
	-- a lit plate marks one rarer than the machine, or not won yet
	local rarity = cup.rarity or board.tier
	if rarity > board.tier or cup.new then
		local look = Rarity.Info[Economy.toy(rarity).rarity]
		model:base(Color3.fromRGB(look.trim[1], look.trim[2], look.trim[3]), 1.5)
	end
	return model
end

-- brings the toys on show in line with the server's list, `limit` toys at a time
local function fillCups(limit: number)
	if shownAt ~= board.origin then
		clearCups()
		shownAt = board.origin
	end
	if not folder then
		local made = Instance.new("Folder")
		made.Name = "DropToys"
		made.Parent = if toysHidden then nil else Workspace
		folder = made
	end
	for i, cup in board.cups do
		local slot = shown[i]
		if not slot or slot.cup ~= cup then
			if limit <= 0 then
				return
			end
			limit -= 1
			if slot then
				slot.toy:destroy()
			end
			shown[i] = { cup = cup, toy = makeToy(cup, standing(i)) }
		end
	end
end

-- gold pegs --------------------------------------------------------------------------------------------

local function gild(machine: Model, pegs: { [string]: boolean })
	local group = machine:FindFirstChild("Pegs")
	for peg in pegs do
		local part = group and group:FindFirstChild("Peg_" .. peg) :: BasePart?
		if part and not painted[part] then
			painted[part] = { color = part.Color, size = part.Size }
			part.Color, part.Size = GOLD, part.Size * Vector3.new(1, BIGGER, BIGGER)
		end
	end
end

local function unpaint()
	for part, was in painted do
		part.Color, part.Size = was.color, was.size
	end
	table.clear(painted)
	paintedFor = nil
end

local function paint(machine: Model)
	local key = `{machine:GetAttribute("Look")} {tostring(board.lit)}`
	if paintedFor ~= key then
		unpaint()
		gild(machine, board.lit)
		-- pegs that have not loaded yet are painted when they have
		paintedFor = if Machine.wholeDrop(board.room) then key else nil
	end
end

function DropGame.setCups(data: any)
	board = data
end

-- out of sight while the machine turns into its next stage
function DropGame.showToys(on: boolean)
	toysHidden = not on
	if folder then
		folder.Parent = if on then Workspace else nil
	end
	unpaint()
end

-- the machine's moving parts --------------------------------------------------------------------------

local function rig(machine: Model, origin: CFrame): any
	local out: any = { chute = {}, doors = {}, cards = {}, pegs = {}, rest = {} }
	local function take(list: { any }, part: BasePart, more: any?)
		local entry = more or {}
		entry.part, entry.offset = part, origin:ToObjectSpace(part.CFrame)
		out.rest[part] = part.CFrame
		table.insert(list, entry)
	end
	for _, part in PlayStage.partsOf(machine, "Chute") do
		take(out.chute, part)
	end
	for _, part in PlayStage.partsOf(machine, "Doors") do
		local cup, side = string.match(part.Name, "^Door(%d)([LR])$")
		if cup then
			take(out.doors, part, { cup = tonumber(cup), side = if side == "L" then -1 else 1 })
		end
	end
	for _, part in PlayStage.partsOf(machine, "Cards") do
		local cup = tonumber(string.match(part.Name, "^Card(%d)$") or "")
		if cup then
			take(out.cards, part, { cup = cup })
		end
	end
	for _, part in PlayStage.partsOf(machine, "Pegs") do
		out.pegs[string.gsub(part.Name, "^Peg_", "")] = part
	end
	return out
end

local function moveChute(g: any, column: number)
	g.chuteX = columnX(column)
	local at = g.origin * CFrame.new(g.chuteX, 0, 0)
	for i, item in g.rig.chute do
		g.chuteParts[i], g.chuteFrames[i] = item.part, at * item.offset
	end
	Workspace:BulkMoveTo(g.chuteParts, g.chuteFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- `open` 0 to 1: the two halves of a cup's floor swing down from its walls
local function moveDoors(g: any, cup: number, open: number)
	for _, item in g.rig.doors do
		if item.cup == cup then
			local hinge = CFrame.new(cupX(cup) + item.side * (K.Step - 0.03), K.Floor - 0.02, 0)
			item.part.CFrame = g.origin * hinge * CFrame.Angles(0, 0, item.side * open * math.rad(94)) * hinge:Inverse() * item.offset
		end
	end
end

-- a capsule: two half-sunk balls and a band
local function capsule(parent: Instance, color: Color3, glow: Color3): any
	local out: any = { parts = {}, offsets = {} }
	local model = Instance.new("Model")
	model.Name = "Capsule"
	local function part(shape: Enum.PartType, size: Vector3, offset: CFrame, tint: Color3, material: Enum.Material)
		local made = Instance.new("Part")
		made.Shape, made.Size, made.Color, made.Material = shape, size, tint, material
		made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch, made.CastShadow = true, false, false, false, false
		made.Parent = model
		table.insert(out.parts, made)
		table.insert(out.offsets, offset)
	end
	local d = K.Ball
	part(Enum.PartType.Ball, Vector3.one * d * 0.95, CFrame.new(0, 0.045, 0), color, Enum.Material.SmoothPlastic)
	part(Enum.PartType.Ball, Vector3.one * d * 0.95, CFrame.new(0, -0.045, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	part(Enum.PartType.Cylinder, Vector3.new(0.12, d * 1.02, d * 1.02), CFrame.Angles(0, 0, math.pi / 2), glow, Enum.Material.Neon)
	-- a ribbon behind it, for the fall
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(-d * 0.36, 0, 0), Vector3.new(d * 0.36, 0, 0)
	a.Parent, b.Parent = out.parts[1], out.parts[1]
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Lifetime, trail.LightEmission, trail.FaceCamera = 0.18, 0.7, true
	trail.Color = ColorSequence.new(glow, color)
	trail.Transparency = NumberSequence.new(0.45, 1)
	trail.Enabled = false
	trail.Parent = out.parts[1]
	out.trail = trail
	model.Parent = parent
	out.model = model
	return out
end

local function moveBall(g: any, x: number, y: number, turn: number)
	g.ballAt = Vector3.new(x, y, K.Deep)
	local at = g.origin * CFrame.new(g.ballAt) * CFrame.Angles(0.35, 0, turn)
	for i, part in g.ball.parts do
		part.CFrame = at * g.ball.offsets[i]
	end
end

-- camera ------------------------------------------------------------------------------------------------

local function viewBoard(g: any)
	PlayStage.view(g, Vector3.new(0, 9.9, 17.6), Vector3.new(0, 9.1, 0), 50, 7)
end

local function viewFall(g: any)
	local at = g.ballAt
	PlayStage.view(g, Vector3.new(at.X * 0.25, 7.4 + at.Y * 0.16, 16), Vector3.new(at.X * 0.35, 5.9 + at.Y * 0.2, 0), 49, 5)
end

-- phases --------------------------------------------------------------------------------------------------

local function phase(g: any, name: string)
	g.phase, g.since = name, os.clock()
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

local function wait(seconds: number)
	Motion.over(seconds, function() end)
end

local function putBack(g: any)
	for part, cframe in g.rig.rest do
		part.CFrame = cframe
	end
	PlayStage.hide(g.hidden, false)
end

local function deliver(g: any)
	if game_ ~= g then
		return
	end
	phase(g, "deliver")
	scene(g, function()
		if Delivery.run(g.result, function()
			putBack(g)
		end, g.oldView) then
			g.oldView = Workspace.CurrentCamera.CFrame -- it ended facing the toy on the pad: keep that
		end
		task.defer(DropGame.leave)
	end)
end

-- the server's word on the win normally arrives while the toy falls
local function waitForResult(g: any): boolean
	local waited = os.clock()
	while not g.result and os.clock() - waited < 6 do
		RunService.RenderStepped:Wait()
	end
	if not g.result then
		task.defer(DropGame.leave)
	end
	return g.result ~= nil
end

local function showPrize(g: any, quick: boolean)
	phase(g, "done")
	Reveal.show(g.result, quick)
	wait(Config.Claw.AutoClose)
	task.defer(deliver, g)
end

-- where the capsule comes down with the nudges made so far, sent once
local function settle(g: any)
	if not g.settled then
		g.settled = true
		g.path = Drop.path(Economy, g.column, g.lean, g.rolls, g.nudges)
		g.cup = Drop.cupAt(g.path[#g.path])
		send("dropLand", { nudges = g.nudges })
	end
end

-- a cup's toy is another one now, or has another trait
local function remake(g: any, cup: number, quick: boolean)
	local slot, held = g.slots[cup], g.cups[cup]
	slot.toy:destroy()
	slot.toy = makeToy(held, g.origin * CFrame.new(cupX(cup), K.Floor, K.Deep))
	if not quick then
		Particles.play("reveal", g.origin * Vector3.new(cupX(cup), K.Floor + 0.6, K.Deep),
			{ rarity = Economy.toy(held.rarity or g.tier).rarity, trait = held.trait, tier = held.rarity, scale = 0.16 })
	end
end

local stepSlide: (any, number) -> ()

-- the toys that are still on their way to another cup are there now
local function finishSlide(g: any)
	if g.sliding then
		g.sliding = 1
		stepSlide(g, 0)
	end
end

-- Every die up to number `count` has hit: what each does to the board. `quick` for those the player skipped.
local function playCards(g: any, count: number, quick: boolean)
	local cards = g.rolls.cards
	for i = g.played + 1, count do
		local card = cards[i]
		local still = quick or i < count
		g.played = i
		local wind, fresh = Drop.wind(card), {}
		g.lean += wind * Economy.Drop.gust
		if wind ~= 0 and not still then
			Fx.play("arrow_push", 1.2)
			g.shake = 0.15
		end
		for _, peg in card.pegs or {} do
			g.lit[peg], fresh[peg] = true, true
		end
		gild(g.machine, fresh)
		for peg in if still then {} else fresh do
			local part = g.rig.pegs[peg]
			if part then
				Particles.play("push_gold", part.Position, { scale = 0.5 })
			end
		end
		local moves = Drop.moves(card)
		if moves then
			finishSlide(g)
			local slots, cups = {}, {}
			for cup, to in moves do
				local slot = g.slots[cup]
				slots[to], cups[to] = slot, g.cups[cup]
				slot.cup = to
				slot.wraps = card.id == "shift" and math.abs(to - cup) > 1
			end
			g.slots, g.cups = slots, cups
			g.sliding = if still then 1 else 0
			if still then
				finishSlide(g)
			else
				Fx.play("claw_motor", 0.8)
			end
		elseif card.id == "trait" then
			finishSlide(g)
			local before = g.cups
			g.cups = Drift.gift(before, card.trait :: string)
			for cup, held in g.cups do
				if held ~= before[cup] then
					remake(g, cup, still)
				end
			end
		end
		if i == g.turnsAt then
			-- the last rare roll that changes what is in the cups: the server has said what they hold now
			finishSlide(g)
			local before = g.cups
			g.cups = g.final
			for cup, held in g.cups do
				local was = before[cup]
				if held.id ~= was.id or held.trait ~= was.trait or held.size ~= was.size then
					remake(g, cup, still)
				end
			end
		end
	end
end

-- the toys and the boards behind them, on their way to the next cup
function stepSlide(g: any, dt: number)
	if not g.sliding then
		return
	end
	g.sliding = math.min(1, g.sliding + dt / K.Slide)
	local f = Motion.smooth(g.sliding)
	for _, slot in g.slots do
		local x = Motion.lerp(slot.x, cupX(slot.cup), f)
		local arc = math.sin(f * math.pi)
		-- the one going round to the other end passes over the walls, in front of the rest
		local y, z = arc * (if slot.wraps then 2 else 0.5), if slot.wraps then arc * 1.4 else 0
		slot.toy:move(g.origin * CFrame.new(x, K.Floor + y, K.Deep + z))
		for _, item in slot.cards do
			item.part.CFrame = g.origin * CFrame.new(x - slot.home, 0, 0) * item.offset
		end
		if g.sliding == 1 then
			slot.x = x
		end
	end
	if g.sliding == 1 then
		g.sliding = nil
	end
end

local function startFall(g: any)
	finishSlide(g)
	phase(g, "fall")
	DropHud.phase("fall")
	local pushes = Drop.pushes(Economy, g.rolls.cards)
	DropHud.pushes(pushes)
	g.row, g.columns, g.touched = 1, { g.column }, 0
	g.nudges, g.left = table.create(Drop.Rows, 0), pushes
	g.fell, g.rush = 0, 1
	g.ball.trail.Enabled = true
	Fx.play("claw_open", 1.2)
end

-- The player will not wait: the fall as it stands, heavier with every moment until the capsule is down.
-- `toPrize` also leaves out the toy's own fall after it.
local function hurry(g: any, toPrize: boolean)
	g.toPrize = g.toPrize or toPrize
	if not g.hurried then
		g.hurried = true
		settle(g)
		DropHud.phase("hurry")
		Fx.play("arrow_fly", 0.8)
	end
end

-- the dice are done with, whether they were watched or not
local function dealOut(g: any)
	Throw.close()
	playCards(g, #g.rolls.cards, true)
	startFall(g)
end

-- the chute has stopped: the player's dice tumble until the server says what they show, then hit the board
local function deal(g: any)
	phase(g, "cards")
	DropHud.phase("cards")
	Throw.open({
		dice = g.dice, tier = g.tier, x = 0, z = 0, toys = {}, hud = DropHud.layer(), words = SHOUT,
		claw = function()
			return g.origin * Vector3.new(g.chuteX or 0, K.Mouth - 0.4, K.Deep)
		end,
		onHit = function(_, _, _, count)
			playCards(g, count, false)
		end,
		onSkip = function() end,
	})
	if g.rolls then
		Throw.deal(g.rolls.cards, g.hits)
	end
	scene(g, function()
		if Throw.run(K.Lost) then
			dealOut(g)
		else
			task.defer(DropGame.leave) -- the stop never arrived; the server finishes the drop by itself
		end
	end)
end

local function stop(g: any)
	if g.phase ~= "chute" then
		return
	end
	local at = math.min(now(), g.deadline)
	send("dropStop", { time = now() })
	g.column = Drop.hole(Economy, Drop.chute(Economy, at - g.start))
	Fx.play("claw_lower")
	g.shake = 0.12
	deal(g)
end

local skipToPrize: (any) -> ()

-- the toy goes down through the floor of its cup, and the camera after it
local function dive(g: any)
	settle(g)
	g.ball.trail.Enabled = false
	if g.toPrize then
		skipToPrize(g)
		return
	end
	phase(g, "land")
	DropHud.phase("land")
	local cup, x = g.cup, cupX(g.cup)
	local slot = g.slots[cup]
	-- a Twin Grab: the floor next door opens as well
	local beside = if Drift.twin(g.rolls.cards) then Drop.beside(cup) else nil
	local twin = beside and g.slots[beside].toy
	local twinAt = twin and twin.cframe
	scene(g, function()
		ClawHud.tip(if UserInputService.TouchEnabled then "Tap to skip" else "Click to skip")
		-- the capsule bursts over the toy
		g.ball.model.Parent = nil
		local at = g.origin * Vector3.new(x, K.Floor + slot.toy.height + 0.2, K.Deep)
		Particles.play("drop", at, { color = g.color, tier = g.tier })
		Particles.play("confetti", at, { color = g.color, scale = 0.6 })
		Fx.play("claw_prize", 1.3)
		g.shake = 0.3
		PlayStage.view(g, Vector3.new(x * 0.94, 7.4, 5.4), Vector3.new(x, 4.4, 0), 52, 9)
		local start = slot.toy.cframe
		-- a hop of joy, then the floor is gone
		task.delay(K.Open * 0.4, function()
			if g.phase == "land" then
				PlayStage.view(g, Vector3.new(x, 7.1, 2.9), Vector3.new(x, 4, 0), 62, 12)
			end
		end)
		Motion.over(K.Open, function(t)
			slot.toy:move(start * CFrame.new(0, 0.45 * math.sin(t * math.pi), 0))
			moveDoors(g, cup, Motion.into(math.max(0, t * 1.6 - 0.6)))
			if beside then
				moveDoors(g, beside, Motion.into(math.max(0, t * 1.6 - 0.6)))
			end
		end)
		Fx.play("claw_open")
		local eye, look = g.eye, g.look
		local began = os.clock()
		Motion.over(K.Dive, function()
			local t = os.clock() - began
			slot.toy:move(start * CFrame.new(0, -32 * t * t, 0) * CFrame.Angles(t * 0.8, t * 2, 0))
			if twin then
				twin:move(twinAt * CFrame.new(0, -32 * t * t, 0) * CFrame.Angles(t * 0.6, -t * 2, 0))
			end
			-- in over the front of the cup, then straight down its shaft behind the toy
			local f = Motion.smooth(math.min(1, t / (K.Dive - 0.06)))
			local over = Vector3.new(x, 6.9, K.Deep - 0.3)
			g.eye = eye:Lerp(over, f):Lerp(over:Lerp(Vector3.new(x, 3, K.Deep), f), f)
			g.look = look:Lerp(Vector3.new(x, -6, K.Deep - 0.5), math.min(1, f * 1.5))
			PlayStage.view(g, g.eye, g.look, 78, 9)
			ClawHud.cover(g.color, math.clamp((t - (K.Dive - 0.15)) / 0.14, 0, 1))
		end)
		slot.toy.model.Parent = nil
		phase(g, "reveal")
		Reveal.fall(g.color, g.theme, g.tier, g.cups[cup])
		if waitForResult(g) then
			Reveal.hush()
			showPrize(g, false)
		end
	end)
end

-- To the finished reveal, from anywhere after the chute. The capsule still falls all the way first.
function skipToPrize(g: any)
	if not g.rolls then
		return -- the server has not said what happens yet
	end
	if g.phase == "cards" then
		if Throw.skip() then -- not while a huge roll is still to be seen
			scene(g, function()
				dealOut(g)
				hurry(g, true)
			end)
		end
		return
	elseif g.phase == "fall" and g.fell < LANDS then
		hurry(g, true)
		return
	end
	phase(g, "skip")
	DropHud.phase("land")
	scene(g, function()
		if waitForResult(g) then
			ClawHud.cover(g.color, 0)
			g.ball.model.Parent = nil
			g.slots[g.cup].toy.model.Parent = nil
			Reveal.jump(g.color, g.theme, g.tier, g.cups[g.cup])
			showPrize(g, true)
		end
	end)
end

local function nudge(g: any, way: number)
	if g.phase ~= "fall" or g.hurried or g.left <= 0 or g.row > Drop.Rows or g.nudges[g.row] ~= 0 then
		return
	end
	local row = g.row
	local early = math.max(1e-3, bounceAt(row) - g.fell)
	g.nudges[row] = way * early
	g.left -= 1
	DropHud.nudged(g.left)
	local result = Drop.judge(Economy, early, g.rolls.grips[row])
	local at = g.origin * (g.ballAt + Vector3.new(0, 0.7, 0))
	local wall = g.columns[row] <= 0 or g.columns[row] >= Drop.Edge
	if result == "Miss" or wall then
		DropHud.floater(if early > Economy.Drop.good then "TOO SOON!" elseif wall then "WALL!" else "SLIPPED!", C.red, at)
		Fx.play("brace_early")
	else
		DropHud.floater(if result == "Perfect" then "PERFECT!" else "NUDGED!", if result == "Perfect" then C.gold else C.green, at)
		Fx.play(if result == "Perfect" then "brace_perfect" else "brace_good")
		Particles.play("brace", at, { color = if result == "Perfect" then C.gold else C.green, scale = 0.6 })
	end
	g.shake, g.tilt = 0.2, way
end

-- the capsule reaches a peg
local function bounce(g: any, row: number)
	local column = g.columns[row]
	g.columns[row + 1] = Drop.step(column, g.lean, g.rolls.bounces[row], Drop.push(Economy, g.nudges[row], g.rolls.grips[row]))
	g.row = row + 1
	local peg = Drop.peg(row, column)
	local part = g.rig.pegs[peg]
	if g.lit[peg] then
		g.touched += 1
		local at = g.origin * Vector3.new(columnX(column), rowY(row), 0.6)
		DropHud.floater(`+{math.round(Economy.Drop.pegValue * 100)}%`, C.gold, at)
		Particles.play("push_gold", at, { scale = 0.6 })
		Fx.play("arrow_gold", 1 + g.touched * 0.12)
	else
		Fx.play("claw_touch", 1.1 + row * 0.09)
	end
	if part then
		local own = if painted[part] then GOLD else part.Color
		-- the peg flashes white and cools down again
		part.Color = Color3.new(1, 1, 1)
		task.delay(0.12, function()
			part.Color = own
		end)
	end
end

local function stepFall(g: any, dt: number)
	if g.hurried then
		g.rush = math.min(K.RushMost, g.rush + K.Rush * dt)
	end
	g.fell = math.min(LANDS, g.fell + dt * g.rush)
	local t = g.fell
	while g.row <= Drop.Rows and t >= bounceAt(g.row) do
		bounce(g, g.row)
	end
	local row = g.row -- the one it is on its way to; one past the last is the cup
	local x1 = columnX(g.columns[row])
	local turn = t * 5
	if row == 1 then
		local s = t / K.First
		-- it leaves the chute wherever that hangs, and slants a little toward the nearest peg or wall
		moveBall(g, Motion.lerp(g.chuteX, x1, s), Motion.lerp(K.Mouth, restY(1), s * s), turn)
	else
		local last = row > Drop.Rows
		local s = (t - bounceAt(row - 1)) / (if last then K.Last else K.Beat)
		local y0 = restY(row - 1)
		local y1 = if last then K.Floor + g.slots[Drop.cupAt(g.columns[row])].toy.height + 0.3 else restY(row)
		moveBall(g, Motion.lerp(columnX(g.columns[row - 1]), x1, s), Motion.lerp(y0, y1, if last then s * s else s) + 4 * HOP * s * (1 - s), turn)
	end
	if t >= LANDS then
		dive(g)
		return
	end
	local ringed = not g.hurried and row <= Drop.Rows and g.left > 0 and g.nudges[row] == 0
	local left = if ringed then bounceAt(row) - t else 0
	DropHud.hoop(if ringed then g.origin * g.ballAt else nil, math.clamp(left / K.Beat, 0, 1), left <= Economy.Drop.good)
	viewFall(g)
end

-- the numbers under the cups
local function stepOdds(g: any)
	local column, row = g.column, 1
	if g.phase == "chute" then
		column = Drop.hole(Economy, Drop.chute(Economy, now() - g.start))
	elseif g.phase == "fall" then
		column, row = g.columns[g.row], g.row
	end
	DropHud.odds(Drop.odds(column, row, g.lean), g.cups, g.places, g.below, Drop.gold(Economy, g.touched or 0) * (if g.rolls then Drift.value(Economy, table.move(g.rolls.cards, 1, g.played, 1, {})) else 1), Pool.pay(Economy, g.tier, g.stage),
		function(id)
			return ToyModel.data(id).name
		end, g.tier)
end

-- input ---------------------------------------------------------------------------------------------------

-- any press that is not a nudge: it ends the phase, whichever it is
local function press()
	local g = game_
	if not g or os.clock() - g.since < K.Skip then
		return
	end
	if g.phase == "insert" then
		Insert.skip(g)
	elseif g.phase == "chute" then
		stop(g)
	elseif g.phase == "cards" and g.rolls then
		if Throw.skip() then
			scene(g, function()
				dealOut(g)
			end)
		end
	elseif g.phase == "fall" then
		hurry(g, g.hurried) -- a second click also skips the toy's fall
	elseif g.phase == "land" or g.phase == "reveal" then
		skipToPrize(g)
	elseif g.phase == "done" then
		if Reveal.finished() then
			deliver(g)
		else
			Reveal.finish()
		end
	elseif g.phase == "deliver" and os.clock() - g.since >= Config.Claw.SkipAfter then
		DropGame.leave()
	end
end

-- for the film kit (Film.luau): the button, and what the game is doing
DropGame.press = press
function DropGame.phase(): string?
	return game_ and game_.phase
end

local LEFT = { [Enum.KeyCode.A] = true, [Enum.KeyCode.Left] = true, [Enum.KeyCode.ButtonL1] = true, [Enum.KeyCode.DPadLeft] = true }
local RIGHT = { [Enum.KeyCode.D] = true, [Enum.KeyCode.Right] = true, [Enum.KeyCode.ButtonR1] = true, [Enum.KeyCode.DPadRight] = true }

-- start and stop --------------------------------------------------------------------------------------------

local function open(data: any, machine: Model)
	board.cups, board.lit = data.cups, data.lit
	fillCups(math.huge)
	CombatCam.stop()
	paint(machine)
	local origin: CFrame = board.origin
	local camera = Workspace.CurrentCamera
	local rarity = Economy.ToyTiers[data.tier].rarity
	local trim, theme = Rarity.Info[rarity].trim, ClawThemes[rarity]
	local hidden = {}
	local front = machine:FindFirstChild("Front")
	for _, d in if front then front:GetDescendants() else {} do
		table.insert(hidden, d)
	end
	local g: any = {
		origin = origin, machine = machine, rig = rig(machine, origin), hidden = hidden, hiddenCharacters = {}, nextHide = 0,
		dice = data.dice, tier = data.tier, stage = data.stage, start = data.start, deadline = data.deadline,
		color = Color3.fromRGB(trim[1], trim[2], trim[3]), theme = theme, pegColor = Color3.fromRGB(theme.glow[1], theme.glow[2], theme.glow[3]),
		cups = data.cups, lit = table.clone(data.lit), lean = 0, played = 0, chuteParts = {}, chuteFrames = {}, slots = {}, places = {}, below = origin:VectorToWorldSpace(Vector3.new(0, -0.55, 0)),
		shake = 0, eye = origin:PointToObjectSpace(camera.CFrame.Position),
		look = origin:PointToObjectSpace(camera.CFrame.Position + camera.CFrame.LookVector * 12), fov = camera.FieldOfView or 70,
		oldFov = camera.FieldOfView or 70, oldView = camera.CFrame,
	}
	for cup = 1, Drop.Cups do
		local slot = { cup = cup, x = cupX(cup), home = cupX(cup), toy = shown[cup].toy, cards = {} }
		for _, item in g.rig.cards do
			if item.cup == cup then
				table.insert(slot.cards, item)
			end
		end
		g.slots[cup] = slot
		g.places[cup] = origin * Vector3.new(cupX(cup), K.Floor - 0.3, 1.4)
	end
	game_ = g
	Delivery.hold()
	setFrozen(true)
	ProximityPromptService.Enabled = false
	Hud.setBusy(true)
	camera.CameraType = Enum.CameraType.Scriptable
	local page, compact, scale = Hud.stage()
	ClawHud.open(page, compact, scale, rarity, g.color, press, press)
	ClawHud.setAiming(false)
	ContextActionService:BindActionAtPriority("ToyDrop", function(_, inputState, input)
		if inputState == Enum.UserInputState.Begin then
			local key = if input then input.KeyCode else Enum.KeyCode.Space
			if LEFT[key] then
				nudge(g, -1)
			elseif RIGHT[key] then
				nudge(g, 1)
			elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonB then
				if g.phase == "cards" or g.phase == "fall" or g.phase == "land" or g.phase == "reveal" then
					skipToPrize(g)
				end
			else
				press()
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.F, Enum.KeyCode.A, Enum.KeyCode.D, Enum.KeyCode.Left, Enum.KeyCode.Right,
		Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight)
	g.ball = capsule(folder :: Folder, g.color, g.pegColor)
	g.column = Drop.hole(Economy, Drop.chute(Economy, now() - g.start))
	g.ball.model.Parent = nil
	phase(g, "insert")
	Insert.start(g, "capsule", function()
		PlayStage.hide(hidden, true)
		DropHud.open({
			rarity = rarity,
			color = g.color,
			stop = press,
			nudge = function(way)
				nudge(g, way)
			end,
			skip = function()
				skipToPrize(g)
			end,
		})
		-- up the tube and into the jaws of the chute
		g.ball.model.Parent = folder
		Particles.play("brace", origin * Vector3.new(g.chuteX or 0, K.Mouth, K.Deep), { color = g.color, scale = 0.6 })
		Fx.play("claw_start")
		phase(g, "chute")
		viewBoard(g)
	end)
end

-- the server has taken the capsule: open the game, or say that it cannot be shown to get it back
function DropGame.start(data: any)
	if game_ then
		send("dropNoshow")
		return
	end
	opening = data
	local began = os.clock()
	local function whole(): Model?
		return board and Machine.wholeDrop(board.room)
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
		send("dropNoshow")
	end
end

function DropGame.leave()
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
	ContextActionService:UnbindAction("ToyDrop")
	Delivery.stop()
	Reveal.close()
	DropHud.close()
	Throw.close()
	ClawHud.close()
	Hud.setBusy(false)
	g.ball.model:Destroy()
	PlayStage.clearWind(g)
	putBack(g)
	PlayStage.showCharacters(g)
	unpaint()
	clearCups() -- they were moved about; the server's new toys come in one by one
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = g.oldFov
	Sight.giveBack(g.oldView)
	ProximityPromptService.Enabled = true
	setFrozen(false)
end

function DropGame.onRolls(data: any)
	local g = game_
	if g then
		Insert.now(g)
		g.column, g.rolls, g.hits, g.final, g.turnsAt = data.column, data.rolls, data.hits, data.cups, Drift.turnsAt(data.rolls.cards)
		Throw.deal(data.rolls.cards, data.hits)
		if g.phase == "chute" then
			-- the server let go by itself while this screen stood still: from the hole it chose
			moveChute(g, g.column)
			deal(g)
		end
	end
end

function DropGame.onResult(data: any)
	if game_ then
		game_.result = data
		if DevFlags.skip("cutscenes") then
			task.defer(DropGame.leave)
		end
	end
end

local function inView(at: Vector3): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return (Workspace.CurrentCamera.CFrame.Position - at).Magnitude < Config.Claw.IdleRange
		or (root ~= nil and (root.Position - at).Magnitude < Config.Claw.IdleRange)
end

function DropGame.update(dt: number)
	dt = math.clamp(dt, 1 / 240, 1 / 20)
	local g = game_
	if not g then
		local machine = board and Machine.drop(board.room)
		if machine and not toysHidden and Unbuilt.inRoom(board.room, "drop") and inView(board.origin.Position) then
			fillCups(1)
			paint(machine)
		elseif next(shown) then
			clearCups()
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
	if g.phase == "insert" then
		moveChute(g, Drop.chute(Economy, now() - g.start)) -- already sweeping, still empty
		Insert.step(g)
	elseif g.phase == "chute" then
		if now() >= g.deadline then
			stop(g)
		else
			local at = Drop.chute(Economy, now() - g.start)
			local hole = Drop.hole(Economy, at)
			if hole ~= g.column then
				Fx.play("claw_motor", 1.3)
			end
			g.column = hole
			moveChute(g, at)
			moveBall(g, g.chuteX, K.Mouth, 0)
			DropHud.clock(g.deadline - now())
		end
	elseif g.phase == "cards" then
		moveBall(g, g.chuteX, K.Mouth, 0) -- the chute stays right where it was stopped
	elseif g.phase == "fall" then
		stepFall(g, dt)
	end
	stepSlide(g, dt)
	if g.lean ~= 0 then
		PlayStage.stepWind(g, folder :: Folder, dt, g.lean * 42, WIND)
	end
	PlayStage.stepCamera(g, dt)
	if g.phase == "chute" or g.phase == "cards" or g.phase == "fall" then
		stepOdds(g)
	end
end

function DropGame.init(sender: (string, any?) -> (), freeze: (boolean) -> ())
	send, setFrozen = sender, freeze
	-- the hints name the buttons of whatever was pressed last, in the menu as well
	UserInputService.InputBegan:Connect(function(input)
		DropHud.pressed(input.UserInputType)
	end)
end

return DropGame
