-- Shows a claw machine turning into its next stage or rarity. Shared/ClawMorph says where every
-- cube is; this draws the cubes, hides the real machine while they fly, and gives the owner a
-- short camera move that a click ends early. The server has already done the upgrade.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClawMorph = require(Shared:WaitForChild("ClawMorph"))
local ClawMachines = require(Shared:WaitForChild("Models"):WaitForChild("ClawMachines"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local ClawGame = require(script.Parent.ClawGame)
local CombatCam = require(script.Parent.CombatCam)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Machine = require(script.Parent.Machine)
local Motion = require(script.Parent.Motion)
local Panorama = require(script.Parent.Panorama)
local Pace = require(script.Parent.Pace)
local Particles = require(script.Parent.Particles)
local Prompts = require(script.Parent.Prompts)

local ClawUpgrade = {}

local FAR = 170 -- a morph further away than this is not drawn
local CUBES, PHONE_CUBES, OTHERS_CUBES = 420, 220, 160
local LIGHT_CUBES = 170 -- on a slow device: the word and a thin frame around it
local MOST_SHOWS = 3 -- drawn at once; further ones just change with sparks
local LIGHT_STEP = 1 / 30 -- seconds between drawings on a slow device
local INK = Color3.fromRGB(14, 10, 34)
local MIDDLE = Vector3.new(0, 9.5, 1.6)
local TICK_GAP = 0.07 -- seconds between the clicks of cubes landing
local CAMERA_IN, CAMERA_OUT = 0.6, 0.5

type Real = { object: any, y: number, fresh: boolean, hidden: boolean }
type Show = {
	data: any, machine: Model, plan: any, started: number, origin: CFrame, color: Color3,
	folder: Folder, cubes: { Part }, extras: { Part }, real: { Real },
	listener: RBXScriptConnection, cues: { { at: number, run: () -> () } }, landed: number, lastTick: number, lastDraw: number,
}
type Watch = { show: Show, from: CFrame, fov: number, ending: number?, input: RBXScriptConnection }

local shows: { [Instance]: Show } = {}
local watch: Watch? = nil
local setFrozen: (boolean) -> () = function() end

function ClawUpgrade.init(freeze: (boolean) -> ())
	setFrozen = freeze
end

-- true while the camera is on the machine
function ClawUpgrade.watching(): boolean
	return watch ~= nil
end

-- the real machine -------------------------------------------------------------------------

local function setHidden(real: Real, hidden: boolean)
	if real.hidden == hidden then
		return
	end
	real.hidden = hidden
	local object = real.object
	if object:IsA("BasePart") then
		object.LocalTransparencyModifier = if hidden then 1 else 0
	else
		object.Enabled = not hidden
	end
end

local function track(show: Show, object: Instance, fresh: boolean)
	local part: any = if object:IsA("BasePart") then object else object.Parent
	if not (object:IsA("BasePart") or object:IsA("SurfaceGui") or object:IsA("Light")) or not part:IsA("BasePart") then
		return
	end
	local real = { object = object, y = show.origin:PointToObjectSpace(part.Position).Y, fresh = fresh, hidden = false }
	table.insert(show.real, real)
	if fresh then
		setHidden(real, true) -- the new machine arrives before its cubes do
	end
end

-- the cubes ------------------------------------------------------------------------------------

local function piece(show: Show, neon: boolean): Part
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Transparency = 1
	part.Parent = show.folder
	return part
end

local function draw(show: Show, t: number)
	local parts, frames = {}, {}
	local light = Pace.light()
	for i, cube in show.plan.cubes do
		local part = show.cubes[i]
		local cf, size, color
		if not (light and i > LIGHT_CUBES and not cube.letter) then
			cf, size, color = ClawMorph.pose(show.plan, cube, t)
		end
		if cf and size and color then
			part.Transparency = 0
			if part.Size ~= size then
				part.Size = size
			end
			part.Color = color
			table.insert(parts, part)
			table.insert(frames, show.origin * cf)
		elseif part.Transparency ~= 1 then
			part.Transparency = 1
			show.landed += if cube.to and t >= cube.lands then 1 else 0
		end
	end
	for i, extra in ClawMorph.extras(show.plan, show.data.grand, t) do
		local part = show.extras[i]
		if not part then
			part = piece(show, not extra.dark)
			part.Color = if extra.dark then INK else show.color
			show.extras[i] = part
		end
		part.Transparency, part.Size = extra.transparency, extra.size
		table.insert(parts, part)
		table.insert(frames, show.origin * extra.cf)
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for _, real in show.real do
		if real.fresh then
			setHidden(real, t < ClawMorph.landAt(show.plan, real.y))
		else
			setHidden(real, t >= ClawMorph.crumbleAt(show.plan, real.y))
		end
	end
end

-- camera ------------------------------------------------------------------------------------------

local function endWatch()
	local w = watch
	if not w then
		return
	end
	watch = nil
	w.input:Disconnect()
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = w.fov
	camera.CameraType = Enum.CameraType.Custom
	Prompts.setHidden("clawUpgrade", false)
	Hud.setBusy(false)
	setFrozen(false)
end

local function beginWatch(show: Show)
	CombatCam.stop()
	local camera = Workspace.CurrentCamera
	setFrozen(true)
	Hud.setBusy(true)
	Prompts.setHidden("clawUpgrade", true)
	watch = {
		show = show,
		from = camera.CFrame,
		fov = camera.FieldOfView,
		input = UserInputService.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			local w = watch
			local pressed = kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch
				or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA
			if w and not w.ending and pressed and os.clock() - show.started > CAMERA_IN then
				w.ending = os.clock() -- the machine keeps building behind the player's own camera
			end
		end),
	}
	camera.CameraType = Enum.CameraType.Scriptable
end

local function stepWatch(now: number)
	local w = watch
	if not w then
		return
	end
	local show, camera = w.show, Workspace.CurrentCamera
	local t, total = now - show.started, show.plan.times.total
	local eye, look = ClawMorph.view(show.plan, show.data.grand, t, camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1))
	local shot = CFrame.lookAt(show.origin * eye, show.origin * look)
	local f = Motion.smooth(math.clamp(t / CAMERA_IN, 0, 1))
	if not w.ending and t >= total then
		w.ending = now
	end
	if w.ending then
		local back = (now - w.ending) / CAMERA_OUT
		if back >= 1 then
			endWatch()
			return
		end
		f *= 1 - Motion.smooth(back)
	end
	camera.CFrame = w.from:Lerp(shot, f)
	camera.FieldOfView = w.fov + (ClawMorph.Fov - w.fov) * f
