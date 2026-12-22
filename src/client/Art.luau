-- The drawn pictures of art/ui: frames, buttons, patterns and the big voxel figures.
-- Until a picture has an id in ArtIds, Art.ready says no and the caller draws a plain shape.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArtIds = require(Shared:WaitForChild("ArtIds"))
local ArtSheet = require(Shared:WaitForChild("ArtSheet"))

local Art = {}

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
	return label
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
