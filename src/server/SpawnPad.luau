-- The hall's spawn point: the SpawnLocation itself (unseen) and the glowing voxel pad drawn over
-- it (shared/SpawnPad; client/SpawnPad brings it to life).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("MapLayout"))
local Pad = require(Shared:WaitForChild("SpawnPad"))

local SpawnPad = {}

-- a SpawnLocation left in the place file (Studio's own, with its sun picture) would sit on top
-- of the pad and take players in with it
function SpawnPad.clearDefaults()
	for _, d in Workspace:GetDescendants() do
		if d:IsA("SpawnLocation") then
			d:Destroy()
		end
	end
end

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

function SpawnPad.build(hall: Instance): SpawnLocation
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Size = Vector3.new(Layout.atrium.spawnSize, 0.2, Layout.atrium.spawnSize)
	spawn.CFrame = CFrame.new(0, 0.15, 0)
	spawn.Transparency = 1
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = hall

	local model = Instance.new("Model")
	model.Name = "SpawnPad"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	-- the middle the client measures from, which also carries the column of light
	local heart = Instance.new("Part")
	heart.Name = "Heart"
	still(heart)
	heart.Size = Vector3.one * 0.2
	heart.CFrame = CFrame.new(0, 0.2, 0)
	heart.Transparency = 1
	heart.Parent = model
	model.PrimaryPart = heart

	local foot = Instance.new("Attachment")
	foot.Parent = heart
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 13, 0)
	top.Parent = heart
	local column = Instance.new("Beam")
	column.Name = "Column"
	column.Attachment0, column.Attachment1 = foot, top
	column.FaceCamera = true
	column.Width0, column.Width1 = 11, 7
	column.Color = ColorSequence.new(Color3.fromRGB(70, 230, 255), Color3.fromRGB(255, 90, 230))
	column.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.78),
		NumberSequenceKeypoint.new(0.45, 0.9),
		NumberSequenceKeypoint.new(1, 1),
	})
	column.LightEmission = 1
	column.LightInfluence = 0
	column.Parent = heart
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(90, 220, 255)
	light.Range = 20
	light.Brightness = 1.4
	light.Parent = heart

	for _, spec in Pad.parts() do
		local part = Instance.new("Part")
		part.Name = spec.role
		still(part)
		part.Size = spec.size
		part.CFrame = if Pad.Moving[spec.role] then Pad.pose(spec.role, spec.index, 0) else CFrame.new(spec.at)
		part.Color = spec.color
		part.Material = if spec.glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part:SetAttribute("Index", spec.index)
		part.Parent = model
	end

	CollectionService:AddTag(model, "SpawnPad")
	model.Parent = hall
	return spawn
end

return SpawnPad
