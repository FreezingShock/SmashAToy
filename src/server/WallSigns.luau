-- One big picture sign high on a wall for each place in an Arcade, so a player who cannot read much
-- still finds it from across the room. MapLayout.wallSigns says where; one on the back wall moves
-- with it as a room grows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Layout = require(Shared.MapLayout)
local PixelSign = require(script.Parent.PixelSign)

local WallSigns = {}

-- `place` says where a layout entry stands in this room, at floor height
function WallSigns.build(room: Instance, place: (spec: any) -> CFrame, accent: Color3)
	local folder = Instance.new("Folder")
	folder.Name = "WallSigns"
	folder.Parent = room
	for _, spec: any in Layout.wallSigns do
		local model = Instance.new("Model")
		model.Name = spec.id
		model.Parent = folder
		PixelSign.new(model, { name = "WallSign", at = place(spec) * CFrame.new(0, spec.y, 0), size = Vector3.new(spec.w, spec.h, 0.3),
			title = spec.title, icon = spec.icon, rim = accent })
	end
end

-- a wall moved: `shiftOf` says how far a layout entry went
function WallSigns.shift(room: Instance, shiftOf: (spec: any) -> CFrame)
	for _, spec: any in Layout.wallSigns do
		local model = (room:FindFirstChild("WallSigns") :: Instance):FindFirstChild(spec.id) :: Model
		model:PivotTo(shiftOf(spec) * model:GetPivot())
	end
end

return WallSigns
