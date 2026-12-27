-- Studio plugin: the day and night sky in the edit view, without Play. The "Day sky" button on the Plugins tab opens
-- a small window with the times of day; closing it takes the sky away again.
-- It runs the game's own client/DayNight, from the synced place, or from the copies built into the plugin when the
-- place has none. It never touches Lighting: what it adds is not Archivable, so Studio does not save, publish or
-- play it, and the tint, bloom and glare hang on the edit camera.
-- Install: rojo build tools/studio-preview/sky.project.json --plugin SkyPreview.rbxm
local CoreGui = game:GetService("CoreGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

if not RunService:IsEdit() then
	return
end

local NAME = "SkyPreview (not saved)"
local TIMES = {
	{ "Midnight", 0 }, { "Dawn", 6.25 }, { "Morning", 8.5 }, { "Noon", 12.5 },
	{ "Afternoon", 15.5 }, { "Dusk", 17.5 }, { "Evening", 19 }, { "Night", 22 },
}
local FAST = 12 -- a day in two minutes
local HURRY = 8 -- how much faster than in the game it fades to a time you pick
local HIGH = Vector3.new(-0.5, 0.86, 0) -- the sun's place when the open place's own clock has it low or down

-- What runs now ------------------------------------------------------------------
local hour = tonumber(plugin:GetSetting("SmashAToySkyHour")) or 12.5
local running = false
local zero = 0 -- when the running day began, on os.clock
local folder: Folder? = nil
local screen: Folder? = nil
local effects: { Instance } = {}
local day: any, sky: any = nil, nil -- client/DayNight and shared/DaySky
local loop: RBXScriptConnection? = nil

local function sources(): (ModuleScript?, Instance?)
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local scripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	local client = scripts and scripts:FindFirstChild("Client")
	local module = client and client:FindFirstChild("DayNight")
	if shared and shared:FindFirstChild("DaySky") and module then
		return module :: ModuleScript, shared
	end
	return script:FindFirstChild("DayNight") :: ModuleScript?, script:FindFirstChild("Shared")
end

local function effect(class: string, values: { [string]: any }): any
	local made = Instance.new(class) :: any
	made.Name = NAME
	made.Archivable = false
	for key, value in values do
		made[key] = value
	end
	made.Parent = Workspace.CurrentCamera
	table.insert(effects, made)
	return made
end

-- `require` keeps the first result for the whole Studio session, so the current source is compiled here, with
-- stand-ins for what the game's sky would otherwise change in the open place
local function load(module: ModuleScript, shared: Instance, rays: any): (any, any)
	local world = {
		GetServerTimeNow = function()
			return os.clock()
		end,
		GetAttribute = function(_, name: string)
			if name == "DayHour" then
				return if running then nil else hour
			end
			return if name == "DaySpeed" then FAST elseif name == "DayZero" then zero else nil
		end,
		BulkMoveTo = function(_, ...)
			Workspace:BulkMoveTo(...)
		end,
	}
	local stubs: { [string]: any } = {
		Workspace = setmetatable({}, {
			__index = function(_, key)
				return if key == "CurrentCamera" then Workspace.CurrentCamera else world[key]
			end,
		}),
		ReplicatedStorage = {
			WaitForChild = function()
				return shared
			end,
		},
		Lighting = {
			GetSunDirection = function()
				local toward = Lighting:GetSunDirection()
				return if toward.Y > 0.8 then toward else HIGH.Unit
			end,
		},
	}
	local fakeGame = {
		GetService = function(_, name: string)
			return stubs[name] or game:GetService(name :: any)
		end,
	}
	local function nothing() end
	local beside = {
		Atmosphere = {
			day = nothing,
			behind = nothing,
			sun = function(much: number)
				rays.Intensity, rays.Enabled = 0.04 * much, much > 0
			end,
		},
		GodRays = { day = nothing },
		Pace = {
			light = function()
				return false
			end,
		},
	}
	local cache: { [any]: any } = {}
	local function run(one: any): any
		if typeof(one) ~= "Instance" then
			return one -- a stand-in
		end
		if cache[one] == nil then
			local chunk = assert(loadstring(one.Source, "=" .. one.Name))
			local me: any = if one == module then { Parent = beside } else one
			setfenv(chunk, setmetatable({ script = me, require = run, game = fakeGame }, { __index = getfenv() }) :: any)
			cache[one] = chunk()
		end
		return cache[one]
	end
	return run(module), { DaySky = run(shared:FindFirstChild("DaySky")), LightLooks = run(shared:FindFirstChild("LightLooks")) }
end

local function stop()
	if loop then
		loop:Disconnect()
		loop = nil
	end
	for _, one in effects do
		one:Destroy()
	end
	table.clear(effects)
	-- by name too: a plugin that is reloaded has forgotten its folder
	for _, home in { Workspace, CoreGui, Workspace.CurrentCamera } :: { Instance } do
		for _, child in home:GetChildren() do
			if child.Name == NAME then
				child:Destroy()
			end
		end
	end
	folder, screen, day, sky = nil, nil, nil, nil
end

local function start(): string?
	stop()
	local module, shared = sources()
	if not module or not shared then
		return "This place has no day sky in it"
	end
	local home, pixels = Instance.new("Folder"), Instance.new("Folder")
	folder, screen = home, pixels
	for _, one in { home, pixels } do
		one.Name = NAME
		one.Archivable = false
	end
	home.Parent, pixels.Parent = Workspace, CoreGui
	local ok, problem = pcall(function()
		local rays = effect("SunRaysEffect", { Intensity = 0, Spread = 0.6, Enabled = false })
		local made, pure = load(module, shared, rays)
		-- the pictures are drawn for the game's tint, so the edit view gets it as well
		local look = pure.LightLooks.current()
		local hall = look.hall
		effect("ColorCorrectionEffect", { TintColor = hall.tint, Saturation = hall.saturation, Contrast = hall.contrast, Brightness = hall.brightness })
		effect("BloomEffect", look.bloom)
		made.init(home, pixels)
		for _, one in home:GetDescendants() do
			one.Archivable = false
			if one:IsA("BasePart") then
				one.Locked = true -- a click in the viewport passes through
			end
		end
		day, sky = made, pure.DaySky
	end)
	if not ok then
		stop()
		warn(`[SkyPreview] {problem}`)
		return "The sky could not start: see Output"
	end
	loop = RunService.Heartbeat:Connect(function(dt)
		if running then
			hour = (sky.read({
				GetAttribute = function(_, name: string)
					return if name == "DaySpeed" then FAST elseif name == "DayZero" then zero else nil
				end,
				GetServerTimeNow = function()
					return os.clock()
				end,
			}))
		end
		local fine, fault = pcall(day.update, dt, HURRY)
		if not fine then
			warn(`[SkyPreview] {fault}`)
			stop()
		end
	end)
	return nil
end

-- The window ---------------------------------------------------------------------
local INK, PLATE, LIT = Color3.fromRGB(240, 244, 255), Color3.fromRGB(58, 70, 120), Color3.fromRGB(255, 196, 72)

local toolbar = plugin:CreateToolbar("Smash a Toy sky")
local button = toolbar:CreateButton("Day sky", "Show the day and night sky while you fly around", "rbxassetid://6196665106")
button.ClickableWhenViewportHidden = true
local info = DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Float, false, true, 340, 230, 280, 210)
local widget = plugin:CreateDockWidgetPluginGui("SmashAToySkyPreview", info)
widget.Title = "Day sky"

