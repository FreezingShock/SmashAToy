--!strict
-- Overhead name tags, one behaviour for every character (workers and the ones you talk to).
-- A tag is sized in studs, so it fills the screen when the camera comes close. Shrinking the studs
-- with the distance keeps it the size it has at CLOSE. (BillboardGui.DistanceLowerLimit is
-- deprecated and did not hold it in Studio.)
local Workspace = game:GetService("Workspace")

local CLOSE = 14 -- studs from the camera: tags stop growing on screen nearer than this

local NameTags = {}

-- every tag, with its full size in studs
type Tag = { on: BasePart, width: number, height: number, scale: number }
local tags: { [BillboardGui]: Tag } = {}

local reach: { [BillboardGui]: number } = {}

-- puts a name away while something else is naming the character, and brings it back
function NameTags.cover(gui: BillboardGui, covered: boolean)
	if covered and not reach[gui] then
		reach[gui] = gui.MaxDistance
		gui.MaxDistance = 0.01 -- 0 would mean no limit
	elseif not covered and reach[gui] then
		gui.MaxDistance = reach[gui]
		reach[gui] = nil
	end
end

-- `gui` must be at its full size, in studs (UDim2.fromScale)
function NameTags.add(gui: BillboardGui, on: BasePart)
	if not tags[gui] then
		tags[gui] = { on = on, width = gui.Size.X.Scale, height = gui.Size.Y.Scale, scale = 1 }
	end
end

function NameTags.update()
	local eye = Workspace.CurrentCamera.CFrame.Position
	for gui, tag in tags do
		if not tag.on:IsDescendantOf(Workspace) then
			tags[gui] = nil
			continue
		end
		local scale = math.clamp((tag.on.Position - eye).Magnitude / CLOSE, 0.05, 1)
		if math.abs(scale - tag.scale) > 0.01 or (scale == 1 and tag.scale ~= 1) then
			tag.scale = scale
			gui.Size = UDim2.fromScale(tag.width * scale, tag.height * scale)
		end
	end
end

return NameTags
