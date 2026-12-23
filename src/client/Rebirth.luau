-- The way down to the rebirth area and back, on this player's screen only:
--   open    the camera looks at the smash pad, the body comes apart, the pad splits and swings open
--   shaft   the dive, past rings of light, for as long as the room below still has to be built
--   fall    through the ceiling of the room (Cosmos) and past its toys, down to the tree
--   tree    the upgrades (RebirthTree), until the player wants to go back
--   leave   the buttons fold away and the room goes dark; a hatch opens far above, the only light left
--   rise    up through it: the same square of light is the open pad in the player's own room
--   home    the body is built again from voxels, and the pad shuts
-- The room is made on the way down and destroyed on the way back, so it costs nothing at any other
-- time. The server only holds the body meanwhile (server/Features/Rebirth). `Rebirth.leave` puts back
-- the camera, the lighting, the pad and the screen, whatever was going on.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Prestige = require(Shared:WaitForChild("Prestige"))

local Anim = require(script.Parent.Anim)
local CombatCam = require(script.Parent.CombatCam)
local Cosmos = require(script.Parent.Cosmos)
local Fx = require(script.Parent.Fx)
local Hatch = require(script.Parent.Hatch)
local Hud = require(script.Parent.Hud)
local Map = require(script.Parent.Map)
local Motion = require(script.Parent.Motion)
local Pace = require(script.Parent.Pace)
local Particles = require(script.Parent.Particles)
local Prompts = require(script.Parent.Prompts)
local RebirthCard = require(script.Parent.RebirthCard)
local RebirthTree = require(script.Parent.RebirthTree)
local RevealLight = require(script.Parent.RevealLight)
local Teleport = require(script.Parent.Teleport)

local Rebirth = {}

local OPEN = 3.3 -- seconds from the start until the camera is in the shaft
local SHAFT = 1.1 -- in the shaft at least
local FALL = 4.6
local LEAVE = 1.7 -- until the room is dark
local RISE = 2.7
local HOME = 3.4
local BELOW = 44 -- studs under the hatch where one place becomes the other: the opening looks the same size in both
local FADE = 0.35 -- the plain version, for reduced motion
local SKIP = 0.9 -- a click counts this long after something started
local LATE = 4 -- seconds to wait for the server before going on without it
local BUILD = 0.006 -- seconds of a frame that building the room may take
local RUSH = 95 -- studs a second the rings go by
local DOWN, UP = math.rad(-88), math.rad(88)
local STAR_SEEN = 90 -- studs: the star over a console further away than this stands still

type Trip = {
	phase: string, since: number, at: CFrame, plot: Instance?,
	from: CFrame, fov: number, -- the camera as it was
	folder: Folder, builder: thread?, room: any, tree: any, hatch: any, card: any,
	rushed: number, said: { [string]: boolean }, skip: boolean, plain: boolean,
	lit: boolean, landed: CFrame?, input: RBXScriptConnection?, gain: any, lastBuilt: number,
}

local send: (string, any?) -> () = function() end
local setFrozen: (boolean) -> () = function() end
local trip: Trip? = nil
local state: any = nil
local gain: any = nil -- what the rebirth that is about to be shown paid
local curtain: Frame? = nil

function Rebirth.init(sender: (string, any?) -> (), freeze: (boolean) -> ())
	send, setFrozen = sender, freeze
end

-- true from the moment the pad starts to open until the player has the camera back
function Rebirth.active(): boolean
	return trip ~= nil
end

