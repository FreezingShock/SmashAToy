-- The hall in winter: snow, ice and lights on what is already there. Does nothing while Winter.enabled is off.
local Shared = game:GetService("ReplicatedStorage").Shared
local Winter = require(Shared.Winter)
local WinterHall = require(Shared.WinterHall)

local WinterKit = require(Shared.WinterKit)

local WinterShell = {}

-- an imported winter mesh, nil until its model is in assets/models
local function imported(id: string): MeshPart?
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local model = assets and assets:FindFirstChild(id)
	if not model then
		return nil
	end
	if model:IsA("MeshPart") then
		return model
	end
	for _, inside in model:GetDescendants() do
		if inside:IsA("MeshPart") then
			return inside
		end
	end
	return nil
end

-- Makes parts of a WinterKit list. Nothing here is solid, casts a shadow or gets in the way of a ray.
function WinterShell.place(parent: Instance, pieces: { any }, origin: CFrame?)
	local from = origin or CFrame.identity
	for _, piece in pieces do
		local part: any
		local mesh = piece.mesh and imported(piece.mesh)
		if mesh then
			part = mesh:Clone()
			part:ClearAllChildren()
		elseif piece.shape == "Wedge" then
			part = Instance.new("WedgePart")
		elseif piece.shape == "CornerWedge" then
			part = Instance.new("CornerWedgePart")
		else
			part = Instance.new("Part")
			if piece.shape then
				part.Shape = (Enum.PartType :: any)[piece.shape]
			end
		end
		part.Name = "Winter_" .. (piece.kind or "piece")
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.Size = piece.size
		part.CFrame = from * piece.at
		part.Color = piece.color
		part.Material = (Enum.Material :: any)[piece.material]
		part.Transparency = piece.clear or 0
		part.Reflectance = piece.shine or 0
		if piece.move == "twinkle" then
			part:SetAttribute("Phase", piece.phase or 0)
			part:AddTag("WinterTwinkle")
		end
		if piece.roof then
			part:AddTag("Roof")
		end
		if piece.fine then
			part:AddTag("WinterFine")
		end
		part.Parent = parent
	end
end

function WinterShell.build(hall: Instance)
	if not Winter.enabled then
		return
	end
	for _, id in WinterKit.meshes() do
		WinterKit.imported[id] = imported(id) ~= nil
	end
	local root = Instance.new("Folder")
	root.Name = "Winter"
	for _, group in WinterHall.Groups do
		local folder = Instance.new("Folder")
		folder.Name = group
		WinterShell.place(folder, (WinterHall :: any)[group]())
		folder.Parent = root
	end
	root.Parent = hall
end

return WinterShell
