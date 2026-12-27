-- A toy drawn in a ViewportFrame, for menus. ImageColor3 is left for the caller to tint.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Keepers = require(Shared:WaitForChild("Keepers"))
local Traits = require(Shared:WaitForChild("Traits"))
local VoxelGrid = require(Shared:WaitForChild("VoxelGrid"))

local Preload = require(script.Parent.Preload)

local ToyPreview = {}

local templates: { [string]: Model } = {}

-- merged boxes centred on the origin, front towards -Z
local function build(toy: any, traitId: string?): Model
	local trait = Traits.get(traitId)
	local model = Instance.new("Model")
	toy = Traits.dress(toy, traitId)
	local grid = VoxelGrid.new(toy)
	-- a trait's colors run across the toy, so its boxes stay small enough to show them
	for _, box in if trait then grid:merge(grid:allKeys(), 16) else VoxelGrid.shell(grid, toy.palette) do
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

-- Returns a function that drops the blocks made from now on; they are made again when next needed
function ToyPreview.hold(): () -> ()
	local had = table.clone(templates)
	return function()
		for key in templates do
			if not had[key] then
				templates[key] = nil
			end
		end
	end
end

-- the toy's blocks, made once and kept; nil for an id there is no toy for
function ToyPreview.template(toyId: string, traitId: string?): Model?
	local key = `{toyId}:{traitId or ""}`
	if not templates[key] then
		local module = Keepers.module(toyId)
		if not module then
			return nil
		end
		templates[key] = build(require(module) :: any, traitId)
	end
	return templates[key]
end

-- makes the toy's blocks ahead of time, in the background
function ToyPreview.warm(toyId: string, traitId: string?)
	Preload.model(`toy {toyId}:{traitId or ""}`, function()
		ToyPreview.template(toyId, traitId)
	end)
end

-- `traitId` recolors the toy the way the smash pad does (see Traits.luau)
function ToyPreview.new(toyId: string, parent: Instance, traitId: string?): ViewportFrame
	local frame = Instance.new("ViewportFrame")
	frame.Name = "Toy_" .. toyId
	frame.BackgroundTransparency = 1
	frame.Ambient = Color3.fromRGB(165, 165, 180)
	frame.LightColor = Color3.fromRGB(255, 250, 240)
	frame.LightDirection = Vector3.new(-0.3, -1, 0.6)

	local template = ToyPreview.template(toyId, traitId)
	if not template then
		frame.Parent = parent
		return frame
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
