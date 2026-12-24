-- Toy Drop's menu (MachineMenu draws it).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local Odds = require(Shared:WaitForChild("Odds"))

local ClawMenu = require(script.Parent.ClawMenu)
local MachineMenu = require(script.Parent.MachineMenu)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local C = Theme.Colors

local DropMenu = {}

local KIND: MachineMenu.Kind = {
	name = "drop",
	title = "TOY DROP",
	rim = C.pink,
	wide = { 210, 360 },
	icon = "capsule",
	words = { "CAPSULE", "CAPSULES", "NO CAPSULE" },
	count = function(state)
		return state.capsules
	end,
	coming = function(state)
		return `Next one: {state.capsuleToys} of {Economy.Drop.every} toys smashed`
	end,
	short = function(state)
		return `Smash {Economy.Drop.every - state.capsuleToys} more for a capsule.`
	end,
	notice = "capsule",
	tip = Tips.capsule,
	steps = {
		{ "drop_cups_right", "Seven toys wait in the cups. You win the one you land on." },
		{ "drop_wind_right", `{Economy.Drop.cards} cards change the board: wind, toys moving, gold pegs.` },
		{ "drop_gold", `Every gold peg you hit adds {math.round(Economy.Drop.pegValue * 100)}% value.` },
		{ "play", `Nudge {Economy.Drop.nudges} times as the ring closes to steer the bounce.` },
	},
	tier = function(state)
		return state.dropTier
	end,
	play = "dropPlay",
	odds = function(line, chips, tier, names, color, heading, note, luck)
		line("Every drop wins the toy it lands on", C.cream, heading)
		line(`All seven toys are on show, with their trait and size, before you let go. The chance of each cup stands under it and follows the capsule all the way down, before your nudges. {Odds.Note}`,
			C.soft, note)
		line(`{tier.rarity} toys, for each cup`, color:Lerp(C.text, 0.3), heading)
		chips(Odds.toys(names), nil, color)
		line("No toy is in two cups while there are enough different ones.", C.soft, note)
		line(`Each of the {Economy.Drop.cards} cards`, C.cream, heading)
		chips(Odds.dropCards(), nil, C.edge)
		line(`Without wind a bounce goes left or right as often. Each wind card moves that by {math.round(Economy.Drop.gust * 100)} points. A perfect nudge always works, a good one {math.round(Economy.Drop.goodChance * 100)}% of the time.`,
			C.soft, note)
		line("Trait in the two star cups, at the ends", C.gold, heading)
		chips(Odds.starTraits(), "trait_", C.edge)
		line("Trait in the other cups", C.cream, heading)
		if luck > 1 then
			line(ClawMenu.lucky(luck), C.green, note)
		end
		chips(Odds.traits(luck), "trait_", C.edge)
		line("Size, in every cup", C.cream, heading)
		chips(Odds.sizes(), "size_", C.edge)
		line(`A capsule comes from every {Economy.Drop.every} toys you smash. Capsules are never sold.`, C.cream, note)
	end,
}

function DropMenu.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	return MachineMenu.panel(KIND, parent, compact, actions)
end

return DropMenu
