-- Stands the Keepers in their shelf (server/KeeperShelf), only near it: the ones on offer and at home
-- as they are, and the one that is out on the pad as a hologram.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Keepers = require(Shared:WaitForChild("Keepers"))

local Pace = require(script.Parent.Pace)
local ToyModel = require(script.Parent.ToyModel)
local Unbuilt = require(script.Parent.Unbuilt)

local KeeperShelf = {}

local TAG = "KeeperShelf"
local SCALE = 0.235 -- studs a voxel
local NEAR, NEAR_SLOW, SLACK = 75, 40, 15 -- studs from the camera, and how much further before they go
local SCAN = 0.3
local HOLOGRAM = Color3.fromRGB(60, 200, 190)

type Bay = { look: string, at: CFrame, toy: any }
local shown: { [Instance]: { Bay } } = {}

local function clear(shelf: Instance)
	for _, bay in shown[shelf] or {} do
		bay.toy.model:Destroy()
	end
	shown[shelf] = nil
end

local function stand(shelf: Instance, id: string, at: CFrame, look: string): Bay
	local toy = ToyModel.new(shelf, id, SCALE, at, nil, nil, nil, nil, true)
	if look == "out" then
		for _, part in toy.parts do
			part.Color, part.Material, part.Transparency = HOLOGRAM, Enum.Material.Neon, 0.72
		end
	end
	return { look = look, at = at, toy = toy }
end

-- one toy a scan, so walking up never stalls a frame
local function scan()
	local eye = Workspace.CurrentCamera.CFrame.Position
	local range = if Pace.light() then NEAR_SLOW else NEAR
	for _, shelf in CollectionService:GetTagged(TAG) do
		local first, looks = shelf:GetAttribute("At1") :: CFrame?, shelf:GetAttribute("Look") :: string?
		if not first or not looks then
			continue -- still arriving
		end
		local distance = (first.Position - eye).Magnitude
		if distance > range + SLACK or not Unbuilt.stands(Unbuilt.plotOf(shelf), "keepers") then
			clear(shelf)
			continue
		elseif distance > range and not shown[shelf] then
			continue
		end
		shown[shelf] = shown[shelf] or {}
		for i, look in string.split(looks, ",") do
			local bay, at = shown[shelf][i], shelf:GetAttribute("At" .. i) :: CFrame?
			if at and Keepers.List[i] and not (bay and bay.look == look and bay.at == at) then
				if bay then
					bay.toy.model:Destroy()
				end
				shown[shelf][i] = stand(shelf, Keepers.List[i].id, at, look)
				return
			end
		end
	end
end

function KeeperShelf.init()
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(clear)
	local since = 0
	RunService.Heartbeat:Connect(function(dt: number)
		since += dt
		if since >= SCAN then
			since = 0
			scan()
		end
	end)
end

return KeeperShelf
