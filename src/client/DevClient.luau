-- Studio's test controls on this screen: open windows, aim the camera for a screenshot, hide the HUD,
-- measure frames. Reached through a BindableFunction, as server/Dev.luau is. Studio only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local LightLooks = require(Shared:WaitForChild("LightLooks"))
local Tour = require(Shared:WaitForChild("Tour"))

local Ablate = require(script.Parent.Ablate)
local Anim = require(script.Parent.Anim)
local Atmosphere = require(script.Parent.Atmosphere)
local CamTrace = require(script.Parent.CamTrace)
local Film = require(script.Parent.Film)
local Highlighter = require(script.Parent.Highlighter)
local Hud = require(script.Parent.Hud)
local Windows = require(script.Parent.Windows)

local DevClient = {}

DevClient.Bridge = "DevClientBridge"

local CAMERA = "DevCamera"
local UserInputService = game:GetService("UserInputService")

-- what has been pressed and moved, so a test can tell that someone else is at the keyboard
local presses, moves, lastInput = 0, 0, 0
local cut: { BasePart } = {}

local send: (string, any?) -> ()
local hidden: { LayerCollector } = {}
local held = false

local commands: { [string]: (any) -> any } = {}

function commands.help()
	return "open NAME or {name=,tab=,item=} (shop, upgrades, machine, book, items, settings, bags; a wrong tab lists the right ones), close, title, windows, "
		.. "shot {view=pad|claw|1..n} or {from=,at=,fov=}, cut=HEIGHT hides what is above, free, hud true|false, light LOOK or {look=,light={},hall={},air={},bloom={},depth={},rays={}}, "
		.. "phone [id|false] (Kit.run does this one itself), where TEXT, pad, input RESET, send {kind,payload}, perf {seconds=}, ablate {seconds=,rounds=,only={},hold=}, frames {name=,hide={}}, closing {name=,without={}}, outlines true|false, hudparts {depth=,seconds=}, camtrace start|stop|{from=,count=}, cost {seconds=}"
end

function commands.open(what: any)
	if type(what) == "table" then
		local tabs = Windows.tabs(what.name)
		-- a wrong name would open the first tab and look like it worked
		assert(table.find(tabs, what.tab), `{what.name} has no tab "{what.tab}": {if #tabs > 0 then table.concat(tabs, ", ") else "it has none"}`)
		Hud.open(what.name, { tab = what.tab, item = what.item })
		return `{what.name} {what.tab}`
	end
	Hud.open(what)
	return what
end

function commands.close()
	Hud.closeMenu()
	Hud.closePanel()
	return "closed"
end

function commands.title()
	Hud.openMenu()
	return "title"
end

-- every window in turn: how long it takes to build, and the worst frame while it opens
function commands.windows()
	local out = {}
	local names = {}
	for _, button in Windows.Buttons do
		if button.opens then
			table.insert(names, button.opens)
		end
	end
	-- and what has no button in the side tray
	table.insert(names, "settings")
	table.insert(names, "bags")
	for _, name in names do
		local began = os.clock()
		local ok, problem = pcall(Hud.open, name)
		local built = os.clock() - began
		local worst = 0
		for _ = 1, 20 do
			worst = math.max(worst, RunService.RenderStepped:Wait())
		end
		table.insert(out, if ok
			then `{name}: {math.floor(built * 1000 + 0.5)} ms to build, worst frame {math.floor(worst * 1000 + 0.5)} ms`
			else `{name}: ERROR {problem}`)
		Hud.closePanel()
	end
	return table.concat(out, "\n")
end

-- Why is opening a window slow? Each of the first frames after it, in ms. `hide` names things in the
-- window to leave undrawn (GuiObject names, such as "View" or "Cards"), to find the one that costs.
function commands.frames(info: any)
	Hud.closePanel()
	task.wait(1)
	local began = os.clock()
	Hud.open(info.name)
	local built = os.clock() - began
	local hidden_ = 0
	for _, d in (Players.LocalPlayer:FindFirstChildOfClass("PlayerGui") :: PlayerGui):GetDescendants() do
		if d:IsA("GuiObject") and table.find(info.hide or {}, d.Name) then
			d.Visible = false
			hidden_ += 1
		end
	end
	local times = {}
	for i = 1, 20 do
		times[i] = math.floor(RunService.RenderStepped:Wait() * 1000 + 0.5)
	end
	Hud.closePanel()
	return `{info.name}: {math.floor(built * 1000 + 0.5)} ms to build, {hidden_} hidden, frames {table.concat(times, " ")}`
end

-- The same for closing one: the first frames after it, in ms. `without` leaves out steps of the close
-- ("fade", "scale", "buttons", "destroy").
function commands.closing(info: any)
	Hud.closePanel()
	Hud.open(info.name)
	task.wait(1.5)
	for _, step in info.without or {} do
		Anim.without[step] = true
	end
	local began = os.clock()
	Hud.closePanel()
	local called = os.clock() - began
	local times = {}
	for i = 1, 20 do
		times[i] = math.floor(RunService.RenderStepped:Wait() * 1000 + 0.5)
	end
	table.clear(Anim.without)
	return `close {info.name}: {math.floor(called * 1000 + 0.5)} ms in the call, frames {table.concat(times, " ")}`
