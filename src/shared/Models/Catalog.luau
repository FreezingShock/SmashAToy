-- Every in-game model in one list. To add a model: put its spec beside this file and add a row.
-- To swap a model for a mesh or a Studio build, save it as assets/models/<id>.rbxm; Rojo
-- syncs it to ReplicatedStorage.Assets and it replaces the parts version (see ModelLoader).
-- Toys are voxel data, listed separately in Shared.Toys.
local Models = script.Parent
local Machines = Models.Machines
local Claws = require(Models.ClawMachines)
local Props = require(Models.PropList)
local Sign = require(Models.Claws.Sign)
local Drops = require(Models.DropMachines)
local DropSign = require(Models.Drops.Sign)
local Cannons = require(Models.CannonMachines)
local CannonSign = require(Models.Cannons.Sign)
local WorkerChute = require(Models.WorkerChute)
local Economy = require(Models.Parent.Economy)
local Rarity = require(Models.Parent.Rarity)

export type Entry = {
	id: string,
	kind: string, -- "claw", "clawstage", "clawsign", "drop", "dropstage", "dropsign", "cannon", "cannonstage", "cannonsign", "workerchute", "vending" or "prop" (decoration, see Props)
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
	parts = Sign.parts({ tier = 1, stage = 1, cost = Economy.ToyTiers[1].stageCost[1] }),
	required = { "PromptPoint" },
})

table.insert(list, {
	id = "worker_chute",
	kind = "workerchute",
	name = "Worker Chute",
	parts = WorkerChute.parts(),
	required = WorkerChute.Required,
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

-- the Toy Cannon: covered until it is built, then three rarities
table.insert(list, { id = "cannon_machine", kind = "cannon", name = "Toy Cannon", parts = Cannons.parts(Cannons.Covered, 0), required = { "PromptPoint" } })
table.insert(list, {
	id = "cannon_sign",
	kind = "cannonsign",
	name = "Cannon upgrade board",
	parts = CannonSign.parts({ tier = 0, stage = 0, claw = 1 }),
	required = { "PromptPoint" },
})
for _, rarity in Cannons.Order do
	for stage = 1, Cannons.MaxStage do
		table.insert(list, {
			id = Cannons.id(rarity, stage),
			kind = "cannonstage",
			name = `{Cannons.Names[rarity]} {string.rep("I", stage)}`,
			rarity = rarity,
			parts = Cannons.parts(rarity, stage),
			required = Cannons.Required,
		})
	end
end

-- Toy Drop, the peg board machine, the same way
table.insert(list, { id = "drop_machine", kind = "drop", name = "Toy Drop", parts = Drops.parts("Common", 1), required = Drops.Required })
table.insert(list, {
	id = "drop_sign",
	kind = "dropsign",
	name = "Drop upgrade board",
	parts = DropSign.parts({ tier = 1, stage = 1, claw = 1 }),
	required = { "PromptPoint" },
})
for _, rarity in Rarity.Order do
	for stage = 1, Drops.MaxStage do
		table.insert(list, {
			id = Drops.id(rarity, stage),
			kind = "dropstage",
			name = `{Drops.Names[rarity]} {string.rep("I", stage)}`,
			rarity = rarity,
			parts = Drops.parts(rarity, stage),
			required = Drops.Required,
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

for _, prop in Props do
	table.insert(list, { id = prop.id, kind = "prop", name = prop.name, parts = prop.parts })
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
