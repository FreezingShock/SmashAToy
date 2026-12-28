-- The film kit on the player's screen: hides what a video should not show, plays the shot through the
-- same code a player's buttons reach, moves the camera, and notes when things happen. server/Film.luau
-- directs it. Started only by DevClient, in Studio, and only on a throwaway save.
--
-- Everything that happens is printed as "[Film] mark take=S1-1 t=1.234 name=hit value=45", in seconds
-- from the moment the slate goes away, so the editor can cut on the real hits.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FilmPath = require(Shared:WaitForChild("FilmPath"))
local FilmShots = require(Shared:WaitForChild("FilmShots"))

local Arrivals = require(script.Parent.Arrivals)
local CannonGame = require(script.Parent.CannonGame)
local ChuteGame = require(script.Parent.ChuteGame)
local ClawGame = require(script.Parent.ClawGame)
local ClawHud = require(script.Parent.ClawHud)
local CombatCam = require(script.Parent.CombatCam)
local DropGame = require(script.Parent.DropGame)
local FilmCalm = require(script.Parent.FilmCalm)
local Hud = require(script.Parent.Hud)
local Prompts = require(script.Parent.Prompts)
local React = require(script.Parent.React)
local Rebirth = require(script.Parent.Rebirth)
local Reveal = require(script.Parent.Reveal)
local Settings = require(script.Parent.Settings)
local TapHand = require(script.Parent.TapHand)
local Weapons = require(script.Parent.Weapons)

local Film = {}

Film.Color = Color3.fromRGB(255, 0, 255) -- tools/film/takes.py looks for exactly this
Film.Big = 9 -- studs: the camera steps back from a toy taller than this
Film.Usual = Vector3.new(11, 13, 11) -- studs: the toy a close shot expects when the pad is still empty

local BIND = "FilmCamera"
local AIM, CHARGE = 2.4, 1.15 -- seconds the player takes to aim, and holds the cannon's button

type Take = { id: string, shot: FilmShots.Shot, anchor: CFrame, began: number?, over: boolean, kick: number, back: number,
	seen: { [string]: number }, phase: string?, phaseAt: number, steps: { any }, charged: boolean?, size: Vector3? }

local take: Take? = nil
local channel: RemoteEvent
local slate: ScreenGui? = nil
local kept: { [string]: number }? = nil -- the settings to go back to
local pieces: { [GuiObject]: boolean } = {} -- parts of the HUD to show again
local plates: { [BillboardGui]: number } = {}
local machines = { ClawGame, DropGame, CannonGame, ChuteGame } :: { any }

local function mark(name: string, value: any?)
	local t = take
	if t and t.began and not t.over then
		print(string.format("[Film] mark take=%s t=%.3f name=%s value=%s", t.id, os.clock() - t.began, name, tostring(value or "")))
		if t.shot.untilMark == name then
			channel:FireServer(name)
		end
	end
end

-- the slate ------------------------------------------------------------------------------------

local function showSlate(seconds: number)
	if not slate then
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.DisplayOrder, gui.IgnoreGuiInset, gui.ResetOnSpawn = "FilmSlate", 100000, true, false
		gui.ClipToDeviceSafeArea = false
		local fill = Instance.new("Frame")
		fill.Size, fill.BorderSizePixel, fill.BackgroundColor3 = UDim2.fromScale(1, 1), 0, Film.Color
		fill.Parent = gui
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		slate = gui
	end
	(slate :: ScreenGui).Enabled = true
	local ends = os.clock() + seconds
	repeat
		RunService.RenderStepped:Wait()
	until os.clock() >= ends;
	(slate :: ScreenGui).Enabled = false
end

-- what is hidden ---------------------------------------------------------------------------------

local SCREENS = { TestSaveLabel = true, SoundLab = true, Dialogue = true }

local function has(list: { string }?, name: string): boolean
	return list ~= nil and table.find(list, name) ~= nil
end

local function put(piece: Instance)
	if piece:IsA("GuiObject") and piece.Visible then
		pieces[piece] = true
		piece.Visible = false
	end
end

-- out of sight rather than off, which its own code would undo
local function away(sign: BillboardGui)
	if not plates[sign] then
		plates[sign] = sign.MaxDistance
		sign.MaxDistance = 0.1
	end