end

function commands.outlines(on: boolean)
	Highlighter.off = not on
	return `outlines {if on then "on" else "off"}, {Highlighter.stats().lights} things asking for one`
end

-- What each part of the play screen costs to draw: hides them one at a time, down to `depth` under
-- FactoryHud, and times the frames. Every part is put back; "all" is the screen untouched.
function commands.hudparts(info: any)
	local gui = (Players.LocalPlayer:FindFirstChildOfClass("PlayerGui") :: PlayerGui):FindFirstChild("FactoryHud")
	assert(gui, "no FactoryHud")
	local parts: { { any } } = {}
	local function walk(node: Instance, path: string, depth: number)
		for i, child in node:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				local name = `{path}{child.Name}#{i}`
				table.insert(parts, { child, name })
				if depth > 1 then
					walk(child, name .. "/", depth - 1)
				end
			end
		end
	end
	walk(gui, "", info and info.depth or 2)
	local function time(): number
		task.wait(0.5)
		local frames, total = 0, 0
		repeat
			total += RunService.RenderStepped:Wait()
			frames += 1
		until total >= (info and info.seconds or 3)
		return total * 1000 / frames
	end
	local out = { string.format("all: %.2f ms, %d objects", time(), #gui:GetDescendants()) }
	for _, entry in parts do
		local part, name = entry[1], entry[2]
		local objects = #part:GetDescendants() + 1
		part.Visible = false
		local ms = time()
		part.Visible = true
		table.insert(out, string.format("without %s: %.2f ms, %d objects", name, ms, objects))
	end
	table.insert(out, string.format("all: %.2f ms", time()))
	return table.concat(out, "\n")
end

function commands.hud(show: boolean)
	if show then
		for _, gui in hidden do
			gui.Enabled = true
		end
		table.clear(hidden)
	else
		for _, gui in (Players.LocalPlayer:FindFirstChildOfClass("PlayerGui") :: PlayerGui):GetChildren() do
			if gui:IsA("ScreenGui") and gui.Enabled then
				gui.Enabled = false
				table.insert(hidden, gui)
			end
		end
	end
	return show
end

local function uncut()
	for _, part in cut do
		part.LocalTransparencyModifier = 0
	end
	table.clear(cut)
end

local function plot(): Model
	for _, model in workspace:WaitForChild("Factories"):GetChildren() do
		if model:GetAttribute("Owner") == Players.LocalPlayer.UserId then
			return model
		end
	end
	error("no room of yours")
end

local function lookAt(model: Instance, name: string, distance: number): CFrame
	local found = assert(model:FindFirstChild(name, true), `no {name}`) :: any
	local at = (found:GetPivot() :: CFrame).Position
	local centre = (plot():GetPivot() :: CFrame).Position
	local toward = Vector3.new(centre.X - at.X, 0, centre.Z - at.Z)
	toward = if toward.Magnitude > 1 then toward.Unit else Vector3.zAxis
	return CFrame.lookAt(at + toward * distance + Vector3.new(0, distance * 0.55, 0), at + Vector3.new(0, 2, 0))
end

local function view(info: any): CFrame
	if info.from then
		return CFrame.lookAt(info.from, info.at)
	end
	local which = info.view or "pad"
	if which == "pad" then
		return lookAt(plot(), "PadTop", 18)
	elseif which == "claw" then
		return lookAt(plot(), "ClawMachine", 24)
	end
	local index = tonumber(which) or 1
	local room = tonumber(string.match(plot().Name, "%d+")) or 1
	local spots = Tour.spots(room, 0)
	return assert(spots[index], `hall views are 1 to {#spots}`).from
end

-- records the fight camera frame by frame: "start", then "stop", then { from = 1, count = 200 } for the lines
function commands.camtrace(what: any)
	if what == "stop" then
		return CamTrace.stop()
	elseif type(what) == "table" then
		return CamTrace.read(what.from or 1, what.count or 200)
	end
	return `{CamTrace.start()}\n{CamTrace.Legend}`
end

-- holds the camera until `free`, for screen_capture
function commands.shot(info: any)
	local target = view(info or {})
	local camera = workspace.CurrentCamera
	if held then
		RunService:UnbindFromRenderStep(CAMERA)
	end
	held = true
	uncut()
	if info and info.cut then
		-- hides everything that starts above this height, such as a ceiling
		for _, part in workspace:GetDescendants() do
			if part:IsA("BasePart") and part.Position.Y - part.Size.Y / 2 >= info.cut then
				part.LocalTransparencyModifier = 1
				table.insert(cut, part)
			end
		end
	end
	RunService:BindToRenderStep(CAMERA, Enum.RenderPriority.Last.Value, function()
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = info and info.fov or 70
		camera.CFrame = target
	end)
	return "camera held"
end

-- Tries on one of LightLooks' looks, with any of its numbers changed, on this screen only
function commands.light(what: any)
	local info = if type(what) == "table" then what else { look = what }
	local look = assert(LightLooks.Looks[info.look or LightLooks.Winter], `no look "{info.look}"`)
	Atmosphere.wear(LightLooks.from(look, {
		light = info.light, hall = info.hall, air = info.air, bloom = info.bloom, depth = info.depth, rays = info.rays,
	}))
	return `light: {info.look or LightLooks.Winter}`
end

function commands.free()
	uncut()
	if held then
		held = false
		RunService:UnbindFromRenderStep(CAMERA)
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
		workspace.CurrentCamera.FieldOfView = 70
	end
	return "camera free"
end

-- Buttons on screen whose name or words contain `text`, with their middle in GUI coordinates, which is
-- what Studio's mouse input takes. A script cannot press a button itself.
function commands.where(text: string)
	local wanted = string.lower(text or "")
	local out = {}
	for _, button in (Players.LocalPlayer:FindFirstChildOfClass("PlayerGui") :: PlayerGui):GetDescendants() do
		if button:IsA("GuiButton") then
			local label = button.Name
			for _, child in button:GetDescendants() do
				if child:IsA("TextLabel") then
					label ..= " " .. (child.Text or "")
				end
			end
			local shown, parent = true, button :: Instance?
			while parent and not parent:IsA("PlayerGui") do
				if (parent:IsA("GuiObject") and not parent.Visible) or (parent:IsA("ScreenGui") and not parent.Enabled) then
					shown = false
				end
				parent = parent.Parent
			end
			if shown and string.find(string.lower(label), wanted, 1, true) then
				local middle = button.AbsolutePosition + button.AbsoluteSize / 2
				table.insert(out, `{label} @ {math.floor(middle.X)},{math.floor(middle.Y)}`)
			end
		end
	end
	return if #out > 0 then table.concat(out, "; ", 1, math.min(#out, 25)) else "no button on screen matches"
end

-- the toy on your pad as this screen draws it, which can differ from the server's
function commands.pad()
	local top = (assert(plot():FindFirstChild("PadTop", true), "no pad") :: BasePart)
	local folder = assert(plot():FindFirstChild("Toy", true), "no toy folder")
	local low, high, parts = math.huge, -math.huge, 0
	for _, part in folder:GetDescendants() do
		if part:IsA("BasePart") then
			low = math.min(low, part.Position.Y - part.Size.Y / 2)
			high = math.max(high, part.Position.Y + part.Size.Y / 2)
			parts += 1
		end
	end
	if parts == 0 then
		return "nothing on the pad"
	end
	local surface = top.Position.Y + top.Size.Y / 2
	return { parts = parts, padTop = surface, lowest = low, highest = high, gap = low - surface }
end

-- presses and mouse moves seen since the last reset. Studio's simulated input counts too.
function commands.input(reset: boolean?)
	local out = { presses = presses, moves = moves,
		secondsAgo = if lastInput > 0 then math.floor(os.clock() - lastInput) else -1 }
	if reset then
		presses, moves, lastInput = 0, 0, 0
	end
	return out
end

function commands.send(message: any)
	send(message.kind, message.payload)
	return "sent"
end

function commands.perf(info: any)
	local times = {}
	local total = 0
	repeat
		local step = RunService.RenderStepped:Wait()
		table.insert(times, step)
		total += step
	until total >= (info and info.seconds or 3)
	table.sort(times)
	local function ms(seconds: number): number
		return math.floor(seconds * 1000 + 0.5)
	end
	local out: any = {
		fps = math.floor(#times / total + 0.5),
		p95Ms = ms(times[math.max(1, math.floor(#times * 0.95))]),
		worstFrameMs = ms(times[#times]),
	}
	local stats = game:GetService("Stats") :: any
	for key, property in { memoryMb = "TotalMemory", instances = "InstanceCount", drawCalls = "SceneDrawcallCount", triangles = "SceneTriangleCount" } do
		local ok, value = pcall(function()
			return if property == "TotalMemory" then stats:GetTotalMemoryUsageMb() else stats[property]
		end)
		if ok then
			out[key] = math.floor(value)
		end
	end
	return out
end

commands.ablate = Ablate.run

-- what each timed system costs on this screen (shared/FrameCost)
function commands.cost(info: any)
	return FrameCost.measure(info and info.seconds or 8, function()
		return RunService.RenderStepped:Wait()
	end)
end

function DevClient.run(name: string, argument: any): any
	local command = commands[name]
	if not command then
		return `ERROR: no command "{name}". {commands.help()}`
	end
	local ok, result = pcall(command, argument)
	return if ok then result else `ERROR: {result}`
end

function DevClient.start(sender: (string, any?) -> ())
	if not RunService:IsStudio() then
		return
	end
	send = sender
	UserInputService.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind and (kind == Enum.UserInputType.Keyboard or kind.Name:find("^MouseButton") or kind == Enum.UserInputType.Touch) then
			presses, lastInput = presses + 1, os.clock()
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			moves, lastInput = moves + 1, os.clock()
		end
	end)
	Film.start()
	local bridge = Instance.new("BindableFunction")
	bridge.Name = DevClient.Bridge
	bridge.OnInvoke = DevClient.run
	bridge.Parent = ReplicatedStorage
end

return DevClient
