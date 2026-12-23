-- Builds a worker: the shared R6 avatar (Shared/AvatarRig) in its kind's look (Shared/WorkerLooks).
--
--   WorkerRig.build(kind, look)   the model, unparented; PrimaryPart is its anchored HumanoidRootPart
--   WorkerRig.bare()              a body without face or clothes, for a secret
--   WorkerRig.at(floor)           where that root goes for a worker standing on `floor`, facing its look
--   WorkerRig.ready(kind, look)   whether the clothes have arrived; a dressed model has the attribute "Dressed"
--
-- Only the root is anchored: move a worker by its CFrame. Animations: client/WorkerAnim.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AvatarRig = require(Shared:WaitForChild("AvatarRig"))
local WorkerLooks = require(Shared:WaitForChild("WorkerLooks"))

local WorkerRig = {}

-- only the body, without a face or clothes: somebody who is still a secret
function WorkerRig.bare(): Model
	local model = AvatarRig.body(WorkerLooks.outfit("intern", 1))
	local face = (model:FindFirstChild("Head") :: BasePart):FindFirstChildOfClass("Decal")
	if face then
		face:Destroy()
	end
	model.Name = "Somebody"
	return model
end

function WorkerRig.build(kind: string, look: number?): Model
	local model = AvatarRig.build(WorkerLooks.outfit(kind, look))
	model.Name = kind
	return model
end

function WorkerRig.ready(kind: string, look: number?): boolean
	return AvatarRig.ready(WorkerLooks.outfit(kind, look))
end

WorkerRig.at = AvatarRig.at

return WorkerRig