end

-- the show ------------------------------------------------------------------------------------------

local function finish(show: Show)
	shows[show.machine] = nil
	show.listener:Disconnect()
	for _, real in show.real do
		if real.object.Parent then
			setHidden(real, false)
		end
	end
	show.folder:Destroy()
	if show.data.mine then
		ClawGame.showToys(true)
	end
end

-- sounds, sparks and words at their moments; other players only see the sparks
local function cues(show: Show): { { at: number, run: () -> () } }
	local data, times, origin = show.data, show.plan.times, show.origin
	local rarity, grand, mine = data.to.rarity, data.grand, data.mine
	local at = origin * MIDDLE
	local out = {}
	local function cue(time: number, run: () -> ())
		table.insert(out, { at = time, run = run })
	end
	local function sound(name: string, pitch: number)
		if mine then
			Fx.play(name, pitch)
		end
	end
	local function sparks(name: string, position: Vector3, scale: number)
		Particles.play(name, position, { rarity = rarity, tier = data.tier, scale = scale })
	end
	for i = 0, 3 do
		cue(times.crumble * (0.1 + 0.2 * i), function()
			sound("up_crumble", 1 + 0.2 * i)
			Particles.play("chips", origin * Vector3.new(0, 2 + 5 * i, 4), { rarity = data.from.rarity, scale = 1.4 })
		end)
	end
	-- a rising run of notes while the cubes swirl
	for i = 1, 3 + 2 * grand do
		cue(times.crumble + times.swirl * i / (4 + 2 * grand), function()
			sound("up_swirl", 1 + 0.2 * i)
		end)
	end
	local word = times.crumble + times.swirl
	cue(word, function()
		sound("up_word", 1)
		sparks("reveal", origin * Vector3.new(0, 10.4, 12), 0.8 + 0.3 * grand)
	end)
	if grand == 3 then
		cue(word + 0.35, function()
			sparks("confetti", origin * Vector3.new(-8, 12, 8), 1.4)
			sparks("confetti", origin * Vector3.new(8, 12, 8), 1.4)
		end)
	end
	local built = word + times.hold + times.build
	cue(built, function()
		sound("up_built", 1)
		sparks("levelup", origin * Vector3.new(0, 1, 5), 1 + 0.4 * grand)
		if mine then
			Hud.banner({ kind = "upgraded", machine = `claw_{string.lower(rarity)}_{data.to.stage}`, rarity = rarity, level = if data.newRarity then 3 else 2,
				text = if data.newRarity then `{string.upper(rarity)} TOYS!` else `TOYS PAY +{data.bonus}%`, sub = "Claw machine upgraded" })
		end
	end)
	for i = 2, grand do
		cue(built + 0.24 * (i - 1), function()
			sound("up_cheer", 1 + 0.25 * (i - 1))
			sparks("confetti", origin * Vector3.new(if i % 2 == 0 then -6 else 6, 20, 4), 1 + 0.2 * grand)
		end)
	end
	table.sort(out, function(a, b)
		return a.at < b.at
	end)
	return out
