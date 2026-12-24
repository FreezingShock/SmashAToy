-- Draws a charm: flat for the screen, or as voxels in the world. Both come straight from the pictures in
-- shared/Charms.luau, so there is nothing to upload and nothing to wait for.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charms = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Charms"))

local CharmArt = {}

local UNFOUND = Color3.fromRGB(62, 54, 100) -- the shape of one still to find, in the BOOK
local UNFOUND_SHELF = Color3.fromRGB(136, 124, 190) -- and in the cabinet, where the room's light leaves little of it

local function colorOf(box: Charms.Box): Color3
	return Color3.fromRGB(box.color[1], box.color[2], box.color[3])
end

-- A picture about `size` pixels across, in whole pixels a cell so no gaps show. `unfound` is only its shape.
function CharmArt.picture(parent: Instance, id: string, size: number, unfound: boolean?): Frame
	local cell = math.max(1, math.floor(size / Charms.GRID))
	local root = Instance.new("Frame")
	root.Name = "Charm_" .. id
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(cell * Charms.GRID, cell * Charms.GRID)
	-- a darker copy below and to the right gives it an edge, like the voxels it is made of
	local deep = math.max(1, math.floor(cell * 0.4))
	for layer = 0, 1 do
		for _, box in Charms.boxes(id, unfound or layer == 0) do
			local piece = Instance.new("Frame")
			piece.BorderSizePixel = 0
			piece.BackgroundColor3 = if layer == 0 then (if unfound then UNFOUND:Lerp(Color3.new(), 0.45) else Color3.fromRGB(16, 14, 30)) elseif unfound then UNFOUND else colorOf(box)
			piece.Position = UDim2.fromOffset(box.x * cell + (1 - layer) * deep, box.y * cell + (1 - layer) * deep)
			piece.Size = UDim2.fromOffset(box.w * cell, box.h * cell)
			piece.ZIndex = layer + 1
			piece.Parent = root
		end
	end
	root.Parent = parent
	return root
end

export type Voxels = { model: Model, parts: { BasePart }, at: { Vector3 }, size: { Vector3 } }

-- The charm in blocks, `cell` studs a voxel and two deep, standing on `frame` and facing its +Z.
function CharmArt.voxels(parent: Instance, id: string, cell: number, frame: CFrame, unfound: boolean?): Voxels
	local model = Instance.new("Model")
	model.Name = "Charm_" .. id
	local out: Voxels = { model = model, parts = {}, at = {}, size = {} }
	-- stands on its lowest voxel, whatever room its picture leaves below
	local low = 0
	for _, box in Charms.boxes(id, unfound) do
		low = math.max(low, box.y + box.h)
	end
	for i, box in Charms.boxes(id, unfound) do
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
		part.Color = if unfound then UNFOUND_SHELF else colorOf(box)
		part.Material = if box.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		out.parts[i] = part
		out.at[i] = Vector3.new(box.x + box.w / 2 - Charms.GRID / 2, low - box.y - box.h / 2, 0)
		out.size[i] = Vector3.new(box.w, box.h, 2)
		part.Size, part.CFrame = out.size[i] * cell, frame * CFrame.new(out.at[i] * cell)
		part.Parent = model
	end
	model.Parent = parent
	return out
end

-- moves one that stands in the world, at a new size
function CharmArt.move(charm: Voxels, cell: number, frame: CFrame)
	for i, part in charm.parts do
		part.Size, part.CFrame = charm.size[i] * cell, frame * CFrame.new(charm.at[i] * cell)
	end
end

return CharmArt
