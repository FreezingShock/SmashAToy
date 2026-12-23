-- The game's loading screen: the logo, a voxel duck putting itself together and a progress bar,
-- over everything until the save has arrived (Hud.setState sets the player's "TitleReady"), so
-- nobody watches their character stand at the hall spawn. It runs from ReplicatedFirst, before
-- the game has replicated, so it needs nothing from the game to start: the logo picture and the
-- fonts are swapped in when Shared arrives.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LEAST = 1.6 -- seconds on screen, so the duck is seen whole
local MOST = 20 -- never keeps anyone out, whatever fails to arrive
local FALL = 0.3 -- seconds a block takes to land

local DARK = Color3.fromRGB(18, 13, 38)
local CREAM = Color3.fromRGB(255, 232, 102)
local GOLD = Color3.fromRGB(255, 217, 46)

local player = Players.LocalPlayer
local still = GuiService.ReducedMotionEnabled

local function make(className: string, props: { [string]: any }): any
	local object = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			(object :: any)[key] = value
		end
	end
	object.Parent = props.Parent
	return object
end

local function words(props: { [string]: any }): TextLabel
	props.BackgroundTransparency = 1
	props.Font = props.Font or Enum.Font.FredokaOne
	props.TextColor3 = props.TextColor3 or CREAM
	local label = make("TextLabel", props)
	make("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 3, Parent = label })
	return label
end

local gui = make("ScreenGui", { Name = "Loading", DisplayOrder = 100, IgnoreGuiInset = true, ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.None })
-- a button, so that no press reaches the title behind it
local back = make("TextButton", { Name = "Back", Size = UDim2.fromScale(1, 1), BackgroundColor3 = DARK,
	BorderSizePixel = 0, Text = "", AutoButtonColor = false, Selectable = false, Parent = gui })

local column = make("Frame", { Name = "Column", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(520, 560), BackgroundTransparency = 1, Parent = back })
local fit = make("UIScale", { Parent = column })

local logo = make("Frame", { Name = "Logo", Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 1, Parent = column })
local typed = make("Frame", { Name = "Typed", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = logo })
words({ Size = UDim2.new(1, 0, 0, 110), Position = UDim2.fromOffset(0, 16), Text = "SMASH", TextSize = 96, Rotation = -3, Parent = typed })
words({ Size = UDim2.new(1, 0, 0, 80), Position = UDim2.fromOffset(0, 114), Text = "A TOY", TextSize = 70,
	TextColor3 = Color3.fromRGB(75, 190, 255), Parent = typed })

-- the duck, in blocks; later boxes paint over earlier ones. It faces -Z.
local YELLOW, DEEP = Color3.fromRGB(255, 214, 51), Color3.fromRGB(240, 176, 24)
local ORANGE, EYE = Color3.fromRGB(255, 128, 36), Color3.fromRGB(32, 26, 48)
local BOXES: { { any } } = {
	-- x, y, z, width, height, depth, color
	{ 1, 0, 0, 1, 1, 2, ORANGE }, { 4, 0, 0, 1, 1, 2, ORANGE },
	{ 0, 1, 1, 6, 3, 5, YELLOW },
	{ -1, 2, 2, 1, 1, 3, DEEP }, { 6, 2, 2, 1, 1, 3, DEEP },
	{ 2, 3, 6, 2, 1, 1, DEEP },
	{ 1, 4, 1, 4, 3, 4, YELLOW },
	{ 2, 4, 0, 2, 1, 1, ORANGE },
	{ 1, 5, 1, 1, 1, 1, EYE }, { 4, 5, 1, 1, 1, 1, EYE },
	{ 2, 7, 2, 2, 1, 1, DEEP },
}

local cells: { [string]: { x: number, y: number, z: number, color: Color3 } } = {}
for _, box in BOXES do
	for x = box[1], box[1] + box[4] - 1 do
		for y = box[2], box[2] + box[5] - 1 do
			for z = box[3], box[3] + box[6] - 1 do
				cells[`{x} {y} {z}`] = { x = x, y = y, z = z, color = box[7] }
			end
		end
	end
end
-- a block boxed in on all six sides is never seen
local blocks = {}
for _, cell in cells do
	local x, y, z = cell.x, cell.y, cell.z
	if not (cells[`{x - 1} {y} {z}`] and cells[`{x + 1} {y} {z}`] and cells[`{x} {y - 1} {z}`]
		and cells[`{x} {y + 1} {z}`] and cells[`{x} {y} {z - 1}`] and cells[`{x} {y} {z + 1}`]) then
		table.insert(blocks, cell)
	end
end
-- bottom up, sweeping across, the same every time
table.sort(blocks, function(a, b)
	if a.y ~= b.y then
		return a.y < b.y
	elseif a.z ~= b.z then
		return a.z > b.z
	end
	return a.x < b.x
end)

local stage = make("ViewportFrame", { Name = "Duck", Position = UDim2.fromOffset(100, 204), Size = UDim2.fromOffset(320, 260),
	BackgroundTransparency = 1, Ambient = Color3.fromRGB(150, 145, 170), LightColor = Color3.fromRGB(255, 250, 240),
	LightDirection = Vector3.new(-0.3, -1, 0.6), Parent = column })
local camera = make("Camera", { FieldOfView = 20, Parent = stage })
camera.CFrame = CFrame.lookAt(Vector3.new(0.55, 0.42, -1).Unit * 40, Vector3.new(0, 0, 0))
stage.CurrentCamera = camera

local parts: { BasePart } = {}
local homes: { Vector3 } = {}
for i, cell in blocks do
	homes[i] = Vector3.new(cell.x + 0.5 - 3, cell.y + 0.5 - 4, cell.z + 0.5 - 3.5)
	parts[i] = make("Part", { Anchored = true, Size = Vector3.one * 0.96, Color = cell.color,
		Material = Enum.Material.SmoothPlastic, CFrame = CFrame.new(homes[i]), Transparency = 1, Parent = stage })
end

local track = make("Frame", { Name = "Track", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 482),
	Size = UDim2.fromOffset(380, 24), BackgroundColor3 = Color3.fromRGB(8, 5, 20), BorderSizePixel = 0, Parent = column })
make("UIStroke", { Color = Color3.fromRGB(96, 74, 170), Thickness = 3, Parent = track })
local fill = make("Frame", { Name = "Fill", Position = UDim2.fromOffset(3, 3), Size = UDim2.new(0, 0, 1, -6),
	BackgroundColor3 = GOLD, BorderSizePixel = 0, Parent = track })
local note = words({ Name = "Note", Position = UDim2.fromOffset(0, 516), Size = UDim2.new(1, 0, 0, 26), Text = "LOADING THE ARCADE",
	TextSize = 20, Parent = column })

gui.Parent = player:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()
ContextActionService:BindActionAtPriority("Loading", function()
	return Enum.ContextActionResult.Sink
end, false, 3000, Enum.KeyCode.ButtonA)

-- the drawn logo, once the game has sent its id and the picture is here
task.spawn(function()
	local shared = ReplicatedStorage:WaitForChild("Shared", MOST)
	local module = shared and shared:WaitForChild("ArtIds", MOST)
	if not module then
		return
	end
	local id = (require(module) :: any).logo
	if (id or 0) == 0 then
		return
	end
	local picture = make("ImageLabel", { Name = "Picture", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit, Image = `rbxassetid://{id}`, ImageTransparency = 1, Parent = logo })
	while gui.Parent and not picture.IsLoaded do
		task.wait(0.1)
	end
	picture.ImageTransparency = 0
	typed.Visible = false
end)

local started = os.clock()
local shown = 0 -- how far the bar is, 0 to 1
local placed = 0 -- blocks on their way or landed
local landing: { [number]: number } = {} -- block -> when it left
local beat: RBXScriptConnection

local function lift()
	beat:Disconnect()
	ContextActionService:UnbindAction("Loading")
	back.Active = false
	if still then
		gui:Destroy()
		return
	end
	local away = TweenService:Create(back, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.In),
		{ Position = UDim2.fromScale(0, -1.1) })
	away:Play()
	task.delay(0.5, function()
		gui:Destroy()
	end)
end

beat = RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	local view = Workspace.CurrentCamera
	if view and view.ViewportSize.X > 1 then
		fit.Scale = math.min(1, view.ViewportSize.Y / 600, view.ViewportSize.X / 560)
	end
	local ready = player:GetAttribute("TitleReady") == true or now - started >= MOST
	-- the bar waits short of the end until the save is here
	local goal = if ready then 1 elseif game:IsLoaded() then 0.9 else 0.6
	shown = math.min(goal, shown + dt / LEAST)
	fill.Size = UDim2.new(shown, -6 * shown, 1, -6)

	local want = math.floor(shown * #parts)
	while placed < want do
		placed += 1
		landing[placed] = now + (placed % 4) * 0.02
	end
	for i, left in landing do
		local alpha = if still then 1 else math.clamp((now - left) / FALL, 0, 1)
		parts[i].Transparency = if now < left and not still then 1 else 0
		local drop = (1 - alpha) * (1 - alpha) * 7
		parts[i].CFrame = CFrame.new(homes[i] + Vector3.new(0, drop, 0))
		if alpha >= 1 then
			landing[i] = nil
		end
	end
	if shown >= 1 and next(landing) == nil and now - started >= LEAST then
		note.Text = "READY"
		lift()
	end
end)
