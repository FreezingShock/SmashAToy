-- A worker's body for screens and shows: the card pictures, the UPGRADES podium and the Worker Chute's
-- reveal. The body itself is WorkerRig's (real R6, dressed from WorkerLooks); this only poses and frames it.
local WorkerRig = require(script.Parent.WorkerRig)

local WorkerFigure = {}

function WorkerFigure.build(kind: string, look: number): Model
	return WorkerRig.build(kind, look)
end

return WorkerFigure
