-- A sheet of voxels that flies out of one point and closes over a screen, or over any one frame:
--   local sheet = VoxelScreen.new(parent)
--   sheet:fit(size, colors, count)     size in pixels; colors run from the top row to the bottom, so repeat one to see it more
--   sheet:set(share, x, y)             0 = nothing, 1 = all covered; (x, y) is where the voxels come from
--   sheet:fade(share)                  the plain version, for reduced motion
--   sheet:destroy()
-- The caller moves `share` up and down as it likes: it may turn round at any moment. Swap what is
-- underneath while it is 1. The frames are reused, and presses go straight through to what is below.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Warp = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Warp"))

local VoxelScreen = {}
VoxelScreen.__index = VoxelScreen

local INK = Color3.fromRGB(23, 14, 46)
-- a lit top edge and a dark lower one, in one gradient: a cube seen from the front
local BEVEL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
	ColorSequenceKeypoint.new(0.12, Color3.new(1, 1, 1)),
	ColorSequenceKeypoint.new(0.125, Color3.fromRGB(214, 214, 214)),
	ColorSequenceKeypoint.new(0.84, Color3.fromRGB(196, 196, 196)),
	ColorSequenceKeypoint.new(0.845, Color3.fromRGB(128, 128, 128)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(128, 128, 128)),
})

local function block(zIndex: number, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.Active = false
	frame.Visible = false
	frame.ZIndex = zIndex
	frame.Parent = parent
	return frame
end

function VoxelScreen.new(parent: Instance, zIndex: number?)
	local z = zIndex or 1
	local back = block(z, parent)
	back.Name = "VoxelBack"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = INK
	return setmetatable({
		parent = parent, z = z, back = back, frames = {} :: { Frame }, cells = {} :: { Warp.Cell }, size = Vector2.zero, shown = false,
	}, VoxelScreen)
end

function VoxelScreen.fit(self: any, size: Vector2, colors: { Color3 }, count: number)
	self.size = size
	self.cells = Warp.cells(size.X, size.Y, count, math.random)
	for i, cell in self.cells do
		local frame = self.frames[i]
		if not frame then
			frame = block(self.z + 1, self.parent)
			frame.Name = "Voxel"
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			local gradient = Instance.new("UIGradient")
			gradient.Color = BEVEL
			gradient.Rotation = 90
			gradient.Parent = frame
			self.frames[i] = frame
		end
		local color = colors[math.clamp(math.ceil(cell.pick * #colors), 1, #colors)] or INK
		frame.BackgroundColor3 = Color3.new(
			math.min(1, color.R * cell.shade), math.min(1, color.G * cell.shade), math.min(1, color.B * cell.shade)
		)
	end
	for i = #self.cells + 1, #self.frames do
		self.frames[i].Visible = false
	end
end

function VoxelScreen.set(self: any, share: number, x: number, y: number)
	if share <= 0 then
		self:hide()
		return
	end
	self.shown = true
	self.back.BackgroundTransparency = 0
	self.back.Visible = share >= 1
	local farthest = Warp.farthest(self.size.X, self.size.Y, x, y)
	for i, cell in self.cells do
		local frame = self.frames[i]
		local cx, cy, size, turn = Warp.cell(cell, share, x, y, farthest)
		frame.Visible = size > 0
		if size > 0 then
			frame.Position = UDim2.fromOffset(cx, cy)
			frame.Size = UDim2.fromOffset(size, size)
			frame.Rotation = turn
		end
	end
end

function VoxelScreen.fade(self: any, share: number)
	self:hide()
	self.shown = share > 0
	self.back.Visible = share > 0
	self.back.BackgroundTransparency = 1 - math.min(1, share)
end

function VoxelScreen.hide(self: any)
	if not self.shown then
		return
	end
	self.shown = false
	self.back.Visible = false
	for _, frame in self.frames do
		frame.Visible = false
	end
end

function VoxelScreen.destroy(self: any)
	self.back:Destroy()
	for _, frame in self.frames do
		frame:Destroy()
	end
	table.clear(self.frames)
	table.clear(self.cells)
end

return VoxelScreen