end

-- Every frame, because the HUD shows its pieces again by itself. What a machine's game or a window
-- draws is left alone: when it is on screen, the shot wants it.
local function hide(shot: FilmShots.Shot)
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return
	end
	local function set(parent: Instance, name: string, on: boolean)
		local piece = parent:FindFirstChild(name)
		if piece and not on then
			put(piece)
		end
	end
	for _, screen in gui:GetChildren() do
		if screen:IsA("ScreenGui") and SCREENS[screen.Name] then
			screen.Enabled = false
		elseif screen:IsA("ScreenGui") and string.find(screen.Name, "^Topbar") then
			set(screen, "Holders", false)
		end
	end
	local screen = gui:FindFirstChild("FactoryHud")
	local root = screen and screen:FindFirstChild("Root")
	local layer = root and root:FindFirstChild("Layer")
	if not layer then
		return
	end
	set(layer, "Corner", has(shot.keep, "coins"))
	set(layer, "Popups", has(shot.keep, "popups"))
	set(layer, "Overlay", false)
	local hud = layer:FindFirstChild("Hud")
	for _, piece in if hud then hud:GetChildren() else {} do
		if not (piece.Name == "NearPad" and has(shot.keep, "health")) then
			put(piece)
		end
	end
	-- a machine's own screen comes back for the reveal, which is a show of its own
	local page = ClawHud.page()
	if shot.clean and page then
		local phase = take and take.phase
		page.Visible = phase == "reveal" or phase == "done"
	end
	Prompts.setHidden("film", true) -- its own frame turns the service on again otherwise
	ProximityPromptService.Enabled = false
	TapHand.setHidden(true) -- the hand that shows a new player where to press
	-- the signs over the build buttons, which their own code switches on again
	for _, sign in gui:GetChildren() do
		if sign:IsA("BillboardGui") and sign.Name == "BuildSign" then
			away(sign)
		end
	end
	-- and names over heads
	for _, player in Players:GetPlayers() do
		local head = player.Character and player.Character:FindFirstChild("Head")
		local plate = head and head:FindFirstChild("PlayerPlate")
		if plate and plate:IsA("BillboardGui") then
			away(plate)
		end
	end
end

-- the camera ---------------------------------------------------------------------------------------

-- keeps the camera out of walls: from what it looks at, back toward it, to the first big solid thing
local function clear(look: Vector3, eye: Vector3): Vector3
	local skip: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	local toy = React.toy()
	if toy then
		table.insert(skip, toy)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local way = eye - look
	for _ = 1, 8 do
		params.FilterDescendantsInstances = skip
		local hit = Workspace:Raycast(look, way, params)
		if not hit then
			return eye
		end
		local part = hit.Instance :: BasePart
		local size = part.Size
		if part.Transparency < 0.5 and math.max(size.X, size.Y, size.Z) > 14 then
			return hit.Position - way.Unit * 1.5
		end
		table.insert(skip, part)
	end
	return eye
end

local function frame(dt: number)
	local t = take
	if not t then
		return
	end
	hide(t.shot)
	local path = t.shot.path
	if not path then
		return -- the game's own camera
	end
	local now = if t.began then os.clock() - t.began else 0
	local eye, look, fov = FilmPath.at(path, now, t.shot.seconds)
	local size = t.size
	if size and t.shot.fits then
		local screen = Workspace.CurrentCamera.ViewportSize
		eye, look = FilmPath.fit(eye, look, size, fov, screen.X / screen.Y, t.shot.fits)
	else
		eye *= Vector3.new(t.back, math.max(1, t.back ^ 0.5), t.back)
	end
	local flat = (eye * Vector3.new(1, 0, 1)).Magnitude
	if t.shot.anchor == "pad" and flat > FilmShots.Farthest then
		local share = FilmShots.Farthest / flat
		eye *= Vector3.new(share, 1, share)
	end
	local from, to = t.anchor * eye, t.anchor * look
	from = clear(to, from)
	-- a hand holds it: a slow drift, and a kick when something lands
	t.kick *= math.exp(-9 * dt)
	local sway = Vector3.new(math.noise(now * 0.6, 1), math.noise(now * 0.6, 2), math.noise(now * 0.6, 3)) * 0.12
	local jolt = Vector3.new(math.noise(now * 21, 4), math.noise(now * 21, 5), 0) * t.kick
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = fov
	if t.shot.calm then
		FilmCalm.hold((from - to).Magnitude)
	end
	camera.CFrame = CFrame.lookAt(from + sway, to + sway * 0.5) * CFrame.new(jolt)
