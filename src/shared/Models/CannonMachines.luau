-- The Toy Cannon machines: Legendary, Mythic and Divine, three stages each. `Cannons.parts("Mythic", 2)` is the full part list of one machine,
-- built the first time it is asked for. Booth holds what they share and the places the game counts on;
-- Looks holds what each rarity adds.
local Kit = require(script.Parent.Claws.Kit)
local Parts = script.Parent.Cannons
local Booth = require(Parts.Booth)
local Looks = require(Parts.Looks)

local Cannons = {}

Cannons.MaxStage = Kit.MaxStage
Cannons.Order = { "Legendary", "Mythic", "Divine" }
Cannons.Names = { Legendary = "Dragon Cannon", Mythic = "Dream Cannon", Divine = "Sky Cannon" }
-- a swapped-in asset must contain these (see ModelLoader)
Cannons.Required = { "Barrel", "Bumper", "Ring", "DoorL", "DoorR", "PromptPoint" }

function Cannons.id(rarity: string, stage: number): string
	return `cannon_{string.lower(rarity)}_{stage}`
end

local built: { [string]: { any } } = {}

function Cannons.parts(rarity: string, stage: number): { any }
	local id = Cannons.id(rarity, stage)
	if not built[id] then
		assert(table.find(Cannons.Order, rarity), "no cannon of this rarity")
		local k = Kit.new(rarity, math.clamp(stage, 1, Cannons.MaxStage), true)
		Booth.draw(k, Looks[rarity])
		built[id] = k.parts
	end
	return built[id]
end

return Cannons
