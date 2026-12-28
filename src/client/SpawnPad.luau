-- Brings the hall's spawn pad to life (server/SpawnPad builds it): the rim and burst change
-- colour, the dashes, cubes and sparks move. Only while the camera is near. "Reduce flashing"
-- holds the colours still.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Pad = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SpawnPad"))
local Settings = require(script.Parent.Settings)

local SpawnPad = {}

local NEAR = 130 -- studs from the camera
local PAINT = 1 / 20 -- often enough for the running light

type Live = {
	heart: BasePart,
	moving: { { part: BasePart, spec: Pad.Part } },
	painted: { { part: BasePart, spec: Pad.Part } },
}

local pads: { [Instance]: Live } = {}
local painted = 0

local function add(model: Instance)
	local heart = model:FindFirstChild("Heart") :: BasePart?
	if not heart then
		return
	end
	local specs: { [string]: Pad.Part } = {}
	for _, spec in Pad.parts() do
		specs[spec.role .. spec.index] = spec
	end
	local live: Live = { heart = heart, moving = {}, painted = {} }
	for _, part in model:GetChildren() do
		local spec = specs[part.Name .. tostring(part:GetAttribute("Index"))]
		if spec then
			local one = { part = part :: BasePart, spec = spec }
			if Pad.Moving[spec.role] then
				table.insert(live.moving, one)
			elseif spec.role == "rim" or spec.role == "burst" then
				table.insert(live.painted, one)
			end
		end
	end
	pads[model] = live
end

function SpawnPad.init()
	CollectionService:GetInstanceAddedSignal("SpawnPad"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("SpawnPad"):Connect(function(model)
		pads[model] = nil
	end)
	for _, model in CollectionService:GetTagged("SpawnPad") do
		add(model)
	end
end

function SpawnPad.update(now: number)
	local camera = Workspace.CurrentCamera
	local repaint = now - painted >= PAINT
	if repaint then
		painted = now
	end
	for _, live in pads do
		local middle = live.heart.Position - Vector3.new(0, 0.2, 0)
		if (camera.CFrame.Position - middle).Magnitude > NEAR then
			continue
		end
		local parts, frames = {}, {}
		for _, one in live.moving do
			local at, size, clear = Pad.pose(one.spec.role, one.spec.index, now)
			table.insert(parts, one.part)
			table.insert(frames, at + middle)
			if one.spec.role == "spark" then
				one.part.Size = one.spec.size * size
				one.part.Transparency = clear
			end
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		if repaint then
			local calm = Settings.on("calm")
			for _, one in live.painted do
				one.part.Color = Pad.paint(one.spec, now, calm)
			end
		end
	end
end

return SpawnPad