end

-- the player ------------------------------------------------------------------------------------------

local does: { [string]: (Take, any) -> () } = {
	hold = function(_, seconds)
		Weapons.hold(true)
		task.delay(seconds, Weapons.hold, false)
	end,
	walk = function(t, to)
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:MoveTo(t.anchor * Vector3.new(to[1], 0, to[2]))
		end
	end,
	open = function(_, name)
		Hud.open(name)
	end,
	close = function()
		Hud.closePanel()
	end,
	rebirth = function()
		local toServer = ReplicatedStorage:WaitForChild("ToServer") :: RemoteEvent
		toServer:FireServer("rebirthAsk")
		task.delay(0.6, function()
			toServer:FireServer("rebirth")
		end)
	end,
}

Film.does = does -- the test looks for every action of every shot

-- plays whichever machine is open the way a person would, and never skips the show
local function playMachine(t: Take)
	local phase, index = nil :: string?, 0
	for i, machine in machines do
		phase = machine.phase()
		if phase then
			index = i
			break
		end
	end
	if phase ~= t.phase then
		t.phase, t.phaseAt, t.charged = phase, os.clock(), false
		if phase then
			mark("phase", phase)
		end
	end
	local waited = os.clock() - t.phaseAt
	local aim = t.shot.aim or AIM
	if index == 1 and phase == "aim" and waited > aim then
		ClawGame.press()
	elseif index == 2 and phase == "chute" and waited > aim then
		DropGame.press()
	elseif index == 3 and phase == "aim" and waited > aim then
		if not t.charged then
			t.charged = true
			CannonGame.press(true)
		elseif waited > aim + CHARGE then
			CannonGame.press(false)
		end
	end
	if not t.seen.shown and (phase == "done" and Reveal.finished() or index == 1 and ClawGame.revealed()) then
		t.seen.shown = os.clock()
		mark("shown")
	end
end

local function step()
	local t = take
	if not t or not t.began or t.over then
		return
	end
	local now = os.clock() - t.began
	for i = #t.steps, 1, -1 do
		if now >= t.steps[i][1] then
			local one = table.remove(t.steps, i) :: any
			does[one[2]](t, one[3])
		end
	end
	playMachine(t)
end

-- what the server tells this screen, as marks. Quick weapons would fill the log, so hits are thinned out.
local NAMES: { [string]: (any) -> (string?, any) } = {
	hit = function(data)
		if data.who then
			return nil
		end
		return "hit", data.count
	end,
	core = function(data)
		return "finish", data.toy
	end,
	launch = function(data)
		return "launch", data.tool
	end,
	result = function(data)
		return "win", data.rarity or data.id
	end,
	sold = function(data)
		return "sale", math.floor(data.coins)
	end,
	frenzy = function(data)
		return if data.seconds > 0 then "frenzy" else nil, nil
	end,
	bought = function(data)
		return "bought", data.key
	end,
	rebirthed = function(data)
		return "rebirth", data.rebirths
	end,
	clawUpgrade = function(data)
		return "upgrade", data.to.rarity
	end,
	below = function()
		return "below", nil
	end,
}

local function listen(kind: string, data: any)
	local t = take
	local read = NAMES[kind]
	if not t or not read then
		return
	end
	local name, value = read(data)
	if not name or (name == "hit" and os.clock() - (t.seen.hit or 0) < 0.12) then
		return
	end
	t.seen[name] = os.clock()
	if name == "hit" then
		t.kick = math.min(0.5, t.kick + math.min(0.35, (value or 0) / 400))
	elseif name == "finish" then
		t.kick = 0.6
	end
	mark(name, value)
end

-- takes --------------------------------------------------------------------------------------------------

local function choose(values: { [string]: number })
	local old = {}
	for id, value in values do
		old[id] = Settings.get(id)
		Settings.set(id, value)
	end
	return old
end

