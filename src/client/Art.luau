-- The drawn pictures of art/ui: frames, buttons, patterns and the big voxel figures.
-- Until a picture has an id in ArtIds, Art.ready says no and the caller draws a plain shape.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArtIds = require(Shared:WaitForChild("ArtIds"))
local ArtSheet = require(Shared:WaitForChild("ArtSheet"))

local Preload = require(script.Parent.Preload)

local Art = {}

-- Frames whose words or buttons would float on nothing while the picture loads: a flat plate stands
-- in, in the given color or the picture's own tint. The others have a solid box behind them already.
local FLAT: { [string]: Color3 | string } = {
	tag = "tint", badges = "tint", shelf = "tint", ribbon = Color3.fromRGB(27, 18, 56), dock = Color3.fromRGB(36, 27, 74),
}

local function plate(name: string, label: ImageLabel)
	local flat = FLAT[name]
	Preload.cover(label, function()
		local box = Instance.new("Frame")
		box.Name = "Plate"
		box.BorderSizePixel = 0
		box.Position = UDim2.fromOffset(4, 4)
		box.Size = UDim2.new(1, -8, 1, -8)
		if flat == "tint" then
			box.BackgroundColor3 = label.ImageColor3 or Color3.new(1, 1, 1)
			label:GetPropertyChangedSignal("ImageColor3"):Connect(function()
				box.BackgroundColor3 = label.ImageColor3
			end)
		else
			box.BackgroundColor3 = flat :: Color3
		end
		box.Parent = label
		return box
	end)
end

function Art.ready(name: string): boolean
	return (ArtIds[name] or 0) ~= 0
end

-- width divided by height
function Art.aspect(name: string): number
	local size = ArtSheet[name].size
	return size[1] / size[2]
end

-- A picture that fits its size, or a frame that stretches from its middle when it has slices.
-- `props` are ImageLabel properties; ImageColor3 tints the grey ones. `scale` shrinks a frame's corners.
function Art.new(name: string, props: { [string]: any }, scale: number?): ImageLabel
	local info = ArtSheet[name]
	local label = Instance.new("ImageLabel")
	label.Name = "Art_" .. name
	label.BackgroundTransparency = 1
	label.Image = "rbxassetid://" .. ArtIds[name]
	label.ScaleType = Enum.ScaleType.Fit
	if info.slice then
		label.ScaleType = Enum.ScaleType.Slice
		label.SliceCenter = Rect.new(info.slice[1], info.slice[2], info.slice[3], info.slice[4])
		label.SliceScale = (scale or 1) / info.density
	end
	for key, value in props do
		if key ~= "Parent" then
			(label :: any)[key] = value
		end
	end
	label.Parent = props.Parent
	if FLAT[name] then
		plate(name, label)
	end
	return label
end

-- one badge of a badge sheet (art/ui/badges.py)
function Art.badge(sheet: string, shape: string, props: { [string]: any }): ImageLabel
	local label = Art.new(sheet, props)
	Art.setBadge(label, sheet, shape)
	return label
end

function Art.setBadge(label: ImageLabel, sheet: string, shape: string)
	local info = ArtSheet[sheet]
	local at = info.cells[shape]
	label.ImageRectOffset = Vector2.new(at[1], at[2])
	label.ImageRectSize = Vector2.new(info.cell, info.cell)
end

-- a picture that repeats
function Art.tile(name: string, props: { [string]: any }): ImageLabel
	local info = ArtSheet[name]
	local label = Art.new(name, props)
	label.ScaleType = Enum.ScaleType.Tile
	label.TileSize = UDim2.fromOffset(info.size[1] / info.density, info.size[2] / info.density)
	return label
end

return Art
