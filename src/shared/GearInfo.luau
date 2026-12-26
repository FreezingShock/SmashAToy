-- The gear upgrades by id: what they are called and which icon they wear. Shared by the UPGRADES
-- window and the gear standing in an Arcade. Prices and values are in Economy, looks in Models/GearModels.
local Bags = require(script.Parent.Bags)
local Economy = require(script.Parent.Economy)
local DiceKinds = require(script.Parent.DiceKinds)
local GearModels = require(script.Parent.Models.GearModels)
local DiceModels = require(script.Parent.Models.DiceModels)
local TierLook = require(script.Parent.Models.TierLook)
local Tiers = require(script.Parent.Tiers)
local UpgradeShow = require(script.Parent.UpgradeShow)

local GearInfo = {}

GearInfo.List = {
	-- not a gear upgrade: the player's own dice, on show at the Workbench and sold there too
	dice = { name = "Dice", about = "They roll at every machine", icon = "luck" },
	bag = { name = "Bag", about = "", icon = "bag" },
	buyer = { name = "Buyer deal", about = "Every sale pays more", icon = "deal" },
	magnet = { name = "Parts magnet", about = "Parts fly into your bag sooner and from further off", icon = "magnet" },
	core = { name = "Core cracker", about = "The Core inside every toy sells for more", icon = "core" },
	frenzy = { name = "Frenzy battery", about = "A frenzy of fast smashing lasts longer", icon = "power" },
} :: { [string]: { name: string, about: string, icon: string } }

function GearInfo.max(id: string): number
	return #(Economy.Upgrades :: any)[id].cost
end

-- The dice stand has no levels. What is written on it says which kind lies there and how many.
function GearInfo.diceLevel(worn: number, count: number): number
	return worn * 10 + count
end

local function diceOf(level: number): (any, number, number)
	local worn, count = math.floor(level / 10), level % 10
	if worn < 1 then
		worn, count = 1, Economy.Drift.start -- an Arcade nobody lives in
	end
	return DiceKinds.get(worn), count, worn
end

function GearInfo.tier(id: string, level: number): number
	if id == "dice" then
		local _, _, worn = diceOf(level)
		return Tiers.of(worn - 1, #DiceKinds.List - 1)
	end
	return Tiers.of(level, GearInfo.max(id))
end

-- each level of the bag is another bag, with its own name and look; Bags.Special work too, a level below their number
function GearInfo.bag(id: string, level: number): any
	return if id == "bag" then Bags.get(level + 1) else nil
end

function GearInfo.name(id: string, level: number): string
	if id == "dice" then
		local kind = diceOf(level)
		return `{kind.name} Dice`
	end
	local bag = GearInfo.bag(id, level)
	return if bag then bag.name else GearInfo.List[id].name
end

-- how far it is, for the plate under it
function GearInfo.level(id: string, level: number): string
	if id == "dice" then
		local _, count = diceOf(level)
		return `X{count}`
	end
	return if level >= GearInfo.max(id) then "MAX" else `LV {level}`
end

-- the word its cubes spell when it goes from one level to another
function GearInfo.word(id: string, before: number, level: number): string
	if id == "dice" then
		local kind, count, worn = diceOf(level)
		local _, _, was = diceOf(before)
		return if worn ~= was then string.upper(kind.name) else `{count} DICE`
	end
	-- a new tier says its name; a new bag within one tier says its level
	local tier = GearInfo.tier(id, level)
	return if tier > GearInfo.tier(id, before) then Tiers.get(tier).name else `LV {level}`
end

-- how its cubes move (MorphStyles)
function GearInfo.style(id: string): string
	return if id == "dice" then "claw" else id
end

-- changes when it looks different
function GearInfo.look(id: string, level: number): string
	if id == "dice" then
		return `dice{level}`
	end
	local bag = GearInfo.bag(id, level)
	return `{id}{GearInfo.tier(id, level)}{if bag then bag.id else ""}`
end

-- how it looks at a level, standing on the podium (UpgradeShow.fit); from `far` away, what has many small parts comes in fewer
function GearInfo.parts(id: string, level: number, far: boolean?): { UpgradeShow.Part }
	if id == "dice" then
		local kind, count = diceOf(level)
		return UpgradeShow.fit(UpgradeShow.fromSpecs(DiceModels.heap(kind.id, count, far)))
	end
	local bag = GearInfo.bag(id, level)
	local specs = GearModels.get(id, bag)
	-- every bag has a shape and colors of its own, so a tier adds nothing to it
	return UpgradeShow.fit(UpgradeShow.fromSpecs(if bag then specs else TierLook.dress(specs, GearInfo.tier(id, level))))
end

return GearInfo
