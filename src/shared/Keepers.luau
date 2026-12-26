--!strict
-- Keepers: toys a player buys once and keeps, which put themselves back together after every smash. Their
-- models are in Shared/KeeperToys, apart from Shared/Toys, so no machine can hold one and the book does not
-- ask for one. Everything about what they cost and pay is in Economy.Keepers. Pure.
local Shared = script.Parent

local Keepers = {}

export type Keeper = { id: string, name: string, about: string, color: { number } }

-- in the order of the shelf: top left, top right, bottom left, bottom right
Keepers.List = {
	{ id = "pinata_pal", name = "Pinata Pal", about = "Bursts into candy. Its paper frills stitch themselves back on.", color = { 255, 95, 162 } },
	{ id = "bop_bear", name = "Bop Bag Bear", about = "Hit it and it bounces back up. Pops, then blows itself up again.", color = { 61, 125, 240 } },
	{ id = "gumball_golem", name = "Gumball Golem", about = "The globe cracks and gumballs roll everywhere. Then it refills.", color = { 239, 67, 88 } },
	{ id = "jester_box", name = "Jester in the Box", about = "The head springs off halfway. The crank winds it back in.", color = { 123, 75, 224 } },
} :: { Keeper }

function Keepers.get(id: any): Keeper?
	for _, keeper in Keepers.List do
		if keeper.id == id then
			return keeper
		end
	end
	return nil
end

-- the voxels of a toy or a Keeper, or nil: use it wherever an id may be either
function Keepers.module(id: string): ModuleScript?
	return (Shared:WaitForChild("Toys"):FindFirstChild(id) or Shared:WaitForChild("KeeperToys"):FindFirstChild(id)) :: ModuleScript?
end

-- what a whole one is worth to somebody at this rarity, before the sale's bonuses
function Keepers.worth(economy: any, tier: number): number
	return economy.ToyTiers[tier].value * economy.Keepers.share
end

-- what each voxel and the Core pay
function Keepers.values(economy: any, tier: number, total: number, coreTotal: number): (number, number)
	local value = Keepers.worth(economy, tier)
	return value * (1 - economy.CoreShare) / math.max(1, total - coreTotal), value * economy.CoreShare
end

-- pays for one and stands it on the pad. A new one is whole; the wait of the one before it does not carry over.
function Keepers.buy(data: any, economy: any, id: string): boolean
	local cost = economy.Keepers.cost[id]
	if not Keepers.get(id) or not cost or data.keepers[id] or data.coins < cost then
		return false
	end
	data.coins -= cost
	data.keepers[id] = true
	return true
end

-- Which one stands on the pad; "" for none. Changing it never skips the wait: `cut` says the one there now
-- has lost something.
function Keepers.put(data: any, economy: any, id: string, cut: boolean, now: number): boolean
	if id == data.keeperOut or id ~= "" and not (data.keepers[id] and Keepers.get(id)) then
		return false
	end
	if cut then
		data.keeperClock = now + economy.Keepers.rebuild
	end
	data.keeperOut = id
	return true
end

-- seconds until the one that is out can stand on the pad, 0 when it can
function Keepers.left(data: any, economy: any, now: number): number
	-- never longer than one wait, whatever a save from another clock says
	return math.clamp(data.keeperClock - now, 0, economy.Keepers.rebuild)
end

-- the one that is out, if it is still in the game and theirs
function Keepers.out(data: any): Keeper?
	return if data.keepers[data.keeperOut] then Keepers.get(data.keeperOut) else nil
end

return Keepers
