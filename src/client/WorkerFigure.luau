-- A worker's body for screens and shows: the card pictures, the UPGRADES podium and the Worker Chute's
-- reveal. The body itself is WorkerRig's (real R6, dressed from WorkerLooks); this only poses and frames it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cast = require(Shared:WaitForChild("Cast"))

local WorkerFigure = {}

-- until WorkerRig is in the game, the old cast stands in
local STAND_INS = { "worker_collector", "worker_seller", "worker_smasher", "worker_stocker" }

function WorkerFigure.build(kind: string, look: number): Model
	local rig = script.Parent:FindFirstChild("WorkerRig")
	if rig then
		return (require(rig) :: any).build(kind, look)
	end
	return Cast.build(STAND_INS[look % #STAND_INS + 1], nil, CFrame.identity)
end

return WorkerFigure
