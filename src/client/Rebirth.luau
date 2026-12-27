-- The way down to the rebirth area and back, on this player's screen only:
--   open    the camera circles the smash pad, the body comes apart, the pad splits and swings open
--   shaft   the dive, past rings of light, for as long as the room below still has to be built
--   fall    the last rings go by in the room (Cosmos) itself, its lights come up, past its toys to the tree
--   tree    the upgrades (RebirthTree), until the player wants to go back
--   leave   the buttons fold away and the room goes dark; a hatch opens far above, the only light left
--   rise    up through it: the same square of light is the open pad in the player's own room
--   home    the body is built again from voxels, and the pad shuts
-- It is one camera move from start to end: each part only says where the camera should be, and Glide
-- hands it from one to the next with the speed it has. The two changes of place happen where both
-- places look the same.
-- The room is made on the way down and destroyed on the way back, so it costs nothing at any other
-- time. The server only holds the body meanwhile (server/Features/Rebirth). `Rebirth.leave` puts back
-- the camera, the lighting, the pad and the screen, whatever was going on.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Prestige = require(Shared:WaitForChild("Prestige"))

local Controls = require(script.Parent.Controls)
local Anim = require(script.Parent.Anim)
local CombatCam = require(script.Parent.CombatCam)
local Cosmos = require(script.Parent.Cosmos)
local Fx = require(script.Parent.Fx)
local Glide = require(script.Parent.Glide)
local Hatch = require(script.Parent.Hatch)
local Hud = require(script.Parent.Hud)
local Map = require(script.Parent.Map)
local Motion = require(script.Parent.Motion)
local Music = require(script.Parent.Music)
local Pace = require(script.Parent.Pace)
local Particles = require(script.Parent.Particles)
local Prompts = require(script.Parent.Prompts)
local RebirthCard = require(script.Parent.RebirthCard)
local RebirthSound = require(script.Parent.RebirthSound)
local RebirthTree = require(script.Parent.RebirthTree)
local RevealLight = require(script.Parent.RevealLight)
local Teleport = require(script.Parent.Teleport)

local Rebirth = {}

Rebirth.Share = 0.006 -- seconds of a frame that building the hatch and the room may take

local OPEN = 3.4 -- seconds from the start until the camera is in the shaft
local SHAFT = 1.3 -- in the shaft at least
local FALL = 5
local LANDED = 0.88 -- the share of the fall after which the buttons come and the camera only settles
local LEAVE = 1.9 -- until the room is dark
local RISE = 2.9
local HOME = 3.6
local DEPTH = 42 -- studs under the pad where the camera waits in the shaft
local BELOW = 44 -- studs under the hatch where one place becomes the other: the opening looks the same size in both
local WIDE = 86 -- the field of view at full speed
local FADE = 0.35 -- the plain version, for reduced motion
local SKIP = 0.9 -- a click counts this long after something started
local LATE = 4 -- seconds to wait for the server before going on without it
local SHED = 16 -- of its things taken away in one frame, once it is out of sight
local CRACK = 0.7 -- when light shows between the doors
local SLOW = 0.05 -- seconds: a frame of the trip that takes longer is written to the output in Studio
local RUSH = 95 -- studs a second the rings go by
local DOWN, UP = math.rad(-88), math.rad(88)
local STAR_SEEN = 90 -- studs: the star over a console further away than this stands still
local STAR_BEHIND = 8 -- studs past the camera's own plane before the star is out of sight

