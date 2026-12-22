-- Every in-game model in one list. To add a model: put its spec beside this file and add a row.
-- To swap a model for a mesh or a Studio build, save it as assets/models/<id>.rbxm; Rojo
-- syncs it to ReplicatedStorage.Assets and it replaces the parts version (see ModelLoader).
-- Toys are voxel data, listed separately in Shared.Toys.
local Models = script.Parent
local Machines = Models.Machines

export type Entry = {
	id: string,
	kind: string, -- "claw", "vending" or "worker"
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
		parts = require(Models.claw_machine),
		required = { "Claw", "Hub", "Cable", "Trolley", "Bridge", "Prong1", "Prong2", "Prong3", "Stick", "Button", "PromptPoint" },
	},
}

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
