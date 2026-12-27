-- Saves at every stage go into a real data store of the test experience and come back the same.
-- This is what a stand-in cannot tell: Roblox refuses mixed tables, gaps in lists, NaN and bad text.

-- the first difference between two values, nil when they are the same
local function differs(a: any, b: any, path: string): string?
	if type(a) ~= "table" or type(b) ~= "table" then
		return if a == b then nil else `{path}: {tostring(a)} became {tostring(b)}`
	end
	for key, value in a do
		local found = differs(value, b[key], `{path}.{tostring(key)}`)
		if found then
			return found
		end
	end
	for key in b do
		if a[key] == nil then
			return `{path}.{tostring(key)}: appeared`
		end
	end
	return nil
end

return function(t)
	local shared = game:GetService("ReplicatedStorage").Shared
	local DevPresets = require(shared.DevPresets)
	local Economy = require(shared.Economy)
	local Rules = require(shared.Rules)
	local Http = game:GetService("HttpService")
	local store = game:GetService("DataStoreService"):GetDataStore("SmashAToy_EngineTest")

	for _, name in { "fresh", "early", "mid", "late", "max" } do
		local data = DevPresets.build(name)
		if not t.check(data, `no preset "{name}"`) then
			continue
		end
		local ok, problem = pcall(function()
			local size = #Http:JSONEncode(data)
			t.check(size < 4000000, `{name}: {size} bytes is over the data store's limit`)
			store:SetAsync(name, data)
			local back = store:GetAsync(name)
			local difference = differs(data, back, name)
			t.check(not difference, `changed in the store: {difference}`)
			t.check(Rules.load(back, Economy), `{name}: the save no longer loads`)
			t.note(`{name}: {size} bytes`)
		end)
		t.check(ok, `{name}: {problem}`)
	end
end