local root = Instance.new("Frame")
root.Size = UDim2.fromScale(1, 1)
root.BackgroundColor3 = Color3.fromRGB(30, 34, 62)
root.BorderSizePixel = 0
root.Active = true
root.Parent = widget

local function round(one: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = one
end

local function press(text: string, position: UDim2, size: UDim2, act: () -> ()): TextButton
	local one = Instance.new("TextButton")
	one.Text = text
	one.Position, one.Size = position, size
	one.BackgroundColor3, one.TextColor3 = PLATE, INK
	one.Font, one.TextSize = Enum.Font.GothamBold, 13
	one.BorderSizePixel = 0
	one.Parent = root
	round(one)
	one.Activated:Connect(act)
	return one
end

local clock = Instance.new("TextLabel")
clock.Position, clock.Size = UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 30)
clock.BackgroundTransparency = 1
clock.Font, clock.TextSize, clock.TextColor3 = Enum.Font.GothamBold, 22, INK
clock.Parent = root

local bar = Instance.new("Frame")
bar.Position, bar.Size = UDim2.fromOffset(20, 50), UDim2.new(1, -40, 0, 12)
bar.BackgroundColor3 = PLATE
bar.Active = true
bar.Parent = root
round(bar)
local knob = Instance.new("Frame")
knob.AnchorPoint, knob.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(22, 22)
knob.BackgroundColor3 = LIT
knob.Parent = bar
round(knob)

local play: TextButton
local chosen: { TextButton } = {}
local problem: string? = nil

local function paint()
	local minutes = math.floor(hour * 60 + 0.5) % 1440
	clock.Text = problem or string.format("%d:%02d", minutes // 60, minutes % 60)
	clock.TextSize = if problem then 14 else 22
	knob.Position = UDim2.fromScale(hour / 24, 0.5)
	play.Text = if running then "Stop here" else "Run the whole day"
	play.BackgroundColor3 = if running then LIT else PLATE
	play.TextColor3 = if running then root.BackgroundColor3 else INK
	for i, one in chosen do
		local on = not running and math.abs(TIMES[i][2] :: number - hour) < 0.01
		one.BackgroundColor3 = if on then LIT else PLATE
		one.TextColor3 = if on then root.BackgroundColor3 else INK
	end
end

local function pick(at: number)
	running = false
	hour = math.clamp(at, 0, 23.99)
	plugin:SetSetting("SmashAToySkyHour", hour)
	paint()
end

for i, time in TIMES do
	local column, row = (i - 1) % 4, (i - 1) // 4
	chosen[i] = press(time[1] :: string, UDim2.new(column / 4, 6, 0, 82 + row * 40), UDim2.new(0.25, -12, 0, 32), function()
		pick(time[2] :: number)
	end)
end
play = press("", UDim2.fromOffset(6, 168), UDim2.new(1, -12, 0, 34), function()
	running = not running
	if running then
		zero = os.clock() - hour / 24 * (if sky then sky.Length else 1440) / FAST
	else
		pick(hour)
	end
	paint()
end)

local dragging = false
local function slide(input: InputObject)
	pick((input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X * 24)
end
for _, one in { bar, knob } do
	one.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			slide(input)
		end
	end)
end
root.InputChanged:Connect(function(input)
	if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
		slide(input)
	end
end)
root.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = false
	end
end)

local function follow()
	button:SetActive(widget.Enabled)
	if widget.Enabled then
		problem = start()
	else
		running = false
		stop()
	end
	paint()
end

button.Click:Connect(function()
	widget.Enabled = not widget.Enabled
end)
widget:GetPropertyChangedSignal("Enabled"):Connect(follow)
plugin.Unloading:Connect(stop)
-- Studio opens a window again that was open last time. The sky waits for the button, so nothing shows unasked
widget.Enabled = false
stop()
paint()

while task.wait(0.1) do
	if running then
		paint()
	end
end
