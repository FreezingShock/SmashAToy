-- A ride down the Worker Chute as the player sees it: a new worker, still only a shape in the color of their
-- rarity so far, floats down the glass tower. On each floor a card says what it brings, wind blows them over
-- or the doors slide, and the door they land on opens. Once a ride the fan blows them up again. After the
-- last floor they dive down the pipe, the camera behind them, into the reveal all machines share. What a door
-- gives floats up to its label (ChuteHud).
--
-- The server rolls one floor at a time (server/WorkerChute): "rideFloor" is one floor, "rideOn" answers
-- it, "rideDone" is the worker. A click skips to the result; nothing here decides anything.
local ContextActionService = game:GetService("ContextActionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClawThemes = require(Shared:WaitForChild("Models"):WaitForChild("ClawThemes"))
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local WorkerRoll = require(Shared:WaitForChild("WorkerRoll"))
local Workers = require(Shared:WaitForChild("Workers"))

local ChuteHud = require(script.Parent.ChuteHud)
local ClawHud = require(script.Parent.ClawHud)
local CombatCam = require(script.Parent.CombatCam)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Icons = require(script.Parent.Icons)
local Machine = require(script.Parent.Machine)
local Motion = require(script.Parent.Motion)
local Particles = require(script.Parent.Particles)
local Lens = require(script.Parent.Lens)
local PlayStage = require(script.Parent.PlayStage)
local Reveal = require(script.Parent.Reveal)
local Sight = require(script.Parent.Sight)
local Theme = require(script.Parent.Theme)
local WorkerActor = require(script.Parent.WorkerActor)
local WorkerCard = require(script.Parent.WorkerCard)
local WorkerRig = require(script.Parent.WorkerRig)
local WorkerReveal = require(script.Parent.WorkerReveal)
local C = Theme.Colors

local K = Config.Chute
local TALL = 1.62 -- the worker in the tower
local HANG = 0.62 -- how far a door's card hangs under it
local RUSH = 6 -- how much faster the labels fill in after a second click
local LOST = 6 -- seconds without the server's answer before the show gives up
local WIND = { wide = K.Half, low = 3, high = K.Top + 2, z = 0.4 }
-- how much faster than a toy's the reveal plays, by rarity: a common face is quick, a rare one keeps its show
local PACE = { 2.4, 2.2, 1.9, 1.5, 1.2, 1, 1 }
local WORDS = { star = "+1 STAR", spark = "TRAIT!", coffee = "+1 LEVEL" }
local TWICE = { star = "+2 STARS", spark = "TWO TRAITS!", coffee = "+2 LEVELS" }

local ChuteGame = {}

local send: (string, any?) -> ()
local setFrozen: (boolean) -> ()
local g_: any = nil

function ChuteGame.playing(): boolean
	return g_ ~= nil
end

-- where the ride is; the film kit (client/Film.luau) waits for "done"
function ChuteGame.phase(): string?
	return g_ and g_.phase
end

local function rowY(floor: number): number
	return K.Top - (floor - 1) * K.Step
end

local function across(share: number): number
	return (share * 2 - 1) * K.Half
end

-- like Motion.over, but it can be hurried
local function over(g: any, seconds: number, step: (number) -> ())
	local t = 0
	while true do
		step(math.min(1, t / seconds))
		if t >= seconds then
			return
		end
		t += RunService.RenderStepped:Wait() * g.rush
	end
end

local function place(g: any, x: number, y: number, lean: number?)
	g.at = Vector3.new(x, y, K.Deep)
	g.actor:move(g.origin * CFrame.new(g.at) * CFrame.Angles(0, 0, lean or 0))
end

local function follow(g: any, y: number)
	-- the row of labels is at the top, so the floor sits a little under the middle
	PlayStage.view(g, Vector3.new(0, y + 2.2, 12.6), Vector3.new(0, y + 0.95, 0), 47, 9)
end

-- the doors of a floor -------------------------------------------------------------------------------

local function box(g: any, name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.Color, part.Material = name, size, color, material
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Parent = g.folder
	return part
end

-- A slab as wide as the door is likely, a lit edge, and a card hanging under it with its picture.
local function makeDoor(g: any, door: any): any
	local info = WorkerRoll.DoorInfo[door.id]
	local color = WorkerCard.rgb(info.color)
	local wide = math.max(0.12, (door.to - door.from) * K.Half * 2 - 0.08)
	local out = { id = door.id, x = across((door.from + door.to) / 2), wide = wide, color = color, open = 0, parts = {} }
	local function add(name: string, size: Vector3, offset: CFrame, tint: Color3, material: Enum.Material): Part
		local part = box(g, name, size, tint, material)
		table.insert(out.parts, { part = part, offset = offset, color = tint })
		return part
	end
	add("Door", Vector3.new(wide, 0.2, 2.1), CFrame.new(0, -0.1, 0), color:Lerp(C.window, 0.25), Enum.Material.SmoothPlastic)
	add("DoorEdge", Vector3.new(wide, 0.1, 0.12), CFrame.new(0, -0.06, 1.08), color, Enum.Material.Neon)
	local card = add("DoorCard", Vector3.new(wide, HANG, 0.1), CFrame.new(0, -0.14 - HANG / 2, 1.04), color:Lerp(C.window, 0.62), Enum.Material.SmoothPlastic)
	if wide > 0.4 then
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back -- the front of the machine
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud, gui.LightInfluence = 80, 0
		gui.Parent = card
		local size = math.floor(math.min(HANG, wide) * 80 * 0.92)
		local icon = Icons.new(info.icon, size, gui)
		icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	end
	return out
end

-- `slide` shifts the whole row, and what leaves on one side comes in on the other
local function placeDoor(g: any, door: any, y: number, slide: number)
	local x = (door.x + slide + K.Half) % (K.Half * 2) - K.Half
	-- the hinge is at the back, so an open door hangs out of the way
	local hinge = CFrame.new(x, y, -1.05) * CFrame.Angles(math.rad(-96) * door.open, 0, 0) * CFrame.new(0, 0, 1.05)
	for _, piece in door.parts do
		piece.part.CFrame = g.origin * hinge * piece.offset
	end
end

local function clearDoors(row: any)
	for _, door in row.doors do
		for _, piece in door.parts do
			piece.part:Destroy()
		end
	end
end

local function setRow(g: any, number: number, floor: any)
	if g.row then
		clearDoors(g.row)
	end
	local row = { number = number, y = rowY(number), doors = {}, landed = nil :: any }
	for _, door in floor.doors do
		local made = makeDoor(g, door)
		table.insert(row.doors, made)
		if floor.x >= door.from and floor.x <= door.to and not row.landed then
			row.landed = made
		end
	end
	row.landed = row.landed or row.doors[#row.doors]
	g.row = row
end

local function placeRow(g: any, slide: number)
	for _, door in g.row.doors do
		placeDoor(g, door, g.row.y, slide)
	end
end

-- the show ---------------------------------------------------------------------------------------------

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

-- waits until the server has said something new; false when it never does
local function waitFor(g: any, ready: () -> boolean): boolean
	local began = os.clock()
	while not ready() do
		if os.clock() - began > LOST then
			task.defer(ChuteGame.leave)
			return false
		end
		RunService.RenderStepped:Wait()
	end
	return true
end

local function shade(g: any, rarity: number)
	g.actor:paint(ChuteHud.rarityColor(rarity):Lerp(Color3.new(1, 1, 1), 0.3))
end

-- one floor: the card, the way down, the landing. Ends standing on the door.
local function float(g: any, data: any)
	local floor = data.floor
	local again = data.again
	local event = WorkerRoll.event(floor.event)
	setRow(g, data.number, floor)
	local y = g.row.y
	local startX, endX = across(floor.start), across(floor.x)
	local limit = K.Half - 0.45
	startX, endX = math.clamp(startX, -limit, limit), math.clamp(endX, -limit, limit)
	local slides = floor.event == "shift"
	local from = K.Half * (if floor.x > 0.5 then 1.1 else -1.1)
	placeRow(g, if slides then from else 0)
	follow(g, y)
	g.actor:play("fall")
	ChuteHud.event(floor.event, data.number)
	ChuteHud.pip(data.number)
	ChuteHud.hint(data.fan)
	ChuteHud.fan(if data.fan then 1 else nil)
	g.choice, g.offers = nil, data.fan
	local fromX, fromY = g.at.X, g.at.Y
	-- up again on the fan's air, turning over
	if again then
		Fx.play("up_swirl")
		Particles.play("push", g.origin * g.at, { color = C.blue })
		local high = y + K.Step + 0.6
		over(g, K.Fan, function(t)
			place(g, fromX, Motion.lerp(fromY, high, Motion.out(t)), math.sin(t * math.pi * 2) * 0.5)
		end)
		fromY = high
	end
	if floor.event ~= "calm" then
		over(g, K.Card, function(t)
			place(g, Motion.lerp(fromX, startX, Motion.smooth(t) * 0.6), fromY - t * 0.25, math.sin(os.clock() * 5) * 0.06)
		end)
	end
	fromX, fromY = g.at.X, g.at.Y
	if event.wind then
		g.gust = event.wind
		Fx.play("arrow_push", 1.1)
	elseif slides then
		Fx.play("claw_motor", 0.8)
	end
	over(g, K.Drift, function(t)
		-- first over the place they aim for, then the wind has its way
		local aimed = Motion.lerp(fromX, startX, math.min(1, t * 2.5))
		local blown = if event.wind then Motion.smooth(math.clamp((t - 0.3) / 0.7, 0, 1)) else 1
		local x = if event.wind then Motion.lerp(aimed, endX, blown) else Motion.lerp(fromX, endX, Motion.smooth(math.min(1, t * 1.4)))
		if slides then
			placeRow(g, Motion.lerp(from, 0, Motion.out(t)))
		end
		place(g, x, Motion.lerp(fromY, y, t * t), if event.wind then -event.wind * 0.45 * math.sin(blown * math.pi) else 0)
	end)
	g.gust = nil
	place(g, endX, y)
	g.actor:play("idle")
	g.shake = 0.14
	Fx.play("claw_touch", 1 + data.number * 0.08)
	Particles.play("drop", g.origin * Vector3.new(endX, y + 0.1, 0.4), { color = g.row.landed.color, scale = 0.6 })
end

-- on the door, with the last moment to say no
local function stand(g: any, data: any): boolean
	phase(g, "stand")
	local hold = if data.fan then K.Choose else K.Stand
	local landed = g.row.landed
	over(g, hold, function(t)
		local glow = (1 + math.sin(os.clock() * 14)) / 2
		for _, piece in landed.parts do
			piece.part.Color = piece.color:Lerp(Color3.new(1, 1, 1), glow * 0.35)
		end
		ChuteHud.fan(if data.fan then 1 - t else nil)
		if g.choice then
			g.rush = 1e3
		end
	end)
	g.offers = false
	ChuteHud.fan(nil)
	g.rush = 1
	phase(g, "ride")
	return g.choice == "fan"
end

local function through(g: any, data: any)
	local floor, landed = data.floor, g.row.landed
	local twice = (WorkerRoll.event(floor.event).times or 1) > 1
	local color = landed.color
	-- the client knows the rules, so what a door gives shows at once
	local function after(times: number): any
		local ride = { floor = data.number - 1, rarity = data.rarity, stars = data.stars, sparks = data.sparks, level = data.level, fan = false, sure = data.sure, now = floor }
		WorkerRoll.through(ride :: any, times)
		return ride
	end
	local ride = after(if twice then 2 else 1)
	local at = g.origin * (g.at + Vector3.new(0, 1, 0.6))
	if floor.door == "up" then
		ChuteHud.floater(string.upper(Economy.ToyTiers[ride.rarity].rarity) .. "!", ChuteHud.rarityColor(ride.rarity):Lerp(C.text, 0.25), at)
	else
		ChuteHud.floater(if twice then TWICE[floor.door] else WORDS[floor.door], color, at)
	end
	local door = g.origin * Vector3.new(g.at.X, g.row.y - 0.4, 1.2)
	ChuteHud.fly(floor.door, door, after(1), 0)
	if twice then
		ChuteHud.fly(floor.door, door, ride, 0.12)
	end
	ChuteHud.pip(data.number, color)
	if floor.door == "up" then
		shade(g, ride.rarity)
		Fx.play("reveal_step", 1.13 ^ (ride.rarity - 1))
		Particles.play("rung", at, { color = ChuteHud.rarityColor(ride.rarity), tier = ride.rarity })
		g.shake = 0.3
	elseif floor.door == "spark" then
		Fx.play("arrow_gold", 1.2)
		Particles.play("push_gold", at, { scale = 0.6 })
	else
		Fx.play(if floor.door == "star" then "beat_perfect" else "beat_good", 1 + data.number * 0.05)
		Particles.play("brace", at, { color = color })
	end
	Fx.play("claw_open", 1.1)
	local x, y = g.at.X, g.row.y
	over(g, K.Through, function(t)
		landed.open = Motion.out(t)
		placeDoor(g, landed, y, 0)
		-- a small hop, then the floor is gone
		place(g, x, y + math.sin(math.min(1, t * 2) * math.pi) * 0.22 - math.max(0, t - 0.5) * 2.4)
	end)
end

-- the reveal ---------------------------------------------------------------------------------------------

local function prizeOf(g: any, worker: any): (Color3, any, number, any)
	local kind = Workers.kind(worker.kind) :: any
	local trait = Workers.trait(worker.trait)
	return WorkerCard.color(worker.kind), ClawThemes[Workers.rarityName(kind)], kind.rarity, {
		pace = PACE[kind.rarity] or 1,
		accent = if trait then WorkerCard.rgb(trait.color) else nil,
		actor = function(parent: Instance, at: CFrame)
			local actor = WorkerActor.new(parent, worker.kind, worker.look, Config.Claw.RevealSize, at, worker.trait)
			actor:play("fall")
			g.star = actor
			return actor
		end,
	}
end

local function present(g: any, quick: boolean)
	phase(g, "done")
	local data = g.done
	g.star:play("cheer")
	Reveal.show({ cards = function(s: any, _: any, current: () -> boolean)
		WorkerReveal.show(s, data, current)
	end }, quick)
	Motion.over(K.AutoClose, function() end)
	task.defer(ChuteGame.leave)
end

-- down the funnel and the pipe, the camera after them
local function dive(g: any)
	phase(g, "dive")
	if not waitFor(g, function()
		return g.done ~= nil
	end) then
		return
	end
	ClawHud.tip({ { "action", "to skip" } })
	local color, theme, tier, prize = prizeOf(g, g.done.worker)
	local x, y = g.at.X, g.at.Y
	g.actor:play("fall")
	Fx.play("reveal_fall")
	over(g, K.Dive * 0.45, function(t)
		place(g, Motion.lerp(x, 0, Motion.smooth(t)), Motion.lerp(y, 3.1, t * t), (1 - t) * math.sin(t * math.pi) * 0.8)
		PlayStage.view(g, Vector3.new(0, 7.2, 6.4), Vector3.new(0, 2.6, 0), 58, 9)
	end)
	local eye, look = g.eye, g.look
	over(g, K.Dive * 0.55, function(t)
		place(g, 0, 3.1 - 16 * t * t, 0)
		local f = Motion.smooth(t)
		g.eye = eye:Lerp(Vector3.new(0, 5.4, 0.7), f):Lerp(Vector3.new(0, 2.2, K.Deep), f * f)
		g.look = look:Lerp(Vector3.new(0, -8, K.Deep - 0.3), math.min(1, f * 1.4))
		PlayStage.view(g, g.eye, g.look, 80, 9)
		ClawHud.cover(color, math.clamp((t - 0.78) / 0.2, 0, 1))
	end)
	ChuteHud.hide()
	g.actor.model.Parent = nil
	phase(g, "reveal")
	Reveal.fall(color, theme, tier, prize)
	Reveal.hush()
	present(g, false)
end

-- Straight to the end. From the tower the labels first fill in, one after the other.
local function skip(g: any)
	if g.phase == "done" or g.phase == "skip" then
		g.rush = RUSH -- again: no waiting for the labels either
		return
	end
	local counting = g.phase == "ride" or g.phase == "stand"
	if not g.done and not g.skipped then
		g.skipped = true
		send("rideSkip")
	end
	phase(g, "skip")
	g.rush = 1
	ChuteHud.fan(nil)
	ClawHud.tip("")
	scene(g, function()
		if waitFor(g, function()
			return g.done ~= nil
		end) then
			if counting then
				shade(g, (Workers.kind(g.done.worker.kind) :: any).rarity)
				for _, step in ChuteHud.final(g.done.worker) do
					step()
					over(g, K.Tally, function() end)
				end
				over(g, K.Tally * 2, function() end)
			end
			ChuteHud.hide()
			local color, theme, tier, prize = prizeOf(g, g.done.worker)
			ClawHud.cover(color, 0)
			g.actor.model.Parent = nil
			Reveal.jump(color, theme, tier, prize)
			present(g, true)
		end
	end)
end

local function ride(g: any)
	while g_ == g do
		local data = g.next
		g.next = nil
		g.rush = 1
		phase(g, "ride")
		if not data.again then
			if data.number == 1 then
				ChuteHud.tally(data) -- from here on the labels count what floats up to them
			end
			shade(g, data.rarity)
		end
		float(g, data)
		g.rush = 1
		if not data.fan then
			send("rideOn", { number = data.number }) -- nothing left to decide, so the next floor is asked for early
		end
		if stand(g, data) then
			send("rideOn", { number = data.number, fan = true })
		else
			if data.fan then
				send("rideOn", { number = data.number })
			end
			through(g, data)
			if data.number >= WorkerRoll.Floors then
				dive(g)
				return
			end
		end
		if not waitFor(g, function()
			return g.next ~= nil
		end) then
			return
		end
	end
end

-- input ----------------------------------------------------------------------------------------------------

local function press()
	local g = g_
	if not g then
		return
	end
	if g.phase == "done" then
		if os.clock() - g.since < 0.15 then
			return
		elseif Reveal.finished() then
			ChuteGame.leave()
		else
			Reveal.finish()
		end
	elseif os.clock() - g.began > 0.35 then -- a double click on RIDE is no skip
		skip(g)
	end
end

ChuteGame.press = press

-- any time before the door opens; it takes them up once they have landed
local function fan()
	local g = g_
	if g and (g.phase == "ride" or g.phase == "stand") and g.offers then
		g.choice = "fan"
		g.offers = false
		Fx.play("claw_motor", 1.3)
	end
end

-- start and stop -------------------------------------------------------------------------------------------

local function open(data: any, machine: Model): any
	CombatCam.stop()
	local origin = machine:GetAttribute("Origin") :: CFrame
	local camera = Workspace.CurrentCamera
	local folder = Instance.new("Folder")
	folder.Name = "ChuteRide"
	folder.Parent = Workspace
	local hidden = {}
	for _, name in { "Slats", "Front" } do
		local group = machine:FindFirstChild(name)
		for _, d in if group then group:GetDescendants() else {} do
			table.insert(hidden, d)
		end
	end
	local g: any = {
		origin = origin, machine = machine, lens = Lens.new({ machine, folder }), folder = folder, hidden = hidden, hiddenCharacters = {}, nextHide = 0, rush = 1, shake = 0, at = Vector3.new(0, K.Top + K.Step, K.Deep),
		eye = origin:PointToObjectSpace(camera.CFrame.Position), look = origin:PointToObjectSpace(camera.CFrame.Position + camera.CFrame.LookVector * 12),
		fov = camera.FieldOfView or 70, oldFov = camera.FieldOfView or 70, oldView = camera.CFrame, phase = "ride", since = os.clock(), began = os.clock(), next = data,
	}
	g.actor = WorkerActor.new(folder, nil, 1, TALL, origin * CFrame.new(g.at))
	g_ = g
	PlayStage.hide(hidden, true)
	setFrozen(true)
	ProximityPromptService.Enabled = false
	Hud.setBusy(true)
	camera.CameraType = Enum.CameraType.Scriptable
	local page, compact, scale = Hud.stage()
	ClawHud.open(page, compact, scale, Economy.ToyTiers[1].rarity, C.green, press, press)
	ClawHud.setAiming(false)
	ChuteHud.open({ fan = fan, skip = function()
		skip(g)
	end })
	ContextActionService:BindActionAtPriority("WorkerChute", function(_, inputState, input)
		if inputState == Enum.UserInputState.Begin then
			local key = if input then input.KeyCode else Enum.KeyCode.Space
			if key == Enum.KeyCode.E or key == Enum.KeyCode.ButtonX then
				fan()
			elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonB then
				skip(g)
			else
				press()
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.F, Enum.KeyCode.E, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX)
	Fx.play("claw_start")
	follow(g, K.Top)
	return g
end

function ChuteGame.onFloor(data: any)
	local g = g_
	if g then
		g.next = data
		return
	end
	local machine = Machine.chute(data.room)
	if data.number > 1 or not machine then
		send("rideSkip") -- nothing to show it in; the worker still comes
		return
	end
	g = open(data, machine)
	scene(g, function()
		ride(g)
	end)
end

function ChuteGame.onDone(data: any)
	local g = g_
	if g then
		g.done = data
		WorkerRig.build(data.worker.kind, data.worker.look):Destroy() -- asks for the clothes now, so they are here in time
	else
		local kind = Workers.kind(data.worker.kind) :: any
		Hud.toast(`{data.worker.name} the {kind.name} joined you`, "good", { kind = "workerTicket" })
	end
end

function ChuteGame.leave()
	local g = g_
	if not g then
		return
	end
	g_ = nil
	if not g.done and not g.skipped then
		send("rideSkip")
	end
	if g.thread then
		task.cancel(g.thread)
	end
	ContextActionService:UnbindAction("WorkerChute")
	Reveal.close()
	ChuteHud.close()
	ClawHud.close()
	Hud.setBusy(false)
	PlayStage.clearWind(g)
	g.actor:destroy()
	g.lens.restore()
	g.folder:Destroy()
	PlayStage.hide(g.hidden, false)
	PlayStage.showCharacters(g)
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = g.oldFov
	Sight.giveBack(g.oldView)
	ProximityPromptService.Enabled = true
	setFrozen(false)
end

function ChuteGame.update(dt: number)
	local g = g_
	if not g then
		return
	end
	dt = math.clamp(dt, 1 / 240, 1 / 20)
	if g.phase == "reveal" or g.phase == "done" then
		Reveal.update(dt)
		return
	end
	if os.clock() > g.nextHide then
		g.nextHide = os.clock() + 0.25
		PlayStage.hideCharacters(g)
	end
	if g.gust then
		PlayStage.stepWind(g, g.folder, dt, g.gust * 26, WIND)
	elseif g.wind then
		PlayStage.clearWind(g)
	end
	PlayStage.stepCamera(g, dt)
	g.lens.look(Workspace.CurrentCamera.CFrame)
end

function ChuteGame.init(sender: (string, any?) -> (), freeze: (boolean) -> ())
	send, setFrozen = sender, freeze
end

return ChuteGame
