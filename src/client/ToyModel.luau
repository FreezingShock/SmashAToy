-- A toy drawn on this client only, from the fewest parts that look right. The pit and the
-- reveal use it; the toy on the smash pad is the server's (server/ToyView).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ToyStyle = require(Shared:WaitForChild("ToyStyle"))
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

-- `cframe` is the centre of the toy's floor. The toy's face looks along +Z.
function ToyModel.new(parent: Instance, id: string, scale: number, cframe: CFrame)
	local toy = ToyModel.data(id)
	if not boxes[id] then
		boxes[id] = VoxelGrid.shell(VoxelGrid.new(toy), toy.palette)
	end
	local self = setmetatable({
		id = id,
		cframe = cframe,
		height = toy.grid[2] * scale,
		model = Instance.new("Model"),
		parts = {} :: { BasePart },
		offsets = {} :: { CFrame },
		looks = {} :: { { color: Color3, material: Enum.Material } },
		frames = {} :: { CFrame },
	}, ToyModel)
	self.model.Name = id
	local turn = CFrame.Angles(0, math.pi, 0)
	for i, box in boxes[id] do
		local color, material, kind = ToyStyle.of(toy, box.p)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Size = Vector3.new(box.w, box.h, box.d) * scale
		part.Color = color
		part.Material = material
		part.Transparency = if kind == "Glass" then 0.35 else 0
		local offset = turn * CFrame.new(
			(box.x + box.w / 2 - toy.grid[1] / 2) * scale,
			(box.y + box.h / 2) * scale,
			(box.z + box.d / 2 - toy.grid[3] / 2) * scale
		)
		part.CFrame = cframe * offset
		part.Parent = self.model
		self.parts[i], self.offsets[i] = part, offset
		self.looks[i] = { color = color, material = material }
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
	for i, part in self.parts do
		part.Color = color or self.looks[i].color
		part.Material = if color then Enum.Material.SmoothPlastic else self.looks[i].material
	end
end

function ToyModel.destroy(self)
	self.model:Destroy()
end

return ToyModel
