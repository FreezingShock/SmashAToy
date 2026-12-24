-- The gear upgrades by id: what they are called and which icon they wear. Shared by the UPGRADES
-- window and the gear standing in an Arcade. Prices and values are in Economy, looks in Models/GearModels.
local Bags = require(script.Parent.Bags)
local Economy = require(script.Parent.Economy)
local GearModels = require(script.Parent.Models.GearModels)
local TierLook = require(script.Parent.Models.TierLook)
local Tiers = require(script.Parent.Tiers)
local UpgradeShow = require(script.Parent.UpgradeShow)

local GearInfo = {}

GearInfo.List = {
	claw = { name = "Dice polish", about = "Every level rolls fewer bad faces and more rare ones, and centers the grab", icon = "claw" },
	bag = { name = "Bag", about = "", icon = "bag" },
	buyer = { name = "Buyer deal", about = "Every sale pays more", icon = "deal" },
	magnet = { name = "Parts magnet", about = "Loose parts jump into your bag from further off", icon = "magnet" },
	core = { name = "Core cracker", about = "The Core inside every toy sells for more", icon = "core" },
	frenzy = { name = "Frenzy battery", about = "A frenzy of fast smashing lasts longer", icon = "power" },
} :: { [string]: { name: string, about: string, icon: string } }

function GearInfo.max(id: string): number
	return #(Economy.Upgrades :: any)[id].cost
end

function GearInfo.tier(id: string, level: number): number
	return Tiers.of(level, GearInfo.max(id))
end

-- each level of the bag is another bag, with its own name and look; Bags.Special work too, a level below their number
function GearInfo.bag(id: string, level: number): any
	return if id == "bag" then Bags.get(level + 1) else nil
end

function GearInfo.name(id: string, level: number): string
	local bag = GearInfo.bag(id, level)
	return if bag then bag.name else GearInfo.List[id].name
end

-- changes when it looks different
function GearInfo.look(id: string, level: number): string
	local bag = GearInfo.bag(id, level)
	return `{id}{GearInfo.tier(id, level)}{if bag then bag.id else ""}`
end

-- how it looks at a level, standing on the podium (UpgradeShow.fit)
function GearInfo.parts(id: string, level: number): { UpgradeShow.Part }
	local bag = GearInfo.bag(id, level)
	local specs = GearModels.get(id, bag)
	-- every bag has a shape and colors of its own, so a tier adds nothing to it
	return UpgradeShow.fit(UpgradeShow.fromSpecs(if bag then specs else TierLook.dress(specs, GearInfo.tier(id, level))))
end

return GearInfo
