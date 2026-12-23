-- Hides the ceilings from whoever's camera is above them, so zooming out looks into the
-- building. Indoors they are solid. The parts are tagged "Roof" by server/Ceiling.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapLayout"))

local Roofs = {}

local CUT = Layout.wall.height - 2 -- just under the lowest beams
local AWAY = 3000 -- studs from the middle of the map: past this the camera is in another place, like the space room
local above = false

local function apply(part: Instance)
	if part:IsA("BasePart") then
		part.LocalTransparencyModifier = if above then 1 else 0
	end
end

function Roofs.init()
	-- ceilings arrive later too: streaming, and rooms that grow
	CollectionService:GetInstanceAddedSignal("Roof"):Connect(apply)
end

function Roofs.update()
	local eye = Workspace.CurrentCamera.CFrame.Position
	if eye.Magnitude > AWAY then
		return -- no ceiling is in view, and changing all of them costs the frame the camera comes back in
	end
	local now = eye.Y > CUT
	if now ~= above then
		above = now
		for _, part in CollectionService:GetTagged("Roof") do
			apply(part)
		end
	end
end

return Roofs
