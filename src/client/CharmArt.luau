-- Draws a charm: turned to the front in a small view for the screen, or as voxels in the world. Both come
-- from the shapes in shared/CharmModels.json, so there is nothing to upload and nothing to wait for.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charms = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Charms"))

local Preload = require(script.Parent.Preload)

local CharmArt = {}

local UNFOUND = Color3.fromRGB(136, 124, 190) -- the shape of one still to find: the room's light leaves little of it
CharmArt.DARK = Color3.fromRGB(92, 84, 134) -- what dims a picture of one, as the BOOK does its toys

local function block(box: Charms.Box, unfound: boolean?): Part
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Color = if unfound then UNFOUND else Color3.fromRGB(box.color[1], box.color[2], box.color[3])
	part.Material = if box.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	return part
end

local templates: { [string]: Model } = {}

-- the charm's blocks centred on the origin, front towards -Z, one stud a voxel: made once and kept
function CharmArt.template(id: string): Model
	if not templates[id] then
		local model = Instance.new("Model")
		for _, box in Charms.boxes(id) do
			local part = block(box)
			part.Size = Vector3.new(box.w, box.h, box.d)
			part.CFrame = CFrame.new(box.x + box.w / 2 - Charms.WIDTH / 2, box.y + box.h / 2 - Charms.HEIGHT / 2, box.z + box.d / 2 - Charms.DEPTH / 2)
			part.Parent = model
		end
		templates[id] = model
	end
	return templates[id]
end

-- Returns a function that drops the blocks made from now on; they are made again when next needed
function CharmArt.hold(): () -> ()
	local had = table.clone(templates)
	return function()
		for id in templates do
			if not had[id] then
				templates[id] = nil
			end
		end
	end
end

-- makes every charm's blocks ahead of time, in the background
function CharmArt.warm()
	for _, row in Charms.Rows do
		for _, charm in row.charms do
			Preload.model("charm " .. charm.id, function()
				CharmArt.template(charm.id)
			end)
		end
	end
end

-- A picture `size` pixels across. `unfound` dims it to a dark shape.
function CharmArt.picture(parent: Instance, id: string, size: number, unfound: boolean?): ViewportFrame
	local frame = Instance.new("ViewportFrame")
	frame.Name = "Charm_" .. id
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(size, size)
	frame.Ambient = Color3.fromRGB(165, 165, 180)
	frame.LightColor = Color3.fromRGB(255, 250, 240)
	frame.LightDirection = Vector3.new(-0.3, -1, 0.6)
	frame.ImageColor3 = if unfound then CharmArt.DARK else Color3.new(1, 1, 1)
	CharmArt.template(id):Clone().Parent = frame
	local camera = Instance.new("Camera")
	camera.FieldOfView = 20
	camera.CFrame = CFrame.lookAt(Vector3.new(0.4, 0.3, -1).Unit * 57, Vector3.zero)
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent
	return frame
end

export type Voxels = { model: Model, parts: { BasePart }, at: { Vector3 }, size: { Vector3 } }

-- The charm in blocks, `cell` studs a voxel, standing on `frame` and facing its +Z.
function CharmArt.voxels(parent: Instance, id: string, cell: number, frame: CFrame, unfound: boolean?): Voxels
	local model = Instance.new("Model")
	model.Name = "Charm_" .. id
	local out: Voxels = { model = model, parts = {}, at = {}, size = {} }
	for i, box in Charms.boxes(id, unfound) do
		local part = block(box, unfound)
		out.parts[i] = part
		-- the shapes face -Z, so they are turned round
		out.at[i] = Vector3.new(Charms.WIDTH / 2 - box.x - box.w / 2, box.y + box.h / 2, Charms.DEPTH / 2 - box.z - box.d / 2)
		out.size[i] = Vector3.new(box.w, box.h, box.d)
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
