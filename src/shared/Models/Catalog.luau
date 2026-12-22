-- Every in-game model in one list. To add a model: put its spec beside this file and add a row.
-- To swap a model for a mesh or a Studio build, save it as assets/models/<id>.rbxm; Rojo
-- syncs it to ReplicatedStorage.Assets and it replaces the parts version (see ModelLoader).
-- Toys are voxel data, listed separately in Shared.Toys.
local Models = script.Parent
local Machines = Models.Machines
local Claws = require(Models.ClawMachines)
local Sign = require(Models.Claws.Sign)
local Economy = require(Models.Parent.Economy)
local Rarity = require(Models.Parent.Rarity)

export type Entry = {
	id: string,
	kind: string, -- "claw", "clawstage", "clawsign", "vending" or "worker"
	name: string,
	rarity: string?,
	variant: string?, -- vending type; each rarity gets "drop" first
	parts: { any },
	required: { string }?, -- names a swapped-in asset must contain
}

local Catalog = {}

local list: { Entry } = {
	{
		id = "claw_machine",
		kind = "claw",
		name = "Claw machine",
		parts = Claws.parts("Common", 1),
		required = Claws.Required,
	},
}

table.insert(list, {
	id = "claw_sign",
	kind = "clawsign",
	name = "Claw upgrade sign",
	parts = Sign.parts({ tier = 1, stage = 1, cost = Economy.ToyTiers[1].stageCost[1], bonus = "NEXT: TOYS PAY +5%" }),
	required = { "PromptPoint" },
})

-- the same machine in each rarity and stage; the collection book counts it once
for _, rarity in Rarity.Order do
	for stage = 1, Claws.MaxStage do
		table.insert(list, {
			id = Claws.id(rarity, stage),
			kind = "clawstage",
			name = `{Claws.Names[rarity]} {string.rep("I", stage)}`,
			rarity = rarity,
			parts = Claws.parts(rarity, stage),
			required = Claws.Required,
		})
	end
end

local function vending(rarity: string, name: string, parts: { any })
	table.insert(list, {
		id = `vend_{string.lower(rarity)}_drop`,
		kind = "vending",
		name = name,
		rarity = rarity,
		variant = "drop",
		parts = parts,
	})
end

vending("Common", "Penny Pop", require(Machines.Common))
vending("Uncommon", "Sprout Stop", require(Machines.Uncommon))
vending("Rare", "Tide Tank", require(Machines.Rare))
vending("Epic", "Hex Cabinet", require(Machines.Epic))
vending("Legendary", "Golden Vault", require(Machines.Legendary))
vending("Mythic", "Dream Bloom", require(Machines.Mythic))
vending("Divine", "Sky Shrine", require(Machines.Divine))

-- hired workers (see Shared/Workers); WorkerView swings these limb groups
local bots = require(Models.worker_bots)
for _, row in { { "sweeper", "Dusty" }, { "cashier", "Penny" }, { "basher", "Bonk" }, { "stocker", "Hooks" } } do
	table.insert(list, {
		id = `worker_{row[1]}`,
		kind = "worker",
		name = row[2],
		parts = bots[row[1]],
		required = { "Joint", "ArmL", "ArmR", "LegL", "LegR" },
	})
end

Catalog.List = list

function Catalog.get(id: string): Entry?
	for _, entry in list do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

-- all vending types of one rarity, in the order they were added
function Catalog.vending(rarity: string): { Entry }
	local out = {}
	for _, entry in list do
		if entry.kind == "vending" and entry.rarity == rarity then
			table.insert(out, entry)
		end
	end
	return out
end

return Catalog
