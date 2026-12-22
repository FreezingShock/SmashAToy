-- A copy of the player's own claw, at any size, for scenes outside the machine. Same parts, same
-- colours: whatever stage the machine is at, it is the claw that just won the toy.
--
--   local prop = ClawProp.new(parent, rig, scale)   rig is ClawGame's
--   prop:pose(hub, angle, top)                      hub's frame, prong angle, the cable's top (world Y)
--   prop:destroy()
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local K = Config.Claw
local ClawProp = {}
ClawProp.__index = ClawProp

ClawProp.OPEN, ClawProp.SHUT = 0.36, 0.05

-- the same place, `scale` times as far out
local function grown(cframe: CFrame, scale: number): CFrame
	return CFrame.new(cframe.Position * scale) * cframe.Rotation
end

function ClawProp.new(parent: Instance, rig: any, scale: number)
	local self = setmetatable({ model = Instance.new("Model"), scale = scale, parts = {} :: { BasePart }, frames = {} :: { CFrame },
		swing = {}, prongs = {}, cable = nil :: any }, ClawProp)
	self.model.Name = "ClawProp"
	local function copy(part: any): any
		local new = part:Clone()
		new:ClearAllChildren()
		new.Anchored, new.CanCollide, new.CanTouch, new.CanQuery, new.CastShadow = true, false, false, false, false
		new.LocalTransparencyModifier = 0
		new.Size = part.Size * scale
		new.Parent = self.model
		table.insert(self.parts, new)
		return new
	end
	for _, item in rig.swing do
		copy(item.part)
		table.insert(self.swing, grown(item.offset, scale))
	end
	for _, item in rig.prongs do
		copy(item.part)
		table.insert(self.prongs, { hinge = grown(item.hinge, scale), offset = grown(item.offset, scale) })
	end
	self.cable = copy(rig.cable)
	self.model.Parent = parent
	return self
end

-- how far the hub hangs above the top of the toy it holds
function ClawProp.above(self): number
	return K.PalmBelow * self.scale
end

function ClawProp.pose(self, hub: CFrame, angle: number, top: number)
	local n = 0
	for _, offset in self.swing do
		n += 1
		self.frames[n] = hub * offset
	end
	for _, prong in self.prongs do
		n += 1
		self.frames[n] = hub * prong.hinge * CFrame.Angles(0, 0, angle) * prong.offset
	end
	local length = math.max(0.1, top - hub.Position.Y)
	self.cable.Size = Vector3.new(self.cable.Size.X, length, self.cable.Size.Z)
	self.frames[n + 1] = CFrame.new(hub.Position + Vector3.new(0, length / 2, 0))
	Workspace:BulkMoveTo(self.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function ClawProp.destroy(self)
	self.model:Destroy()
end

return ClawProp
