-- Puts a catalogued model into the world: the asset swapped in for it if there is one,
-- otherwise the parts in its spec. `at` is the model's floor centre; its front faces +Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Flush = require(ReplicatedStorage.Shared.Flush)
local Catalog = require(ReplicatedStorage.Shared.Models.Catalog)
local PartAnim = require(ReplicatedStorage.Shared.Models.PartAnim)
local Fonts = require(ReplicatedStorage.Shared.Fonts)
local Build = require(script.Parent.Build)
local WinterMesh = require(script.Parent.WinterMesh)

local ModelLoader = {}

local function color(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function complete(model: Instance, names: { string }): boolean
	local found: { [string]: boolean } = {}
	for _, d in model:GetDescendants() do
		found[d.Name] = true
	end
	for _, name in names do
		if not found[name] then
			warn(`[Models] asset {model.Name} has no {name}, using the built-in parts`)
			return false
		end
	end
	return true
end

local function fromAsset(entry: Catalog.Entry, at: CFrame): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local asset = assets and assets:FindFirstChild(entry.id)
	if not asset or not asset:IsA("Model") or not complete(asset, entry.required or {}) then
		return nil
	end
	local model = asset:Clone()
	-- stand it on the floor, whatever pivot it was saved with
	local box, size = model:GetBoundingBox()
	local pivot = model:GetPivot()
	local floor = Vector3.new(box.Position.X, box.Position.Y - size.Y / 2, box.Position.Z)
	model:PivotTo(at * CFrame.new(pivot.Position - floor) * pivot.Rotation)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	return model
end

local DETAIL = 0.8 -- cubic studs; smaller parts are decoration that nothing needs to touch

local function fromParts(parts: { any }, at: CFrame): Model
	local model = Instance.new("Model")
	local groups: { [string]: Model } = {}
	for _, spec in parts do
		local parent: Instance = model
		if spec.group then
			local group = groups[spec.group]
			if not group then
				group = Build.model(model, spec.group)
				groups[spec.group] = group
			end
			parent = group
		end
		local rot = spec.rot or { 0, 0, 0 }
		local props: { [string]: any } = {
			Name = spec.name,
			Size = Vector3.new(spec.size[1], spec.size[2], spec.size[3]),
			CFrame = CFrame.new(spec.pos[1], spec.pos[2], spec.pos[3])
				* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3])),
			Color = color(spec.color),
			Material = (Enum.Material :: any)[spec.material or "SmoothPlastic"],
			Transparency = spec.transparency or 0,
			CanCollide = spec.collide ~= false,
			CastShadow = (spec.transparency or 0) < 0.5,
		}
		if spec.shape then
			props.Shape = (Enum.PartType :: any)[spec.shape]
		end
		local rest = props.CFrame
		props.CFrame = at * rest
		local part = Build.part(parent, props)
		if spec.size[1] * spec.size[2] * spec.size[3] < DETAIL and not spec.text then
			part.CastShadow, part.CanCollide, part.CanTouch, part.CanQuery = false, false, false, false
			part:SetAttribute("Detail", true)
		end
		if spec.anim then
			PartAnim.write(part, spec.anim, rest)
		end
		if spec.role then
			part:SetAttribute("Role", spec.role)
		end
		if spec.text then
			local label = Build.label(part, spec.text, color(spec.textColor or { 255, 255, 255 }))
			if spec.font then
				label.FontFace = (Fonts :: any)[spec.font]
				local outline = Instance.new("UIStroke")
				outline.Color = Color3.fromRGB(10, 6, 24)
				outline.Thickness = 2
				outline.Parent = label
			end
		end
		if spec.light then
			local light = Instance.new("PointLight")
			light.Range = spec.light
			light.Color = part.Color
			light.Parent = part
		end
	end
	Flush.separate(model:GetDescendants())
	return model
end

-- a winter prop as its mesh and the few parts that glow or move
local function fromWinter(entry: Catalog.Entry, at: CFrame): Model?
	local meshes, parts = WinterMesh.of(entry.id, entry.parts)
	if not meshes or not parts then
		return nil
	end
	local model = fromParts(parts, at)
	for _, mesh in meshes do
		mesh.CFrame = at * mesh.CFrame
		mesh.Parent = model
	end
	return model
end

function ModelLoader.spawn(parent: Instance, id: string, at: CFrame): Model
	local entry = assert(Catalog.get(id), `unknown model {id}`)
	local model = fromAsset(entry, at) or fromWinter(entry, at) or fromParts(entry.parts, at)
	model.Name = id
	model:SetAttribute("ModelId", id) -- lets the codex tell which machine a player is near
	local claw = model:FindFirstChild("Claw")
	if claw then
		(claw :: Model).PrimaryPart = claw:FindFirstChild("Hub") :: BasePart
	end
	model.Parent = parent
	return model
end

-- Swaps what a standing model is made of, keeping the model itself and its PromptPoint, which
-- holds the prompt. `id` lets a swapped-in asset replace the parts.
function ModelLoader.dress(model: Model, parts: { any }, at: CFrame, id: string?)
	local entry = id and Catalog.get(id)
	local fresh = (entry and fromAsset(entry, at)) or fromParts(parts, at)
	local point = model:FindFirstChild("PromptPoint")
	for _, child in model:GetChildren() do
		if child ~= point then
			child:Destroy()
		end
	end
	for _, child in fresh:GetChildren() do
		if point and child.Name == "PromptPoint" then
			child:Destroy()
		else
			child.Parent = model
		end
	end
	fresh:Destroy()
	local claw = model:FindFirstChild("Claw")
	if claw then
		(claw :: Model).PrimaryPart = claw:FindFirstChild("Hub") :: BasePart
	end
end

return ModelLoader
