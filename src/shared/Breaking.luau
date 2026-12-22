--!strict
-- Breaking power: how much breaking a toy takes before only its Core is left. The higher the number,
-- the harder the toy. This is the only place it is worked out; hits, workers and screens all ask here.
--
--   rarity    Economy.ToyTiers[tier].health, the base (each step up is about three times tougher)
--   type      what the toy is built from: its voxels averaged over Economy.Materials
--   trait     Economy.Traits[id].health
--   size      Economy.Sizes[id].health
--
-- A hit takes hammer damage x tool power off it, so a weak tool is slower but never useless.
-- Pure: no Instances.
local Economy = require(script.Parent.Economy)

local Breaking = {}

-- kept per toy table: its blocks never change
local made: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any

-- how hard this toy's mix of materials is, 1 = all plastic. The Core (Gem) is not smashed, so it is left out.
function Breaking.material(toy: any): number
	local known = made[toy]
	if known then
		return known
	end
	local sum, count = 0, 0
	for _, block in toy.blocks do
		local kind = toy.palette[block[7]].kind
		if kind ~= "Gem" then
			local voxels = block[4] * block[5] * block[6]
			sum += voxels * ((Economy.Materials :: any)[kind] or 1)
			count += voxels
		end
	end
	local hardness = if count > 0 then sum / count else 1
	made[toy] = hardness
	return hardness
end

-- `tier` is the rarity's number (Config.Rarity). Unknown or nil trait and size ids count as plain.
function Breaking.power(toy: any, tier: number, trait: string?, size: string?): number
	local traitInfo = trait and (Economy.Traits :: any)[trait]
	local sizeInfo = size and (Economy.Sizes :: any)[size]
	local power = Economy.ToyTiers[tier].health * Breaking.material(toy)
		* (if traitInfo then traitInfo.health else 1) * (if sizeInfo then sizeInfo.health else 1)
	return math.floor(power + 0.5)
end

return Breaking
