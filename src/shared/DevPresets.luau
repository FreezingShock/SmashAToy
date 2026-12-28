-- Ready-made progress for testing: a save as it might look on the way through the game. Pure, and used
-- only by server/Dev.luau, which writes it into a throwaway save.
local Builds = require(script.Parent.Builds)
local Economy = require(script.Parent.Economy)
local Rules = require(script.Parent.Rules)
local Tools = require(script.Parent.Tools)
local Workers = require(script.Parent.Workers)

local DevPresets = {}

-- the rarity each preset stands on; "tier1" to "tier7" work too
DevPresets.Named = { fresh = 1, early = 2, mid = 4, late = 6, max = 7 }

function DevPresets.tier(name: string): number?
	local tier = DevPresets.Named[name] or tonumber(string.match(name, "^tier(%d)$"))
	return if tier and tier >= 1 and tier <= #Economy.ToyTiers then tier else nil
end

-- Gear, weapons and workers grow evenly from the first rarity to the last. "max" has everything.
function DevPresets.build(name: string): Rules.Data?
	local tier = DevPresets.tier(name)
	if not tier then
		return nil
	end
	local data = Rules.newData()
	if name == "fresh" then
		return data
	end
	local share = (tier - 1) / (#Economy.ToyTiers - 1)
	data.starter = true
	data.sold = true -- past the first sale, so walking up to the counter does not sell by itself
	data.built = Builds.all()
	data.tier = tier
	data.clawStage = if name == "max" then #Economy.StageValue else 1
	if tier >= Economy.Cannon.needs then
		data.cannonTier, data.cannonStage, data.fuses = if name == "max" then tier else 5, if name == "max" then 3 else 1, 20
	end
	data.coins = if name == "max" then 1e9 else Economy.price(tier, 5) -- five minutes of play
	for key, upgrade in Economy.Upgrades :: any do
		(data.upgrades :: any)[key] = math.floor(#upgrade.cost * share + 0.5)
	end
	local level = math.floor(#Economy.Weapon.cost * share + 0.5)
	local owned = 1 + math.floor((#Tools.List - 1) * share + 0.5)
	for i, tool in Tools.List do
		if i <= owned then
			if tool.cost > 0 then
				data.tools[tool.id] = true
			end
			data.toolLevels[tool.id] = level
		end
	end
	-- one worker of each rarity up to this one, the best four at work
	for rarity = 1, tier do
		Workers.add(data, { kind = Workers.ByRarity[rarity][1].id, name = Workers.Names[rarity], look = rarity,
			level = math.max(1, math.floor(Workers.MaxLevel * share + 0.5)), stars = math.clamp(rarity, 1, Workers.MaxStars) })
	end
	Workers.equipBest(data)
	return data
end

return DevPresets
