--!strict
-- The three toy machines side by side, and what is the same about them (Nate): a play starts at the machine
-- itself (server/PlayPrompts), what a play costs floats at its opening (client/Plays), and the small stand
-- beside it upgrades it (server/UpgradeStand, client/UpgradeStand).
local Cannon = require(script.Parent.Cannon)
local Drop = require(script.Parent.Drop)
local Rarity = require(script.Parent.Rarity)
local Rules = require(script.Parent.Rules)

local ToyMachines = {}

export type Entry = {
	id: string, -- "claw", "drop" or "cannon": its prompts, its item in MapLayout.json, its upgrade card
	machine: string, -- its model in the room
	stand: string, -- the model of its upgrade stand; in MapLayout.json it is `<id>-stand`
	title: string,
	style: string, -- PromptStyles
	pays: string, -- what a play costs, as the save names it
	one: string,
}

ToyMachines.List = {
	{ id = "claw", machine = "ClawMachine", stand = "ClawStand", title = "Claw Machine", style = "claw", pays = "tickets", one = "ticket" },
	{ id = "drop", machine = "DropMachine", stand = "DropStand", title = "Toy Drop", style = "capsule", pays = "capsules", one = "capsule" },
	{ id = "cannon", machine = "CannonMachine", stand = "CannonStand", title = "Toy Cannon", style = "fuse", pays = "fuses", one = "fuse" },
} :: { Entry }

ToyMachines.Tag = "UpgradeStand"

function ToyMachines.get(id: string): Entry
	for _, entry in ToyMachines.List do
		if entry.id == id then
			return entry
		end
	end
	error("no toy machine " .. id)
end

-- what the stand says is next --------------------------------------------------------------------------

export type Next = {
	price: number?, -- of the next step; nil when there is none to buy
	says: string,
	rarity: string?, -- the one the words are about
	top: boolean, -- nothing is left to buy, ever
}

function ToyMachines.next(data: any, economy: any, id: string): Next
	local path = if id == "drop" then Drop.upgradePath(data, economy) elseif id == "cannon" then Cannon.upgradePath(data, economy)
		else Rules.clawPath(data, economy)
	local stop = path[1]
	if stop then
		local rarity = Rarity.Order[stop.tier]
		return { price = stop.cost, says = if stop.stage > 1 then `NEXT: STAGE {stop.stage}` else `NEXT: {string.upper(rarity)}`, rarity = rarity, top = false }
	end
	local tier = if id == "drop" then data.dropTier elseif id == "cannon" then data.cannonTier else data.tier
	local following = Rarity.Order[tier + 1]
	if following then -- never a better rarity than the claw machine
		return { price = nil, says = `NEEDS {string.upper(following)} CLAW`, rarity = following, top = false }
	end
	return { price = nil, says = "TOP STAGE", rarity = Rarity.Order[tier], top = true }
end

-- where the stand goes ---------------------------------------------------------------------------------

-- the clear floor between a machine's side and its stand, the same for all three at every stage (Nate)
ToyMachines.Gap = 0.8

local TALL = 8.5 -- studs: what hangs higher than a stand cannot touch one

-- how far a model's parts (shared/Models specs) reach to the side of its middle, at a stand's height
function ToyMachines.reach(parts: { any }): number
	local most = 0
	for _, spec in parts do
		if (spec.transparency or 0) >= 1 then
			continue
		end
		local rot = spec.rot or { 0, 0, 0 }
		local turn = CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		local x, y, z = turn.RightVector, turn.UpVector, -turn.LookVector
		local wide = (math.abs(x.X) * spec.size[1] + math.abs(y.X) * spec.size[2] + math.abs(z.X) * spec.size[3]) / 2
		local high = (math.abs(x.Y) * spec.size[1] + math.abs(y.Y) * spec.size[2] + math.abs(z.Y) * spec.size[3]) / 2
		if spec.pos[2] - high < TALL then
			most = math.max(most, math.abs(spec.pos[1]) + wide)
		end
	end
	return most
end

return ToyMachines
