-- What each bag of shared/Bags looks like: one file for each in Packs, built with BagKit. The same model
-- is worn on a back (server BagView), hung in the shops and shown in the menus, always with its bar.
--   BagModels.raw(id)         every piece as if the bag were full, and where its bar is
--   BagModels.get(id, share, cubes)  the pieces to draw when it is `share` full, for things that stand still. `cubes` is for
--                             the podiums, which are drawn in cubes: the fill is thick enough not to get lost in them
local BagKit = require(script.Parent.BagKit)
local BagPose = require(script.Parent.BagPose)

local BagModels = {}
local made: { [string]: { list: { any }, bar: any } } = {}

-- never change what this returns
function BagModels.raw(id: string): ({ any }, any)
	if not made[id] then
		local builder = BagKit.new();
		(require(script.Parent.Packs[id]) :: any)(builder)
		local list, bar = builder.done()
		made[id] = { list = list, bar = bar }
	end
	return made[id].list, made[id].bar
end

function BagModels.get(id: string, share: number?, cubes: boolean?): { any }
	local list, bar = BagModels.raw(id)
	local out = {}
	for _, spec in list do
		local size = BagPose.size(spec, bar, share or BagPose.Shown)
		if spec.part == "pane" or size[1] <= 0 then
			continue
		end
		local _, at = BagPose.filled(spec, bar, share or BagPose.Shown)
		local new = table.clone(spec)
		new[1], new[2] = size, at
		if cubes and spec.part == "fill" and spec[5] ~= "Cylinder" then
			new[1], new[2] = { size[1], size[2], 0.6 }, { at[1], at[2], at[3] - 0.2 }
		elseif cubes and spec.part == "fill" then
			new[1], new[2] = { 0.6, size[2], size[3] }, { at[1], at[2], at[3] - 0.2 }
		end
		table.insert(out, new)
	end
	return out
end

return BagModels
