-- The claw machines: seven rarities, three stages each. `Claws.parts("Epic", 2)` is the full part
-- list of one machine, built the first time it is asked for.
--
-- Four things can be swapped without touching the cabinet: the joystick, the claw, the lights and
-- the title. Pass `{ stick = "mythic" }`, or `"mythic3"` for its stage 3 look; anything left out
-- is the machine's own. New ones go in the Slots modules.
local Rarity = require(script.Parent.Parent.Rarity)
local Parts = script.Parent.Claws
local Kit = require(Parts.Kit)

local Slots = {
	stick = require(Parts.Slots.Sticks),
	claw = require(Parts.Slots.Grabbers),
	lights = require(Parts.Slots.Lights),
	title = require(Parts.Slots.Titles),
}
local ORDER = { "stick", "claw", "lights", "title" }

export type Custom = { stick: string?, claw: string?, lights: string?, title: string? }

local Claws = {}

Claws.MaxStage = Kit.MaxStage
Claws.Slots = Slots
Claws.Names = {
	Common = "Toy Claw",
	Uncommon = "Sprout Claw",
	Rare = "Tide Claw",
	Epic = "Hex Claw",
	Legendary = "Dragon Claw",
	Mythic = "Dream Claw",
	Divine = "Sky Claw",
}
-- a swapped-in asset must contain these (see ModelLoader)
Claws.Required = { "Claw", "Hub", "Cable", "Trolley", "Bridge", "Prong1", "Prong2", "Prong3", "Stick", "Button", "PromptPoint" }

-- the cabinets reach further forward than back: shift one by this to stand it mid-bay
Claws.BayShift = -1.15

function Claws.id(rarity: string, stage: number): string
	return `claw_{string.lower(rarity)}_{stage}`
end

local function build(rarity: string, stage: number, custom: Custom?): { any }
	local k = Kit.new(rarity, stage)
	require(Parts.Bodies[rarity])(k, stage)
	for _, slot in ORDER do
		local id = string.lower(rarity)
		local look = stage
		local wanted = custom and (custom :: any)[slot]
		if wanted then
			local name, number = string.match(wanted, "^(%a+)(%d?)$")
			if name and Slots[slot][name] then
				id, look = name, tonumber(number) or stage
			end
		end
		-- lights and titles take their size from the machine they are on
		Slots[slot][id](k, look)
	end
	return k.parts
end

local built: { [string]: { any } } = {}

function Claws.parts(rarity: string, stage: number, custom: Custom?): { any }
	assert(table.find(Rarity.Order, rarity), "unknown rarity")
	stage = math.clamp(stage, 1, Claws.MaxStage)
	if custom and next(custom) then
		return build(rarity, stage, custom)
	end
	local id = Claws.id(rarity, stage)
	if not built[id] then
		built[id] = build(rarity, stage)
	end
	return built[id]
end

return Claws