type Trip = {
	phase: string, since: number, at: CFrame, plot: Instance?,
	from: CFrame, fov: number, -- the camera as it was
	glide: any, float: number, floated: number, -- how much the camera wanders, and when that last changed
	folder: Folder, builder: thread?, room: any, tree: any, hatch: any, tail: any, card: any,
	coming: any, old: any, -- the hatch while it is being built; the room while it is taken down
	hint: any, turned: number, dark: number, -- how far the way down has turned; how dark the room is
	rushed: number, said: { [string]: boolean }, skip: boolean, plain: boolean,
	lit: boolean, landed: CFrame?, input: RBXScriptConnection?, gain: any, lastBuilt: number,
	died: RBXScriptConnection?, dead: boolean?, -- the body it started with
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

-- from a frame: a place, a turn round the upright, how far up or down it looks, and a lean
local function pose(eye: Vector3, pitch: number, turn: number?, lean: number?): CFrame
	return CFrame.new(eye) * CFrame.Angles(0, turn or 0, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, lean or 0)
end

-- where the camera should be; `float` is how much it may wander there
local function aim(t: Trip, target: CFrame, fov: number, float: number)
	local camera, now = Workspace.CurrentCamera, os.clock()
	t.float += (float - t.float) * Motion.follow(1.6, now - t.floated)
	t.floated = now
	local frame, wide = t.glide:step(now, target, fov)
	camera.CFrame, camera.FieldOfView = frame * Glide.float(now, t.float), wide
end

-- `rate` is how fast the camera forgets the part before, `carry` the move to another place
local function go(t: Trip, phase: string, rate: number?, carry: CFrame?)
	t.phase, t.since, t.skip = phase, os.clock(), false
	t.hint.root.Visible = phase ~= "tree" -- nothing left to skip there
	t.glide:cut(rate or 4, carry)
end

-- the room's light follows what is asked of it, so it never jumps
local function shade(t: Trip, amount: number, rate: number, dt: number)
	local new = Motion.lerp(t.dark, amount, Motion.follow(rate, dt))
	new = if math.abs(new - amount) < 0.004 then amount else new
	if new ~= t.dark then
		t.dark = new
		t.room:dim(new)
	end
end

-- What the background music does: `hush` from the dive until the galaxy is there, `below` from then until
-- the Arcade is back. The piece for the way up plays over both (Music.moment in `step.leave`).
function Rebirth.music(): (boolean, boolean)
	local t = trip
	if not t then
		return false, false
	end
	local diving = t.phase == "shaft" or t.phase == "open" and (t.plain or t.said.dive == true)
	return diving, not diving and t.phase ~= "open" and t.phase ~= "home"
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
			if os.clock() - t.lastBuilt > Rebirth.Share then
				coroutine.yield()
			end
		end)
		coroutine.yield()
		t.tree = RebirthTree.new(room, function(id)
			send("star", id)
		end, function()
			if t.phase == "tree" then
				go(t, "leave", 3)
				t.tree.hide()
				RebirthSound.play("rebirth_fold")
			end
		end, function()
			if os.clock() - t.lastBuilt > Rebirth.Share then
				coroutine.yield()
			end
		end)
		t.room = room
	end)
end

-- one thing at a time, a little in every frame: the hatch, then the room and its tree
local function stepBuild(t: Trip)
	if t.old then
		t.old:shed(SHED)
	end
	if t.coming and not t.coming:build(Rebirth.Share) then
		return
	end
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

-- the hatch, now: whatever is still missing of it is built at once
local function ready(t: Trip): any
	local hatch = t.coming
	if hatch then
		hatch:build(math.huge)
		t.coming, t.hatch = nil, hatch
	end
	return t.hatch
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

-- everything as it was before, but the piece for the way up may ring out in the Arcade
local function finish()
	local t = trip
	gain = nil
	if not t then
		return
	end
	trip = nil
	t.hint.root:Destroy()
	if t.input then
		t.input:Disconnect()
	end
	if t.died then
		t.died:Disconnect()
	end
	light(t, false)
	RevealLight.linger(0)
	for _, thing in { t.card, t.tree, t.room, t.hatch, t.tail, t.coming, t.old } do
		thing:destroy()
	end
	-- a tree that was still being built
	local half = Hud.stage():FindFirstChild("RebirthTree")
	if half then
		half:Destroy()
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

-- the trip is cut short, or its player has a new body; safe to call at any moment
function Rebirth.leave()
	Music.moment(nil)
	finish()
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
		glide = Glide.new(camera.CFrame, camera.FieldOfView, os.clock()), float = 0, floated = os.clock(), turned = 0, dark = 0, lit = false, gain = paid, lastBuilt = 0,
	} :: any
	trip = new
	new.glide:cut(3.4)
	camera.CameraType = Enum.CameraType.Scriptable
	build(new)
	if not new.plain and new.plot then
		new.coming = Hatch.new(data.at, new.plot)
	end
	-- the new body comes later (Rebirth.leave), and the music does not wait for it
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		new.died = humanoid.Died:Connect(function()
			new.dead = true
			Music.moment(nil)
		end)
	end
	local page, compact = Hud.stage()
	new.hint = Controls.hint(page, { compact = compact })
	new.hint.set({ { "action", "skip" } })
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

