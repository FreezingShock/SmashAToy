-- DataStore wrapper. A failed load is never overwritten by a fresh save.
local DataStoreService = game:GetService("DataStoreService")

local KEY_PREFIX = "player_"

local Save = {}
local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("SmashAToy_v1")
	end)
	if ok then
		store = result
	else
		warn("[Save] data stores are unavailable, progress will not persist:", result)
	end
end

-- returns (ok, saved table or nil)
function Save.load(userId: number): (boolean, any)
	if not store then
		return false, nil
	end
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return (store :: DataStore):GetAsync(KEY_PREFIX .. userId)
		end)
		if ok then
			return true, result
		end
		warn("[Save] load failed:", result)
		task.wait(attempt)
	end
	return false, nil
end

function Save.store(userId: number, data: any): boolean
	if not store then
		return false
	end
	local ok, err = pcall(function()
		(store :: DataStore):SetAsync(KEY_PREFIX .. userId, data)
	end)
	if not ok then
		warn("[Save] save failed:", err)
	end
	return ok
end

return Save
