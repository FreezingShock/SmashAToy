-- A sheet of voxels that flies out of one point and closes over a screen, or over any one frame:
--   local sheet = VoxelScreen.new(parent)
--   sheet:fit(size, rows, paint)       size in pixels, cells from top to bottom; paint(columns, rows) returns
--                                      { r, g, b } (0 to 255) for each cell, row by row from the top left.
--                                      WarpArt.paint makes pictures; VoxelScreen.colors(list) plain bands
--   sheet:set(share, x, y)             0 = nothing, 1 = all covered; (x, y) is where the voxels come from
--   sheet:fade(share)                  the plain version, for reduced motion
--   sheet:destroy()
-- The caller moves `share` up and down as it likes: it may turn round at any moment. Swap what is
-- underneath while it is 1. The frames are reused, and presses go straight through to what is below.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Warp = require(Shared:WaitForChild("Warp"))
local WarpArt = require(Shared:WaitForChild("WarpArt"))

local VoxelScreen = {}
VoxelScreen.__index = VoxelScreen

local INK = Color3.fromRGB(23, 14, 46)
-- a lit top edge and a dark lower one, in one gradient: a cube seen from the front
local BEVEL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
	ColorSequenceKeypoint.new(0.12, Color3.new(1, 1, 1)),
	ColorSequenceKeypoint.new(0.125, Color3.fromRGB(232, 232, 232)),
	ColorSequenceKeypoint.new(0.84, Color3.fromRGB(222, 222, 222)),
	ColorSequenceKeypoint.new(0.845, Color3.fromRGB(158, 158, 158)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(158, 158, 158)),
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
		settled = {} :: { [number]: string? },
	}, VoxelScreen)
end

-- a painter for `fit`: the colors from the top row to the bottom, a little ragged where two meet
function VoxelScreen.colors(list: { Color3 }): (number, number) -> { { number } }
	return function(columns: number, rows: number)
		local cells = {}
		for row = 1, rows do
			for _ = 1, columns do
				local at = (row - 0.5) / rows + (math.random() - 0.5) * 0.22
				local color = list[math.clamp(math.ceil(at * #list), 1, #list)] or INK
				table.insert(cells, { color.R * 255, color.G * 255, color.B * 255 })
			end
		end
		return cells
	end
end

function VoxelScreen.fit(self: any, size: Vector2, wanted: number, paint: (number, number) -> { { number } })
	self.size = size
	local columns, rows
	self.cells, columns, rows = Warp.cells(size.X, size.Y, wanted, WarpArt.MinColumns, math.random)
	local colors = paint(columns, rows)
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
		local color = colors[i]
		frame.BackgroundColor3 = Color3.fromRGB(
			math.min(255, color[1] * cell.shade), math.min(255, color[2] * cell.shade), math.min(255, color[3] * cell.shade)
		)
	end
	table.clear(self.settled)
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
		-- a cell that has arrived, or not set off, is left alone: most of them, on most frames
		local rest = if size <= 0 then "away" elseif size > cell.size then "there" else nil
		if rest and self.settled[i] == rest then
			continue
		end
		self.settled[i] = rest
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
	table.clear(self.settled)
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
