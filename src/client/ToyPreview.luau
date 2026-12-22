-- A toy drawn in a ViewportFrame, for menus. ImageColor3 is left for the caller to tint.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Traits = require(Shared:WaitForChild("Traits"))
local VoxelGrid = require(Shared:WaitForChild("VoxelGrid"))

local ToyPreview = {}

local templates: { [string]: Model } = {}

-- merged boxes centred on the origin, front towards -Z
local function build(toy: any, traitId: string?): Model
	local trait = Traits.get(traitId)
	local model = Instance.new("Model")
	local grid = VoxelGrid.new(toy)
	for _, box in grid:merge(grid:allKeys(), 16) do
		local entry = toy.palette[box.p]
		local part = Instance.new("Part")
		part.Anchored = true
		part.Material = Enum.Material.SmoothPlastic
		local color = entry.color
		if trait then
			color = Traits.paint(trait.look, color, entry.kind, (box.x + box.w / 2) / grid.gx,
				(box.y + box.h / 2) / grid.gy, (box.z + box.d / 2) / grid.gz, box.w * box.h * box.d).color
		end
		part.Color = Color3.fromRGB(color[1], color[2], color[3])
		part.Size = Vector3.new(box.w, box.h, box.d)
		part.CFrame = CFrame.new(box.x + box.w / 2 - grid.gx / 2, box.y + box.h / 2 - grid.gy / 2,
			box.z + box.d / 2 - grid.gz / 2)
		if entry.kind == "Glass" then
			part.Transparency = 0.35
		end
		part.Parent = model
	end
	return model
end

-- `traitId` recolors the toy the way the smash pad does (see Traits.luau)
function ToyPreview.new(toyId: string, parent: Instance, traitId: string?): ViewportFrame
	local frame = Instance.new("ViewportFrame")
	frame.Name = "Toy_" .. toyId
	frame.BackgroundTransparency = 1
	frame.Ambient = Color3.fromRGB(165, 165, 180)
	frame.LightColor = Color3.fromRGB(255, 250, 240)
	frame.LightDirection = Vector3.new(-0.3, -1, 0.6)

	local key = `{toyId}:{traitId or ""}`
	local template = templates[key]
	if not template then
		local module = Shared:WaitForChild("Toys"):FindFirstChild(toyId)
		if not module then
			frame.Parent = parent
			return frame
		end
		template = build(require(module) :: any, traitId)
		templates[key] = template
	end
	local model = template:Clone()
	model.Parent = frame
	local reach = 1
	for _, child in model:GetChildren() do
		local piece = child :: BasePart
		reach = math.max(reach, piece.Position.Magnitude + piece.Size.Magnitude / 4)
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = 20
	local eye = Vector3.new(0.45, 0.35, -1).Unit * (reach / math.sin(math.rad(10)))
	camera.CFrame = CFrame.lookAt(eye, Vector3.zero)
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent
	return frame
end

return ToyPreview
