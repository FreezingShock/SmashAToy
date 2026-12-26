--!strict
-- Pure: the road through the game, one increment for each claw rarity and rebirth at the end.
-- The bar over the guide card (client/RoadBar) and the PROGRESS window draw it from the "state" message.

local Bags = require(script.Parent.Bags)
local Economy = require(script.Parent.Economy)
local Prestige = require(script.Parent.Prestige)
local Rules = require(script.Parent.Rules)
local Tools = require(script.Parent.Tools)
local ArcadeStages = require(script.Parent.ArcadeStages)

local Road = {}

Road.Stages = 3 -- of each rarity's machine
local ROMAN = { "I", "II", "III" }

export type Step = {
	rarity: string,
	fill: number, -- 0 to 1: the stages owned
	ghost: number, -- 0 to 1, past `fill`: what the coins held would already pay of the next stage
	at: "done" | "here" | "later",
}

export type Road = {
	steps: { Step }, -- one for each claw rarity, Common first
	stage: number,
	-- the last increment
	rebirth: { fill: number, ready: boolean, earned: number, want: number, number: number },
	-- what to do next on the road, in words: a machine step, or the rebirth
	next: string,
	coins: number?, -- and its price, or nil when the words say it all
	ready: boolean, -- it can be done now
}

local function short(n: number): string
	-- rounded down to one decimal, so it never reads as more than it is
	for _, unit in { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } } do
		local size, letter = unit[1] :: number, unit[2] :: string
		if n >= size then
			return (string.gsub(string.format("%.1f", math.floor(n / size * 10) / 10), "%.0$", "")) .. letter
		end
	end
	return tostring(math.floor(n))
end
Road.short = short

function Road.of(s: any): Road
	local step = Rules.nextClawStep(s, Economy)
	local share = if step then math.clamp(s.coins / math.max(1, step.cost), 0, 1) else 0
	local steps: { Step } = {}
	for tier, info in Economy.ToyTiers do
		local owned = if tier < s.tier then Road.Stages elseif tier == s.tier then s.clawStage else 0
		steps[tier] = {
			rarity = info.rarity,
			fill = owned / Road.Stages,
			ghost = if step and step.tier == tier then share / Road.Stages else 0,
			at = if tier < s.tier then "done" elseif tier == s.tier then "here" else "later",
		}
	end

	local want = Prestige.goal(s.rebirths or 0)
	local earned = math.min(s.run or 0, want)
	local ready = s.tier >= Prestige.Tier and earned >= want
	local rebirth = { fill = earned / want, ready = ready, earned = earned, want = want, number = (s.rebirths or 0) + 1 }

	local nextWords: string, coins: number?, can = "", nil, false
	if ready then
		nextWords, can = "REBIRTH IS READY!", true
	elseif step then
		local rarity = string.upper(Economy.ToyTiers[step.tier].rarity)
		can, coins = s.coins >= step.cost, step.cost
		nextWords = `{if can then "UPGRADE" else "NEXT"}: {rarity} {ROMAN[step.stage]} MACHINE`
	else
		nextWords = `EARN {short(earned)} / {short(want)}`
	end
	return { steps = steps, stage = s.clawStage, rebirth = rebirth, next = nextWords, coins = coins, ready = can }
end

export type Count = { id: string, name: string, icon: string, have: number, of: number }

-- everything else that fills up, for the PROGRESS window
function Road.counts(s: any): { Count }
	local found, toys = 0, 0
	for _, list in { s.tiers or {}, s.beyond or {} } do
		for _, tier in list do
			for _, toy in tier.toys do
				toys += 1
				found += if (toy.won or 0) > 0 then 1 else 0
			end
		end
	end
	local weapons = 0
	for _, tool in Tools.List do
		weapons += if Rules.ownsTool(s, tool) then 1 else 0
	end
	local bags = math.min(#Bags.List, s.bags or ((s.upgrades and s.upgrades.bag and s.upgrades.bag.level or 0) + 1))
	local looks, most = 0, 0
	for _, part in ArcadeStages.List do
		looks += ArcadeStages.of(s, part.id) - 1
		most += ArcadeStages.Top - 1
	end
	return {
		{ id = "toys", name = "TOYS", icon = "toys", have = found, of = toys },
		{ id = "weapons", name = "WEAPONS", icon = "hammer", have = weapons, of = #Tools.List },
		{ id = "bags", name = "BAGS", icon = "bag", have = bags, of = #Bags.List },
		{ id = "arcade", name = "ARCADE", icon = "expand", have = looks, of = most },
	}
end

return Road
