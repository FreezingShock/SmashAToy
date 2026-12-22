-- A toy drawn on this client only, from the fewest parts that look right. The pit and the
-- reveal use it; the toy on the smash pad is the server's (server/ToyView).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Aura = require(Shared:WaitForChild("Aura"))
local ToyStyle = require(Shared:WaitForChild("ToyStyle"))
local Traits = require(Shared:WaitForChild("Traits"))
local VoxelGrid = require(Shared:WaitForChild("VoxelGrid"))

local ToyModel = {}
ToyModel.__index = ToyModel

local library: { [string]: any } = {}
local boxes: { [string]: { any } } = {}

function ToyModel.data(id: string): any
	if not library[id] then
		library[id] = require(Shared:WaitForChild("Toys"):WaitForChild(id)) :: any
	end
	return library[id]
end

-- `cframe` is the centre of the toy's floor. The toy's face looks along +Z. `aura` adds the trait's
-- glow, and "label" also its floating name.
function ToyModel.new(parent: Instance, id: string, scale: number, cframe: CFrame, trait: string?, size: string?, aura: string?)
	local toy = ToyModel.data(id)
	if not boxes[id] then
		boxes[id] = VoxelGrid.shell(VoxelGrid.new(toy), toy.palette)
	end
	local self = setmetatable({
		id = id,
		cframe = cframe,
		height = toy.grid[2] * scale,
		model = Instance.new("Model"),
		body = Instance.new("Model"), -- the voxels only, for glows
		aura = nil :: BasePart?,
		parts = {} :: { BasePart },
		offsets = {} :: { CFrame },
		looks = {} :: { { color: Color3, material: Enum.Material } },
		frames = {} :: { CFrame },
	}, ToyModel)
	self.model.Name = id
	self.body.Name = "Body"
	local info = Traits.get(trait)
	local look = info and info.look
	local turn = CFrame.Angles(0, math.pi, 0)
	for i, box in boxes[id] do
		local style = ToyStyle.of(toy, box, look)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Size = Vector3.new(box.w, box.h, box.d) * scale
		part.Color, part.Material = style.color, style.material
		part.Reflectance, part.Transparency = style.reflectance, style.transparency
		local offset = turn * CFrame.new(
			(box.x + box.w / 2 - toy.grid[1] / 2) * scale,
			(box.y + box.h / 2) * scale,
			(box.z + box.d / 2 - toy.grid[3] / 2) * scale
		)
		part.CFrame = cframe * offset
		part.Parent = self.body
		self.parts[i], self.offsets[i] = part, offset
		self.looks[i] = { color = style.color, material = style.material }
	end
	self.body.Parent = self.model
	if aura and (info or Traits.size(size)) then
		local holder = Aura.new(self.model, self.body, trait, size, aura == "label")
		local offset = CFrame.new(0, self.height / 2, 0)
		holder.Size = Vector3.new(toy.grid[1], toy.grid[2], toy.grid[3]) * scale
		holder.CFrame = cframe * offset
		table.insert(self.parts, holder)
		table.insert(self.offsets, offset)
		self.aura = holder
	end
	self.model.Parent = parent
	return self
end

function ToyModel.move(self, cframe: CFrame)
	self.cframe = cframe
	for i, offset in self.offsets do
		self.frames[i] = cframe * offset
	end
	Workspace:BulkMoveTo(self.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- one flat color for the whole toy, or its own colors again
function ToyModel.paint(self, color: Color3?)
	for i, look in self.looks do
		local part = self.parts[i]
		part.Color = color or look.color
		part.Material = if color then Enum.Material.SmoothPlastic else look.material
	end
	-- a dark toy keeps its trait secret
	for _, effect in if self.aura then self.aura:GetChildren() else {} do
		(effect :: any).Enabled = color == nil
	end
end

-- the trait's floating name, out of the way while the claw is busy
function ToyModel.label(self, on: boolean)
	local gui = self.aura and self.aura:FindFirstChild("Label")
	if gui then
		(gui :: BillboardGui).Enabled = on
	end
end

function ToyModel.destroy(self)
	self.model:Destroy()
end

return ToyModel
