-- Studio plugin: shows the arcade map in the edit view and rebuilds it when Rojo brings in changes.
-- The preview is not Archivable, so Studio never saves it, publishes it or copies it into a
-- playtest. Install: copy this file into %LOCALAPPDATA%\Roblox\Plugins and restart Studio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

if not RunService:IsEdit() then
	return
end

local NAME = "MapPreview (not saved, edits are lost)"
local SETTLE = 2 -- seconds without a change before rebuilding
local LIFT = Vector3.new(0, 0.1, 0) -- keeps the floors from flickering against the baseplate

local toolbar = plugin:CreateToolbar("Smash a Toy")
local button = toolbar:CreateButton("Map preview", "Show the arcade in the edit view", "")
button.ClickableWhenViewportHidden = true

local enabled = plugin:GetSetting("SmashAToyMapPreview") ~= false
local container: Folder? = nil
local used: { [ModuleScript]: string } = {} -- every module the last build read, with its source
local dirty = 0 -- when something last changed; 0 when the preview is current

-- Studio's own white spawn, saved in the place, would cover the game's spawn pad. It is only
-- hidden while the preview shows: LocalTransparencyModifier is never saved.
local function hideDefaults(hide: boolean)
	for _, d in Workspace:GetDescendants() do
		if d:IsA("SpawnLocation") and d.Archivable and not d:FindFirstAncestor(NAME) then
			d.LocalTransparencyModifier = if hide then 1 else 0
			for _, face in d:GetChildren() do
				if face:IsA("Decal") then
					face.LocalTransparencyModifier = if hide then 1 else 0
				end
			end
		end
	end
end

local function remove()
	hideDefaults(false)
	local old = Workspace:FindFirstChild(NAME)
	while old do
		old:Destroy()
		old = Workspace:FindFirstChild(NAME)
	end
	container = nil
end

-- `require` keeps the first result for the whole Studio session, so the build compiles the
-- current source of each module itself. World is also handed stand-ins for the services it
-- would otherwise change in the saved place.
local function loader(folder: Folder)
	local cache: { [ModuleScript]: any } = {}
	local stubs: { [string]: any } = {
		Workspace = folder,
		Lighting = {},
		PhysicsService = {
			RegisterCollisionGroup = function() end,
			CollisionGroupSetCollidable = function() end,
		},
	}
	local fakeGame = {
		GetService = function(_, name: string)
			return stubs[name] or game:GetService(name)
		end,
	}
	local function load(module: ModuleScript): any
		if cache[module] == nil then
			used[module] = module.Source
			local chunk = assert(loadstring(module.Source, "=" .. module:GetFullName()))
			setfenv(chunk, setmetatable({ script = module, require = load, game = fakeGame, workspace = folder }, { __index = getfenv() }))
			cache[module] = chunk()
		end
		return cache[module]
	end
	return load
end

local function banner(folder: Folder)
	local anchor = Instance.new("Part")
	anchor.Name, anchor.Anchored, anchor.Transparency = "Notice", true, 1
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Position = Vector3.new(0, 45, 0)
	local gui = Instance.new("BillboardGui")
	gui.Size, gui.AlwaysOnTop, gui.MaxDistance = UDim2.fromOffset(360, 44), true, 600
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 0.3
	label.BackgroundColor3, label.TextColor3 = Color3.fromRGB(20, 20, 30), Color3.fromRGB(255, 221, 51)
	label.Font, label.TextScaled = Enum.Font.FredokaOne, true
	label.Text = "PREVIEW: edits here are not kept"
	label.Parent = gui
	gui.Parent = anchor
	anchor.Parent = folder
end

local function build()
	remove()
	used = {}
	local server = ServerScriptService:FindFirstChild("Game")
	local world = server and server:FindFirstChild("World")
	if not world then
		return -- not this game, or Rojo has not synced yet
	end
	local folder = Instance.new("Folder")
	folder.Name = NAME
	folder.Archivable = false
	local ok, problem = pcall(function()
		loader(folder)(world).build()
		for _, part in folder:GetDescendants() do
			if part:IsA("BasePart") then
				part.Position += LIFT
				part.Locked = true -- a click in the viewport passes through
			end
		end
		banner(folder)
	end)
	if not ok then
		folder:Destroy()
		warn(`[MapPreview] could not build: {problem}`)
		return
	end
	folder.Parent = Workspace
	container = folder
	hideDefaults(true)
end

local function changed(): boolean
	for module, source in used do
		if not module.Parent or module.Source ~= source then
			return true
		end
	end
	return false
end

local function touch()
	dirty = os.clock()
end

local function watch(parent: Instance?)
	if parent then
		parent.DescendantAdded:Connect(touch)
		parent.DescendantRemoving:Connect(touch)
	end
end

button.Click:Connect(function()
	enabled = not enabled
	plugin:SetSetting("SmashAToyMapPreview", enabled)
	button:SetActive(enabled)
	if enabled then
		build()
	else
		remove()
	end
end)

plugin.Unloading:Connect(remove)
button:SetActive(enabled)
watch(ReplicatedStorage)
watch(ServerScriptService)
touch()

task.spawn(function()
	while true do
		task.wait(0.5)
		if enabled then
			-- a new or edited module restarts the wait, so a burst of syncs builds once
			if changed() then
				for module in used do
					used[module] = module.Parent and module.Source or nil
				end
				touch()
			end
			if dirty > 0 and os.clock() - dirty >= SETTLE then
				dirty = 0
				build()
			end
		end
	end
end)