-- Ends a machine's game the way a player does, so the toy it won is delivered and the server knows. Yields.
local function closeMachines()
	local gaveUp = os.clock() + 15
	for _, machine in machines do
		while machine.phase() and os.clock() < gaveUp do
			(machine.press :: any)(machine.phase() ~= "aim")
			task.wait(0.5)
		end
		if machine.phase() then
			machine.leave()
		end
	end
end

local function leave()
	take = nil
	Weapons.hold(false)
	RunService:UnbindFromRenderStep(BIND)
	FilmCalm.off()
	closeMachines()
	Hud.closePanel()
	for plate, distance in plates do
		plate.MaxDistance = distance
	end
	table.clear(plates)
	for piece in pieces do
		piece.Visible = true
	end
	table.clear(pieces)
	if kept then
		choose(kept)
		kept = nil
	end
	UserInputService.MouseIconEnabled = true
	Prompts.setHidden("film", false)
	TapHand.setHidden(false)
	ProximityPromptService.Enabled = true
	if not Rebirth.active() then
		Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
		Workspace.CurrentCamera.FieldOfView = 70
	end
	pcall(function()
		StarterGui:SetCore("TopbarEnabled", true)
	end)
end

local ops: { [string]: (any) -> () } = {}

function ops.ready(data)
	leave()
	-- what opens by itself when a player comes in would lie over the shot
	Hud.closeMenu()
	Arrivals.drop("welcome")
	Arrivals.drop("daily")
	UserInputService.MouseIconEnabled = false -- the game draws its own pointer, which OBS cannot leave out
	local shot = FilmShots.List[data.shot]
	-- game sounds only: the video has its own music. The fight camera would fight ours
	kept = choose({ music = 0, guide = 0, cinema = if shot.path then 0 else 1, sound = 1 })
	CombatCam.stop()
	if shot.tool then
		Weapons.use(shot.tool)
	end
	local screen = Workspace.CurrentCamera.ViewportSize
	local stature: Vector3? = nil -- of the toy, for a shot that fills the picture with it
	local back = if shot.anchor == "room" then 1 elseif screen.X > screen.Y then FilmShots.BackWide else FilmShots.Back
	local toy = React.toy()
	if toy and toy:IsA("Model") and shot.anchor == "pad" then
		local _, size = toy:GetBoundingBox()
		back *= math.clamp(size.Y / Film.Big, 1, 1.5)
		stature = size
	end
	if shot.fits then
		-- a Keeper walks onto the pad only once the camera rolls
		stature = stature or Film.Usual
	end
	if shot.calm then
		FilmCalm.on(data.anchor.Position)
	end
	local steps = {}
	for _, one in shot.does or {} do
		if does[one[2]] then
			table.insert(steps, one)
		end
	end
	take = { id = data.take, shot = shot, anchor = data.anchor, began = nil, over = false, kick = 0, back = back, seen = {}, phaseAt = 0, steps = steps, size = stature }
	pcall(function()
		StarterGui:SetCore("TopbarEnabled", false)
	end)
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Last.Value + 1, frame)
	channel:FireServer("ready")
end

function ops.action(data)
	local t = take
	if not t or t.id ~= data.take then
		return
	end
	showSlate(data.slate)
	t.began = os.clock()
	mark("start", t.shot.seconds)
end

ops["end"] = function()
	mark("end")
	if take then
		take.over = true
	end
	Weapons.hold(false)
end

function ops.calibrate(data)
	local size = Workspace.CurrentCamera.ViewportSize
	print(`[Film] view {math.floor(size.X)}x{math.floor(size.Y)}`)
	showSlate(data.seconds)
end

ops.leave = leave

function Film.start()
	if not RunService:IsStudio() or not ReplicatedStorage:GetAttribute("TestSave") then
		return
	end
	task.spawn(function()
		channel = ReplicatedStorage:WaitForChild("Film") :: RemoteEvent
		channel.OnClientEvent:Connect(function(data)
			local op = ops[data.op]
			if op then
				task.spawn(op, data)
			end
		end);
		(ReplicatedStorage:WaitForChild("ToClient") :: RemoteEvent).OnClientEvent:Connect(listen)
		RunService.Heartbeat:Connect(step)
	end)
end

return Film
