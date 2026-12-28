-- Takes what stands in front of a camera out of the picture for a while, on this screen only: the parts
-- turn see-through and their signs off, and `restore` puts every one back as it was.
local Declutter = {}

export type Set = {
	hide: (part: BasePart) -> (),
	has: (thing: Instance) -> boolean,
	restore: () -> (),
}

function Declutter.new(): Set
	local hidden: { [Instance]: boolean } = {} -- what was hidden, and whether a sign was on
	return {
		hide = function(part: BasePart)
			if hidden[part] ~= nil then
				return
			end
			part.LocalTransparencyModifier = 1
			hidden[part] = true
			for _, child in part:GetChildren() do
				if (child:IsA("SurfaceGui") or child:IsA("BillboardGui")) and hidden[child] == nil then
					hidden[child] = child.Enabled
					child.Enabled = false
				end
			end
		end,
		has = function(thing: Instance): boolean
			return hidden[thing] ~= nil
		end,
		restore = function()
			for thing, was in hidden do
				if thing:IsA("BasePart") then
					thing.LocalTransparencyModifier = 0
				else
					(thing :: any).Enabled = was
				end
			end
			table.clear(hidden)
		end,
	}
end

return Declutter
