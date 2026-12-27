-- The uploaded picture of an icon, for screens (client) and signs (server).
local IconIds = require(script.Parent:WaitForChild("IconIds"))
local IconSheet = require(script.Parent:WaitForChild("IconSheet"))

local IconPicture = {}

-- false while the icon's sheet has no id yet
function IconPicture.ready(name: string): boolean
	local cell = IconSheet.Icons[name]
	return cell ~= nil and (IconIds[cell[1]] or 0) ~= 0
end

-- the caller sets Size and Parent; nil when not ready
function IconPicture.new(name: string): ImageLabel?
	if not IconPicture.ready(name) then
		return nil
	end
	local cell = IconSheet.Icons[name]
	local label = Instance.new("ImageLabel")
	label.Name = "Icon_" .. name
	label.BackgroundTransparency = 1
	label.Image = "rbxassetid://" .. IconIds[cell[1]]
	label.ImageRectSize = Vector2.new(IconSheet.Cell, IconSheet.Cell)
	label.ImageRectOffset = Vector2.new(cell[2] * IconSheet.Cell, cell[3] * IconSheet.Cell)
	return label
end

return IconPicture
