-- Fetches the models that were uploaded without Studio (shared/ModelIds) into ReplicatedStorage.Assets,
-- where a model saved from Studio would be, so whoever uses one cannot tell the difference. Call it before
-- the world is built. A model that does not come in time is left out, and the built-in parts stand there.
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModelIds = require(ReplicatedStorage.Shared.ModelIds)
local Winter = require(ReplicatedStorage.Shared.Winter)

local Uploads = {}

local LONGEST = 10 -- seconds the first player may wait for all of them together

local function wanted(name: string, id: number): boolean
	return id ~= 0 and (Winter.enabled or string.sub(name, 1, 7) ~= "winter_")
end

function Uploads.load()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = "Assets"
		assets.Parent = ReplicatedStorage
	end
	local waiting, closed = 0, false
	for name, id in ModelIds do
		if not wanted(name, id) or assets:FindFirstChild(name) then
			continue
		end
		waiting += 1
		task.spawn(function()
			local ok, got = pcall(function()
				return InsertService:LoadAsset(id)
			end)
			waiting -= 1
			if not ok then
				warn(`[Models] {name} ({id}) did not load, using the built-in parts: {got}`)
			elseif closed then
				got:Destroy() -- the world stands already, and half of it must not change
			else
				-- what comes back is a wrapper round the uploaded model
				local inside = got:GetChildren()
				local model = if #inside == 1 then inside[1] else got
				model.Name = name
				model.Parent = assets
				if model ~= got then
					got:Destroy()
				end
			end
		end)
	end
	local from = os.clock()
	while waiting > 0 and os.clock() - from < LONGEST do
		task.wait()
	end
	closed = true
	if waiting > 0 then
		warn(`[Models] {waiting} uploaded models took over {LONGEST} s, using the built-in parts`)
	end
end

return Uploads