local function part(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

-- a black screen, for the moments between two places
local function dark(amount: number)
	if not curtain or not curtain.Parent then
		if amount <= 0 then
			return
		end
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = "RebirthCurtain", false, true, 900
		gui.ScreenInsets = Enum.ScreenInsets.None
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		local frame = Instance.new("Frame")
		frame.Size, frame.BorderSizePixel, frame.BackgroundColor3 = UDim2.fromScale(1, 1), 0, Color3.new()
		frame.Parent = gui
		curtain = frame
	end
	local frame = curtain :: Frame
	frame.BackgroundTransparency = 1 - math.clamp(amount, 0, 1)
	frame.Visible = amount > 0
end

-- in the show, once
local function once(t: Trip, name: string, when: boolean, run: () -> ())
	if when and not t.said[name] then
		t.said[name] = true
		run()
	end
end

local function look(frame: CFrame, eye: Vector3, pitch: number, turn: number?, roll: number?)
	Workspace.CurrentCamera.CFrame = frame * CFrame.new(eye) * CFrame.Angles(0, turn or 0, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll or 0)
end

local function go(t: Trip, phase: string)
	t.phase, t.since, t.skip = phase, os.clock(), false
end

-- the room ------------------------------------------------------------------------------------------

local function budget(): any
	if Pace.light() then
		return Cosmos.Budgets.slow
	end
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then Cosmos.Budgets.phone else Cosmos.Budgets.full
end

local function build(t: Trip)
	t.builder = coroutine.create(function()
		local room = Cosmos.new(t.folder, budget(), function()
			if os.clock() - t.lastBuilt > BUILD then
				coroutine.yield()
			end
		end)
		coroutine.yield()
		t.tree = RebirthTree.new(room, function(id)
			send("star", id)
		end, function()
			if t.phase == "tree" then
				go(t, "leave")
				t.tree.hide()
				Fx.play("up_crumble", 0.8)
			end
		end)
		t.room = room
	end)
end

local function stepBuild(t: Trip)
	local builder = t.builder
	if not builder then
		return
	end
	t.lastBuilt = os.clock()
	local ok, problem = coroutine.resume(builder)
	if not ok then
		error(problem, 0)
	end
	if coroutine.status(builder) == "dead" then
		t.builder = nil
	end
end

local function light(t: Trip, on: boolean)
	if t.lit ~= on then
		t.lit = on
		if on then
			RevealLight.on("space")
		else
			RevealLight.off()
		end
	end
end

-- start and end ---------------------------------------------------------------------------------------

-- everything as it was before; safe to call at any moment
function Rebirth.leave()
	local t = trip
	gain = nil
	if not t then
		return
	end
	trip = nil
	if t.input then
		t.input:Disconnect()
	end
	light(t, false)
	for _, thing in { t.card, t.tree, t.room, t.hatch } do
		thing:destroy()
	end
	t.folder:Destroy()
	dark(0)
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = t.fov
	camera.CameraType = Enum.CameraType.Custom
	if t.landed then
		Map.face(t.landed)
	end
	Prompts.setHidden("rebirth", false)
	Hud.setBusy(false)
	setFrozen(false)
	Teleport.appear()
end

-- the server has the body: down we go
function Rebirth.start(data: { at: CFrame, room: number })
	local paid = gain
	Rebirth.leave()
	CombatCam.stop()
	local camera = Workspace.CurrentCamera
	setFrozen(true)
	Hud.setBusy(true)
	Prompts.setHidden("rebirth", true)
	local folder = Instance.new("Folder")
	folder.Name = "RebirthArea"
	folder.Parent = Workspace
	local factories = Workspace:FindFirstChild("Factories")
	local new: Trip = {
		phase = "open", since = os.clock(), at = data.at, plot = factories and factories:FindFirstChild("Plot" .. data.room) or nil,
		from = camera.CFrame, fov = camera.FieldOfView, folder = folder, rushed = 0, said = {}, skip = false, plain = Anim.reduced(),
		lit = false, gain = paid, lastBuilt = 0,
	} :: any
	trip = new
	camera.CameraType = Enum.CameraType.Scriptable
	build(new)
	if not new.plain and new.plot then
		new.hatch = Hatch.new(data.at, new.plot)
	end
	new.input = UserInputService.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		local pressed = kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA
		if pressed and new.phase ~= "tree" and os.clock() - new.since > SKIP then
			new.skip = true
		end
	end)
end

-- what the server says ---------------------------------------------------------------------------------

function Rebirth.setState(new: any)
	state = new
	local t = trip
	if t and t.tree and t.said.drawn then
		t.tree.draw(new)
	end
end