end

function ClawUpgrade.start(data: any)
	local machine = Machine.find(data.room)
	if machine and shows[machine] then
		return
	end
	local origin: CFrame = data.origin
	if not data.mine and (origin.Position - Workspace.CurrentCamera.CFrame.Position).Magnitude > FAR then
		return
	end
	local drawn = 0
	for _ in shows do
		drawn += 1
	end
	-- without the machine there is nothing to hide behind the cubes
	if not machine or (not data.mine and (Pace.light() or drawn >= MOST_SHOWS)) then
		Particles.play("levelup", (origin * CFrame.new(0, 1, 5)).Position, { rarity = data.to.rarity, tier = data.tier })
		return
	end
	local limit = if not data.mine then OTHERS_CUBES elseif Pace.light() then LIGHT_CUBES elseif UserInputService.TouchEnabled then PHONE_CUBES else CUBES
	local trim = Rarity.Info[data.to.rarity].trim
	local color = Color3.fromRGB(trim[1], trim[2], trim[3])
	local folder = Instance.new("Folder")
	folder.Name = "ClawMorph"
	folder.Parent = Workspace
	local text = if data.newRarity then data.to.rarity else `Stage {data.to.stage}`
	local show: Show = {
		data = data,
		machine = machine,
		plan = ClawMorph.plan(ClawMachines.parts(data.from.rarity, data.from.stage), ClawMachines.parts(data.to.rarity, data.to.stage),
			data.grand, text, color, limit, math.random),
		started = os.clock(),
		origin = origin,
		color = color,
		folder = folder,
		cubes = {},
		extras = {},
		real = {},
		listener = nil :: any,
		cues = {},
		landed = 0,
		lastTick = 0,
		lastDraw = 0,
	}
	for i, cube in show.plan.cubes do
		show.cubes[i] = piece(show, cube.letter ~= nil or cube.from.neon)
	end
	for _, object in machine:GetDescendants() do
		track(show, object, false)
	end
	show.listener = machine.DescendantAdded:Connect(function(object)
		track(show, object, true)
	end)
	show.cues = cues(show)
	shows[machine] = show
	if data.mine then
		ClawGame.showToys(false)
		if not Panorama.active() and not watch then
			beginWatch(show)
		end
	end
end

function ClawUpgrade.update()
	local now = os.clock()
	for _, show in shows do
		local t = now - show.started
		while show.cues[1] and t >= show.cues[1].at do
			table.remove(show.cues, 1).run()
		end
		if not Pace.light() or now - show.lastDraw >= LIGHT_STEP then
			show.lastDraw = now
			draw(show, t)
		end
		-- landing cubes click, a little higher as the machine grows
		if show.data.mine and show.landed > 0 and now - show.lastTick > TICK_GAP then
			show.lastTick, show.landed = now, 0
			Fx.play("up_cubes", 1 + t / show.plan.times.total)
		end
		if t >= show.plan.times.total then
			finish(show)
		end
	end
	stepWatch(now)
end

-- respawning gives the camera back at once
function ClawUpgrade.leave()
	endWatch()
end

return ClawUpgrade
