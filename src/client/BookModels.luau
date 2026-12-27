-- The blocks the BOOK turns on its stage: every weapon at every tier and every machine at every stage,
-- made once and kept. Toys have ToyPreview and charms CharmArt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog"))
local ToolModels = require(Shared:WaitForChild("Models"):WaitForChild("ToolModels"))
local Tools = require(Shared:WaitForChild("Tools"))

local Preload = require(script.Parent.Preload)

local BookModels = {}

local templates: { [string]: Model } = {}

-- a model from a list of parts, moved so its middle is on the origin
local function fromParts(list: { any }): Model
	local model = Instance.new("Model")
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, spec in list do
		local at = Vector3.new(spec.pos[1], spec.pos[2], spec.pos[3])
		local half = Vector3.new(spec.size[1], spec.size[2], spec.size[3]) / 2
		low, high = low:Min(at - half), high:Max(at + half)
	end
	local middle = (low + high) / 2
	for _, spec in list do
		local rot = spec.rot or { 0, 0, 0 }
		local part = Instance.new("Part")
		part.Anchored = true
		part.Material = if spec.material then (Enum.Material :: any)[spec.material] else Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(spec.color[1], spec.color[2], spec.color[3])
		part.Size = Vector3.new(spec.size[1], spec.size[2], spec.size[3])
		part.CFrame = CFrame.new(Vector3.new(spec.pos[1], spec.pos[2], spec.pos[3]) - middle)
			* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		part.Transparency = spec.transparency or 0
		if spec.shape then
			part.Shape = (Enum.PartType :: any)[spec.shape]
		end
		part.Parent = model
	end
	return model
end

-- by its id in Catalog; its face is towards +Z
function BookModels.machine(id: string): Model
	local key = "machine " .. id
	templates[key] = templates[key] or fromParts(Catalog.get(id).parts)
	return templates[key]
end

-- a weapon as it looks at a tier, 0 to 5
function BookModels.tool(id: string, tier: number): Model
	local key = `tool {id} {tier}`
	if not templates[key] then
		local list = {}
		for i, spec in ToolModels.dressed(id, tier) do
			list[i] = { size = spec[1], pos = spec[2], color = spec[3], material = spec[4], shape = spec[5], rot = spec.rot, transparency = spec.clear }
		end
		templates[key] = fromParts(list)
	end
	return templates[key]
end

-- Returns a function that drops the blocks made from now on; they are made again when next needed
function BookModels.hold(): () -> ()
	local had = table.clone(templates)
	return function()
		for key in templates do
			if not had[key] then
				templates[key] = nil
			end
		end
	end
end

-- the plain weapons ahead of time, in the background; the rest are made when they are looked at
function BookModels.warm()
	for _, tool in Tools.List do
		Preload.model("tool " .. tool.id, function()
			BookModels.tool(tool.id, 0)
		end)
	end
end

-- a still picture of a model from its front, a little from above and the side; `front` as in BookStage
function BookModels.picture(parent: Instance, template: Model, front: number, size: number): ViewportFrame
	local frame = Instance.new("ViewportFrame")
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(size, size)
	frame.Ambient = Color3.fromRGB(165, 165, 180)
	frame.LightColor = Color3.fromRGB(255, 250, 240)
	frame.LightDirection = Vector3.new(-0.3, -1, -0.6 * front)
	template:Clone().Parent = frame
	local reach = 1
	for _, child in template:GetChildren() do
		local piece = child :: BasePart
		reach = math.max(reach, piece.Position.Magnitude + piece.Size.Magnitude / 4)
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = 20
	camera.CFrame = CFrame.lookAt(Vector3.new(0.45, 0.35, front).Unit * (reach / math.sin(math.rad(10))), Vector3.zero)
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent
	return frame
end

return BookModels