-- the camera circles the pad as it climbs, leans over it and goes in, still turning
local function swoop(now: number): (CFrame, number)
	local over, dive = Motion.smooth(part(now, 1.1, 3)), part(now, 2, OPEN) ^ 2.4
	local turn = Motion.lerp(0.75, -0.35, Motion.smooth(part(now, 0, OPEN + 0.6)))
	local out = 29 * (1 - over)
	local eye = Vector3.new(math.sin(turn) * out, 15 + 5 * Motion.smooth(part(now, 0.4, 2.1)) - (20 + DEPTH) * dive, math.cos(turn) * out)
	local seen = Motion.lerp(1, -80, over) -- the height it looks at
	return pose(eye, math.max(DOWN, -math.atan2(eye.Y - seen, math.max(out, 0.01))), turn, 0.1 * math.sin(over * math.pi)), dive
end

function step.open(t, now, dt)
	if t.plain then
		dark(now / FADE)
		once(t, "gone", now > FADE, Teleport.vanish)
		if now > FADE and t.room then
			go(t, "arrive")
		end
		return
	end
	if now >= OPEN or t.skip then
		ready(t)
		light(t, true)
		go(t, "shaft", 3.4)
		return
	end
	local hatch = if now > CRACK - 0.1 then ready(t) else nil
	local target, dive = swoop(now)
	aim(t, t.at * target, Motion.lerp(64, WIDE, dive), 0.7)
	once(t, "body", now > 0.15, function()
		Teleport.vanish()
		RebirthSound.play("rebirth_apart")
	end)
	if hatch then
		once(t, "clear", now > 0.35, function()
			hatch:clear(t.plot and t.plot:FindFirstChild("Toy"))
		end)
		hatch:crack(Motion.smooth(part(now, CRACK, 1.15)))
		once(t, "crack", now > CRACK, function()
			RebirthSound.play("rebirth_open")
		end)
		once(t, "doors", now > 1.15, function()
			RebirthSound.play("rebirth_doors")
			Particles.play("levelup", (t.at * CFrame.new(0, 2, 0)).Position, { color = Color3.fromRGB(176, 110, 255) })
		end)
		-- a jolt, then they fall open
		local swing = part(now, 1.15, 2.4)
		hatch:open(0.05 * Motion.out(part(swing, 0, 0.2)) + 0.95 * Motion.smooth(part(swing, 0.16, 1)))
		t.rushed += dt * RUSH * dive
		hatch:rush(t.rushed)
	end
	once(t, "dive", now > 2.3, function()
		RebirthSound.play("rebirth_dive")
	end)
	-- its chord lands with the words, a moment later (0.09 s into the file)
	once(t, "title", now > OPEN - 0.11 and t.gain ~= nil, function()
		RebirthSound.play("rebirth_title")
	end)
	light(t, now > 2.3 and Workspace.CurrentCamera.CFrame.Position.Y < t.at.Y - 1)
end

-- a corkscrew that slows down, however long the room takes
function step.shaft(t, now, dt)
	if t.room ~= nil and (now > SHAFT or t.skip) then
		-- the camera and the shaft go on in the room, just under its ceiling
		local carry = Cosmos.Origin * CFrame.new(Cosmos.Hatch + Vector3.new(0, DEPTH - 3, 0)) * t.at:Inverse()
		if t.hatch then
			t.tail = t.hatch:tail(t.folder, carry, t.rushed, Cosmos.Origin.Y + Cosmos.Hatch.Y)
			t.hatch:destroy()
			t.hatch = nil
		end
		t.rushed = 0
		go(t, "fall", 2.6, carry)
		return
	end
	t.rushed += dt * RUSH
	if t.hatch then
		t.hatch:open(1)
		t.hatch:rush(t.rushed)
	end
	t.turned = -0.35 - 1.1 * (1 - math.exp(-0.6 * now))
	aim(t, t.at * pose(Vector3.new(0, -DEPTH, 0), DOWN, t.turned), WIDE, 1)
	once(t, "card", now > 0.1 and t.gain ~= nil, function()
		once(t, "title", true, function()
			RebirthSound.play("rebirth_title")
		end)
		t.card = RebirthCard.show(t.gain)
	end)
end

-- what the tree shows from the first moment on
local function drawTree(t: Trip)
	if state then
		t.said.drawn = true
		t.tree.draw(state)
	end
end

-- down past the toys in one long bend, leaning into it, and level with the galaxy at the end
local function descend(t: Trip, drop: number): CFrame
	local view = t.tree.view().Position
	local left = 1 - drop
	local bend = drop * left * left
	local eye = Vector3.new(
		view.X * drop + 74 * bend,
		Motion.lerp(view.Y, Cosmos.Hatch.Y - 3, left ^ 2.1),
		Motion.lerp(Cosmos.Hatch.Z, view.Z, Motion.smooth(drop)) + 40 * bend
	)
	local level = Motion.smooth(part(drop, 0, 0.72))
	local turn = t.turned * (1 - Motion.smooth(part(drop, 0, 0.7))) + 1.1 * bend
	return pose(eye, DOWN * (1 - level) + 0.09 * math.sin(math.pi * part(drop, 0.45, 1)), turn, -0.24 * math.sin(math.pi * part(drop, 0, 0.8)) * (1 - drop))