function Rebirth.gained(data: { stars: number, rebirths: number })
	gain = data
	if trip then
		(trip :: Trip).gain = data
	end
end

function Rebirth.answer(data: { id: string?, no: boolean? })
	local t = trip
	if not t or not t.tree then
		return
	end
	if data.no then
		t.tree.refused()
		Fx.play("news_no")
	else
		t.tree.bought(data.id)
	end
end

function Rebirth.surfaced(data: { at: CFrame })
	if trip then
		(trip :: Trip).landed = data.at
	end
end

-- the way down ------------------------------------------------------------------------------------------

local step: { [string]: (Trip, number, number) -> () } = {}

local ABOVE, OVER = Vector3.new(0, 17, 28), math.rad(-32) -- the first look at the pad, from the door side

function step.open(t, now, dt)
	if t.plain then
		dark(now / FADE)
		once(t, "gone", now > FADE, Teleport.vanish)
		if now > FADE and t.room then
			go(t, "arrive")
		end
		return
	end
	local camera, hatch = Workspace.CurrentCamera, t.hatch
	local world = t.at
	-- to the pad, over it, and in
	local over, dive = Motion.smooth(part(now, 1.7, 2.75)), part(now, 2.35, OPEN) ^ 2.2
	look(world, Vector3.new(0, ABOVE.Y + 3 * over - 62 * dive, ABOVE.Z * (1 - over)), OVER + (DOWN - OVER) * over)
	local arrive = Motion.smooth(part(now, 0, 0.75))
	if arrive < 1 then
		camera.CFrame = t.from:Lerp(camera.CFrame, arrive)
	end
	camera.FieldOfView = Motion.lerp(t.fov, 64, arrive) + 22 * dive
	once(t, "body", now > 0.15, function()
		Teleport.vanish()
		Fx.play("up_swirl", 0.7)
	end)
	if hatch then
		once(t, "clear", now > 0.35, function()
			hatch:clear(t.plot and t.plot:FindFirstChild("Toy"))
		end)
		hatch:crack(Motion.smooth(part(now, 0.7, 1.15)))
		once(t, "crack", now > 0.7, function()
			Fx.play("brace_perfect", 0.6)
			Fx.play("anvil_call", 0.6)
		end)
		once(t, "doors", now > 1.15, function()
			Fx.play("boom", 0.7)
			Fx.play("claw_motor", 0.6)
			Particles.play("levelup", (world * CFrame.new(0, 2, 0)).Position, { color = Color3.fromRGB(176, 110, 255) })
		end)
		-- a jolt, then they fall open
		local swing = part(now, 1.15, 2.4)
		hatch:open(0.05 * Motion.out(part(swing, 0, 0.2)) + 0.95 * Motion.smooth(part(swing, 0.16, 1)))
		t.rushed += dt * RUSH * dive
		hatch:rush(t.rushed)
	end
	once(t, "dive", now > 2.4, function()
		Fx.play("reveal_fall")
	end)
	light(t, now > 2.4 and camera.CFrame.Position.Y < world.Y - 1)
	if now >= OPEN or t.skip then
		light(t, true)
		go(t, "shaft")
	end
end

function step.shaft(t, now, dt)
	t.rushed += dt * RUSH
	if t.hatch then
		t.hatch:open(1)
		t.hatch:rush(t.rushed)
	end
	-- slowly turning, until there is a room to fall into
	look(t.at, Vector3.new(0, -42, 0), DOWN, 0, now * 0.8)
	Workspace.CurrentCamera.FieldOfView = 86
	once(t, "card", now > 0.1 and t.gain ~= nil, function()
		t.card = RebirthCard.show(t.gain)
	end)
	local ready = t.room ~= nil and (now > SHAFT or t.skip)
	if ready then
		go(t, "fall")
	end
end

-- what the tree shows from the first moment on
local function drawTree(t: Trip)
	if state then
		t.said.drawn = true
		t.tree.draw(state)
	end
end

