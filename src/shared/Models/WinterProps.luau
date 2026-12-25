-- Every winter prop, from one recipe drawn two ways: `list(false)` is what the game stands, few enough
-- parts for a phone; `list(true)` is the detailed one that tools/winter/bake.py turns into meshes.
local Props = script.Parent.Props

local WinterProps = {}

function WinterProps.list(fine: boolean): { { id: string, name: string, parts: { any } } }
	local out = {}
	local function add(id: string, name: string, parts: { any })
		table.insert(out, { id = id, name = name, parts = parts })
	end
	for _, name in { "WinterTree", "WinterPlants", "WinterSets", "WinterWalls" } do
		local module = Props:FindFirstChild(name)
		if module then
			(require(module) :: any).props(add, fine)
		end
	end
	return out
end

return WinterProps