end

function step.fall(t, now, dt)
	local room = t.room
	once(t, "room", true, function()
		RebirthSound.play("rebirth_arrive")
	end)
	if t.tail then
		t.rushed += dt * RUSH
		t.tail.rush(t.rushed)
		if t.tail.over then
			t.tail.destroy()
			t.tail = nil
		end
	end
	local drop = part(now, 0, FALL)
	aim(t, Cosmos.Origin * descend(t, drop), Motion.lerp(WIDE, RebirthTree.Fov, Motion.smooth(drop)), 1.1)
	room:update(os.clock(), dt)
	if drop >= LANDED or t.skip then
		go(t, "tree", 2.6)
		drawTree(t)
		t.tree.show(t.card)
		t.card = nil
	end
end

-- the plain way in: the curtain opens on the tree
function step.arrive(t, now, dt)
	light(t, true)
	once(t, "tree", true, function()
		t.dark = RebirthTree.Dim
		t.room:dim(t.dark)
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
	local slow = Pace.light()
	if not t.said.drawn then
		drawTree(t)
	end
	if t.plain then
		Workspace.CurrentCamera.CFrame = Cosmos.Origin * t.tree.view()
		Workspace.CurrentCamera.FieldOfView = RebirthTree.Fov
	elseif slow then
		-- still, so the buttons need no new places
		aim(t, Cosmos.Origin * t.tree.view(), RebirthTree.Fov, 0)
	else
		local clock = os.clock()
		aim(t, Cosmos.Origin * t.tree.view(2.2 * math.sin(clock * 0.31), 1.2 * math.sin(clock * 0.23 + 1)), RebirthTree.Fov, 0)
	end
	shade(t, RebirthTree.Dim, 2.2, dt)
	t.room:update(os.clock(), dt, if slow then 1 / 30 else nil)
	t.tree.update(dt)
end

-- the way back --------------------------------------------------------------------------------------------

-- up from the tree to `BELOW` the hatch, `now` seconds after it started: the camera looks up, drifts
-- under the hatch and is already climbing before it has stopped turning
local function climb(t: Trip, now: number): (CFrame, number)
	local view, whole = t.tree.view().Position, LEAVE + RISE
	local under, rise = Motion.smooth(part(now, 0.2, 3)), part(now, 1, whole) ^ 2.7
	local way = part(now, 0.6, whole)
	local swing = math.sin(way * math.pi * 2) * (1 - way)
	local eye = Vector3.new(view.X * (1 - under) + 9 * swing, Motion.lerp(view.Y, Cosmos.Hatch.Y - BELOW, rise), Motion.lerp(view.Z, Cosmos.Hatch.Z, under) + 5 * swing)
	return pose(eye, UP * Motion.smooth(part(now, 0.05, 1.9)), 0.55 * Motion.smooth(way)), rise
end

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
	shade(t, 1, 3.4, dt)
	room:update(os.clock(), dt)
	aim(t, Cosmos.Origin * climb(t, now), RebirthTree.Fov, 0.8)
	room:open(Motion.out(part(now, 1, LEAVE + 0.6)))
	once(t, "hatch", now > 1, function()
		RebirthSound.play("rebirth_hatch")
		if not t.skip and not t.dead then
			Music.moment("ascension") -- cut to the camera from here on
		end
	end)
	once(t, "above", now > 0.6 and t.plot ~= nil, function()
		t.coming = Hatch.new(t.at, t.plot, true) -- out of sight, for the way out
	end)
	if now >= LEAVE or t.skip then
		if t.skip then
			Music.moment(nil)
		end
		go(t, "rise", if t.skip then 4 else 8)
	end
end

function step.rise(t, now, dt)
	local room = t.room
	-- the same square of light, from as far below: here the room changes
	if t.skip then
		Music.moment(nil)
	end
	if (now >= RISE or t.skip) and (t.landed or now > RISE + LATE) then
		t.tree:destroy()
		t.tree, t.room, t.old = nil, nil, room
		t.lit = false
		RevealLight.off(true)
		if not t.coming and t.plot then
			t.coming = Hatch.new(t.at, t.plot, true)
		end
		if ready(t) then
			t.hatch:shroud(1)
			t.hatch:clear(t.plot:FindFirstChild("Toy"))
			t.hatch:open(1)
			t.hatch:dawn(0)
		end
		go(t, "home", 4, t.at * CFrame.Angles(0, math.pi, 0) * CFrame.new(-Cosmos.Hatch) * Cosmos.Origin:Inverse())
		return
	end
	shade(t, 1, 6, dt)
	room:open(Motion.out(part(now + LEAVE, 1, LEAVE + 0.6)))
	room:update(os.clock(), dt)
	local target, rise = climb(t, now + LEAVE)
	aim(t, Cosmos.Origin * target, Motion.lerp(RebirthTree.Fov, WIDE, rise), 1 - rise)
	once(t, "climb", true, function()
		RebirthSound.play("rebirth_rise")
	end)
	once(t, "ask", now > RISE - 1.2 or t.skip, function()
		send("surface", if t.skip then nil else "show")
	end)
end

-- out of the pad with the speed of the climb, over the top, and down behind the player in one line
local function emerge(t: Trip, now: number, spot: CFrame): CFrame
	local u = part(now, 0, 1.6)
	local high = Motion.lerp(-BELOW, 15, 1 - (1 - u) ^ 3)
	local back = 3 * Motion.smooth(part(now, 0.3, 1.5))
	local tilt = Motion.lerp(UP, math.rad(-24), Motion.smooth(part(now, 0.35, 1.9)))
	local up = t.at * CFrame.Angles(0, math.pi, 0) * pose(Vector3.new(0, high, back), tilt, 0.55 * (1 - Motion.smooth(part(now, 0, 1.7))))
	local settle = Motion.smooth(part(now, 1.35, HOME - 0.35))
	return up:Lerp(Map.behind(spot), settle)
end

function step.home(t, now)
	local hatch = t.hatch
	if hatch then
		-- the square of light turns into the room it comes from
		hatch:shroud(1 - Motion.smooth(part(now, 0.22, 0.56)))
		if now < 1 then
			hatch:dawn(Motion.smooth(part(now, 0.1, 0.7)))
		end
		hatch:open(1 - Motion.smooth(part(now, 1.5, 2.5)))
		hatch:crack(1 - part(now, 2.5, 2.9))
	end
	RevealLight.linger(1 - part(now, 0.1, 0.9))
	local spot = t.landed or t.at * CFrame.new(0, 3.5, 26) * CFrame.Angles(0, math.pi, 0)
	local target = emerge(t, now, spot)
	-- it stops wandering well before the player has it back
	aim(t, target, Motion.lerp(WIDE, t.fov, Motion.smooth(part(now, 0.1, 1.9))), 0)
	once(t, "whole", now > 1.4, function()
		Teleport.appear()
		RebirthSound.play("rebirth_rebuild")
		Particles.play("levelup", spot.Position, { color = Color3.fromRGB(176, 110, 255) })
	end)
	once(t, "slam", now > 2.45, function()
		RebirthSound.play("rebirth_shut")
	end)
	if t.skip then
		Rebirth.leave()
	elseif now >= HOME then
		finish()
	end
end

-- the star over each console near the camera
local function turnStars(now: number)
	local factories = Workspace:FindFirstChild("Factories")
	local camera = Workspace.CurrentCamera.CFrame
	local eye, look = camera.Position, camera.LookVector
	for _, plot in if factories then factories:GetChildren() else {} do
		local bay = plot:FindFirstChild("Bay")
		local stand = bay and bay:FindFirstChild("RebirthStand")
		local star = stand and stand:FindFirstChild("Star") :: Model?
		local origin = star and star:GetAttribute("Origin")
		if star and origin and star.PrimaryPart and (origin.Position - eye).Magnitude < STAR_SEEN
			and (origin.Position - eye):Dot(look) > -STAR_BEHIND then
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
	if dt > SLOW and RunService:IsStudio() then
		print(string.format("[Rebirth] a frame of %d ms, %s + %.2f s", dt * 1000, t.phase, now - t.since))
	end
	-- a mistake in the show must never leave anyone stuck down there
	local ok, problem = pcall(function()
		stepBuild(t)
		if trip == t then
			local phase = t.phase
			step[phase](t, now - t.since, dt)
			-- the next part starts in the same frame, so no frame shows the place that was just taken down
			if trip == t and t.phase ~= phase then
				step[t.phase](t, os.clock() - t.since, 0)
			end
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
