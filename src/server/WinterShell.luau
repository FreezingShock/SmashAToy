-- The hall in winter: snow, ice and lights on what is already there. Does nothing while Winter.enabled is off.
local Shared = game:GetService("ReplicatedStorage").Shared
local Winter = require(Shared.Winter)
local WinterHall = require(Shared.WinterHall)
local WinterKit = require(Shared.WinterKit)
local WinterMesh = require(Shared.WinterMesh)

local WinterShell = {}

-- Makes parts of a WinterKit list. Nothing here is solid, casts a shadow or gets in the way of a ray.
function WinterShell.place(parent: Instance, pieces: { any }, origin: CFrame?)
	local from = origin or CFrame.identity
	for _, piece in pieces do
		local part: any
		local mesh = piece.mesh and WinterMesh.copy(piece.mesh)
		if mesh then
			part = mesh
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
		if piece.kind == "flake" then
			part:AddTag("WinterFlake")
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
	WinterMesh.ready()
	-- all that stands in the hall now, so the snow lies round it
	local things = {}
	for _, part in (hall.Parent or hall):GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.95 and part.Position.Y - part.Size.Magnitude / 2 < 4 and math.abs(part.Position.Z) < 60 and not WinterHall.isBuilding(part.Name) then
			table.insert(things, { at = part.CFrame, size = part.Size })
		end
	end
	local root = Instance.new("Folder")
	root.Name = "Winter"
	local free: ((number, number) -> number)? = nil
	local function lay(group: string)
		local folder = Instance.new("Folder")
		folder.Name = group
		local pieces = (WinterHall :: any)[group](free)
		for _, piece in pieces do
			table.insert(things, { at = piece.at, size = piece.size })
		end
		WinterShell.place(folder, pieces)
		folder.Parent = root
	end
	for _, group in WinterHall.Groups do
		if group ~= "floor" and group ~= "ice" then
			lay(group)
		end
	end
	free = WinterKit.headroom(things, WinterHall.Cell) -- icicles that hang low count too
	lay("ice")
	lay("floor")
	root.Parent = hall
end

return WinterShell
