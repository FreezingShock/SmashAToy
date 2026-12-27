--!strict
-- The winter meshes that have been imported (assets/models, put in ReplicatedStorage.Assets). `ready` tells
-- shared/WinterKit which there are, once for the server and once for each client, before anything is drawn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WinterKit = require(script.Parent.WinterKit)

local WinterMesh = {}

-- nil until its model has been imported
function WinterMesh.find(id: string): MeshPart?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local model = assets and assets:FindFirstChild(id)
	if not model then
		return nil
	elseif model:IsA("MeshPart") then
		return model
	end
	for _, inside in model:GetDescendants() do
		if inside:IsA("MeshPart") then
			return inside
		end
	end
	return nil
end

function WinterMesh.ready()
	for _, id in WinterKit.meshes() do
		WinterKit.imported[id] = WinterMesh.find(id) ~= nil
	end
end

-- a copy of one, bare of whatever was imported with it
function WinterMesh.copy(id: string): BasePart?
	local mesh = WinterMesh.find(id)
	if not mesh then
		return nil
	end
	local made = mesh:Clone()
	made:ClearAllChildren()
	return made
end

return WinterMesh