function step.fall(t, now, dt)
	local camera, room = Workspace.CurrentCamera, t.room
	once(t, "room", true, function()
		if t.hatch then
			t.hatch:destroy()
			t.hatch = nil
		end
		room:open(1)
		Fx.play("reveal_dark")
	end)
	if t.skip then
		now = FALL
	end
	-- out of the dark of the shaft
	dark(1 - part(now, 0, 0.4))
	local view = t.tree.view()
	local drop = part(now, 0, FALL)
	local ease = Motion.lerp(drop, Motion.smooth(drop), 0.75)
	local top = Cosmos.Hatch + Vector3.new(0, 6, 0)
	local eye = Vector3.new(math.sin(drop * math.pi) * 9, Motion.lerp(top.Y, view.Position.Y, ease), Motion.lerp(top.Z, view.Position.Z, ease))
	local level = Motion.smooth(part(drop, 0.03, 0.74))
	look(Cosmos.Origin, eye, DOWN * (1 - level), math.sin(drop * math.pi) * 0.12)
	camera.FieldOfView = Motion.lerp(86, RebirthTree.Fov, Motion.smooth(drop))
	once(t, "shut", drop > 0.3, function()
		room:open(0)
	end)
	once(t, "wonder", drop > 0.45, function()
		Fx.play("reveal_show", 0.8)
	end)
	if t.card and drop > 0.5 then
		t.card.hide()
		t.card = nil
	end
	room:dim(RebirthTree.Dim * Motion.smooth(part(drop, 0.75, 1)))
	room:update(os.clock(), dt)
	if drop >= 1 then
		go(t, "tree")
		dark(0)
		drawTree(t)
		t.tree.show()
	end
end

-- the plain way in: the curtain opens on the tree
function step.arrive(t, now, dt)
	light(t, true)
	once(t, "tree", true, function()
		t.room:dim(RebirthTree.Dim)
		drawTree(t)
		t.tree.show()
	end)
	Workspace.CurrentCamera.CFrame = Cosmos.Origin * t.tree.view()
	Workspace.CurrentCamera.FieldOfView = RebirthTree.Fov
	t.room:update(os.clock(), dt)
	dark(1 - now / FADE)
	if now >= FADE then
		go(t, "tree")
	end
end

function step.tree(t, _, dt)
	local camera = Workspace.CurrentCamera
	if not t.said.drawn then
		drawTree(t)
	end
	camera.CFrame = Cosmos.Origin * t.tree.view()
	camera.FieldOfView = RebirthTree.Fov
	t.room:update(os.clock(), dt, if Pace.light() then 1 / 30 else nil)
	t.tree.update(dt)
end

-- the way back --------------------------------------------------------------------------------------------

function step.leave(t, now, dt)
	local room = t.room
	if t.plain then
		dark(now / FADE)
		once(t, "ask", now > FADE, function()
			send("surface")
		end)
		if now > FADE and (t.landed or now > LATE) then
			light(t, false)
			Rebirth.leave()
		end
		return
	end
	-- the lights go out while the camera looks up, and one square of light opens above
	local view = t.tree.view()
	room:dim(Motion.lerp(RebirthTree.Dim, 1, Motion.smooth(part(now, 0, 1.2))))
	room:update(os.clock(), dt)
	local up = Motion.smooth(part(now, 0.35, LEAVE))
	look(Cosmos.Origin, view.Position:Lerp(Vector3.new(0, view.Position.Y, Cosmos.Hatch.Z), up), UP * up)
	Workspace.CurrentCamera.FieldOfView = RebirthTree.Fov
	room:open(Motion.out(part(now, 1.15, LEAVE + 0.5)))
	once(t, "hatch", now > 1.15, function()
		Fx.play("claw_motor", 0.6)
		Fx.play("up_word", 0.7)
	end)
	if now >= LEAVE or t.skip then
		go(t, "rise")
	end
end

