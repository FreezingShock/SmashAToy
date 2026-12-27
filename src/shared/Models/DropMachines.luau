-- The Toy Drop machines: seven rarities, three stages each. `Drops.parts("Epic", 2)` is the full part
-- list of one machine, built the first time it is asked for. Cabinet holds what they share and the
-- places the game counts on; Looks holds what each rarity adds.
local Rarity = require(script.Parent.Parent.Rarity)
local Parts = script.Parent.Drops
local Kit = require(script.Parent.Claws.Kit)
local Cabinet = require(Parts.Cabinet)
local Looks = require(Parts.Looks)

local Drops = {}

Drops.MaxStage = Kit.MaxStage
Drops.Names = {
	Common = "Toy Drop",
	Uncommon = "Sprout Drop",
	Rare = "Tide Drop",
	Epic = "Hex Drop",
	Legendary = "Dragon Drop",
	Mythic = "Dream Drop",
	Divine = "Sky Drop",
}
-- a swapped-in asset must contain these (see ModelLoader)
Drops.Required = { "Peg_1_2", "Peg_8_11", "Door1L", "Door7R", "Card1", "Card7", "ChuteTop", "Button", "PromptPoint" }

-- how far behind the middle of its bay the model's origin stands
Drops.BayShift = -0.4

function Drops.id(rarity: string, stage: number): string
	return `drop_{string.lower(rarity)}_{stage}`
end

local built: { [string]: { any } } = {}

function Drops.parts(rarity: string, stage: number): { any }
	assert(table.find(Rarity.Order, rarity), "unknown rarity")
	stage = math.clamp(stage, 1, Drops.MaxStage)
	local id = Drops.id(rarity, stage)
	if not built[id] then
		local k = Kit.new(rarity, stage, true)
		Cabinet.draw(k, Looks[rarity])
		built[id] = k.parts
	end
	return built[id]
end

return Drops
