-- A loose copy of a weapon, or of some of its groups, that effects can move about the world: teeth
-- let loose on a toy, a bundle in the air. Only this screen sees it.
--   local prop = Prop.new("chompers", 1.2)            or Prop.new("dynamite", 1, { stick = true }, tier)
--   prop:place(cframe, { jaw = CFrame.Angles(0.4, 0, 0) })    turns groups about their joints
--   prop:size(1.6)      grows or shrinks it; place it again after
--   prop:destroy()
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AttackPose = require(Shared:WaitForChild("AttackPose"))
local ToolModels = require(Shared:WaitForChild("Models"):WaitForChild("ToolModels"))

local Prop = {}
Prop.__index = Prop

function Prop.new(id: string, scale: number, only: { [string]: boolean }?, tier: number?): any
	local self = setmetatable({ parts = {}, specs = {}, rest = {}, groups = {}, pivots = {}, frames = {}, id = id, scale = 0 }, Prop)
	local folder = Instance.new("Folder")
	folder.Name = "Prop"
	for _, spec in ToolModels.dressed(id, tier or 0) do
		if only and not only[spec.group or "Body"] then
			continue
		end
		local color = spec[3]
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Material = (Enum.Material :: any)[spec[4]]
		if spec[5] then
			part.Shape = (Enum.PartType :: any)[spec[5]]
		end
		part.Color = Color3.fromRGB(color[1], color[2], color[3])
		part.Transparency = spec.clear or 0
		part.Parent = folder
		table.insert(self.parts, part)
		table.insert(self.specs, spec)
		table.insert(self.groups, spec.group or "Body")
	end
	self:size(scale)
	folder.Parent = Workspace
	self.folder = folder
	return self
end

function Prop.size(self, scale: number)
	if scale == self.scale then
		return
	end
	self.scale = scale
	for i, spec in self.specs do
		local size, at, rot = spec[1], spec[2], spec.rot or { 0, 0, 0 }
		self.parts[i].Size = Vector3.new(size[1], size[2], size[3]) * scale
		self.rest[i] = CFrame.new(at[1] * scale, at[2] * scale, at[3] * scale)
			* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
	end
	for name, joint in AttackPose.get(self.id).joints do
		self.pivots[name] = CFrame.new(AttackPose.vector(joint.at) * scale)
	end
end

function Prop.place(self, at: CFrame, turns: { [string]: CFrame }?)
	for i, rest in self.rest do
		local group = self.groups[i]
		local turn, pivot = turns and turns[group], self.pivots[group]
		self.frames[i] = if turn and pivot then at * pivot * turn * pivot:Inverse() * rest else at * rest
	end
	Workspace:BulkMoveTo(self.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function Prop.destroy(self)
	self.folder:Destroy()
end

return Prop