function step.rise(t, now, dt)
	local room, low = t.room, t.tree.view().Position.Y
	room:dim(1)
	room:open(Motion.out(part(now + LEAVE, 1.15, LEAVE + 0.5)))
	room:update(os.clock(), dt)
	local climb = part(now, 0, RISE) ^ 2.4
	look(Cosmos.Origin, Vector3.new(0, Motion.lerp(low, Cosmos.Hatch.Y - BELOW, climb), Cosmos.Hatch.Z), UP)
	Workspace.CurrentCamera.FieldOfView = Motion.lerp(RebirthTree.Fov, 86, climb)
	once(t, "climb", now > 0.3, function()
		Fx.play("up_swirl", 0.6)
	end)
	once(t, "ask", now > RISE - 0.9 or t.skip, function()
		send("surface")
	end)
	-- the same square of light, from as far below: here the room changes
	if (now >= RISE or t.skip) and (t.landed or now > RISE + LATE) then
		t.tree:destroy()
		room:destroy()
		t.tree, t.room = nil, nil
		light(t, false)
		if t.plot then
			t.hatch = Hatch.new(t.at, t.plot, true)
			t.hatch:shroud(1)
			t.hatch:clear(t.plot:FindFirstChild("Toy"))
			t.hatch:open(1)
		end
		go(t, "home")
	end
end

function step.home(t, now)
	local camera, hatch = Workspace.CurrentCamera, t.hatch
	if hatch then
		hatch:shroud(1 - part(now, 0, 0.28))
		hatch:open(1 - Motion.smooth(part(now, 1.25, 2.3)))
		hatch:crack(1 - part(now, 2.3, 2.7))
	end
	-- out of the pad, back over it, and down behind the player
	local climb = Motion.out(part(now, 0, 1.25))
	local lean = Motion.smooth(part(now, 0.45, 1.45))
	local eye = Vector3.new(0, Motion.lerp(-BELOW, 13, climb), 2 * lean)
	look(t.at, eye, Motion.lerp(UP, math.rad(-18), lean), math.pi)
	camera.FieldOfView = Motion.lerp(86, t.fov, Motion.smooth(part(now, 0.2, 1.6)))
	local spot = t.landed or t.at * CFrame.new(0, 3.5, 26) * CFrame.Angles(0, math.pi, 0)
	local settle = Motion.smooth(part(now, 2.4, HOME))
	if settle > 0 then
		camera.CFrame = camera.CFrame:Lerp(Map.behind(spot), settle)
	end
	once(t, "whole", now > 1.4, function()
		Teleport.appear()
		Fx.play("up_cubes")
		Particles.play("levelup", spot.Position, { color = Color3.fromRGB(176, 110, 255) })
	end)
	once(t, "slam", now > 2.25, function()
		Fx.play("anvil_land", 0.8)
	end)
	if now >= HOME or t.skip then
		Rebirth.leave()
	end
end

-- the star over each console near the camera
local function turnStars(now: number)
	local factories = Workspace:FindFirstChild("Factories")
	local eye = Workspace.CurrentCamera.CFrame.Position
	for _, plot in if factories then factories:GetChildren() else {} do
		local bay = plot:FindFirstChild("Bay")
		local stand = bay and bay:FindFirstChild("RebirthStand")
		local star = stand and stand:FindFirstChild("Star") :: Model?
		local origin = star and star:GetAttribute("Origin")
		if star and origin and star.PrimaryPart and (origin.Position - eye).Magnitude < STAR_SEEN then
			star:PivotTo(origin * CFrame.new(0, math.sin(now * 1.6) * 0.18, 0) * CFrame.Angles(0, now * 0.9, 0))
		end
	end
end

function Rebirth.update(dt: number)
	local now = os.clock()
	turnStars(now)
	local t = trip
	if not t then
		return
	end
	-- a mistake in the show must never leave anyone stuck down there
	local ok, problem = pcall(function()
		stepBuild(t)
		if trip == t then
			step[t.phase](t, now - t.since, dt)
		end
	end)
	if not ok then
		warn(`[Rebirth] {problem}`)
		if trip == t then
			send("surface")
			Rebirth.leave()
		end
	end
end

-- whether anything in the tree can be bought, for hints on other screens
function Rebirth.canSpend(): boolean
	return state ~= nil and Prestige.nextUp(state) ~= nil
end

return Rebirth
