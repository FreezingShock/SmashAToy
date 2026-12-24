-- The Toy Cannon's menu (MachineMenu draws it).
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

local CannonMenu = {}

local rules = Economy.Cannon
local PLACES = { "front", "second", "third", "fourth", "back" }

local KIND: MachineMenu.Kind = {
	name = "cannon",
	title = "TOY CANNON",
	rim = C.orange,
	wide = { 260, 440 },
	icon = "fuse",
	words = { "FUSE", "FUSES", "NO FUSE" },
	count = function(state)
		return state.fuses
	end,
	coming = function()
		return "Every frenzy you start makes one"
	end,
	short = function()
		return "Start a frenzy for a fuse: smash without stopping."
	end,
	notice = "fuse",
	tip = Tips.fuse,
	steps = {
		{ "cannon", "Hold where you want to shoot. The power swings up and down." },
		{ "play", "Let go to fire. You win the first toy you hit." },
		{ "star", "Rows at the back have more traits. The gold one always does." },
		{ "fuse", `One fuse is {rules.balls} balls, and you always win a toy.` },
	},
	tier = function(state)
		return state.cannonTier
	end,
	play = "cannonPlay",
	odds = function(line, chips, tier, names, color, heading, note, luck)
		line("You win the first toy a ball touches", C.cream, heading)
		line(`All the toys are on show, with their trait, before you fire, and nothing about a shot is left to chance but the wind: {math.round(rules.calm * 100)}% of balls have none, the others any strength up to full, left or right as often. It is shown before you fire. Without a hit in {rules.balls} balls you win a front row toy without a trait. {Odds.Note}`,
			C.soft, note)
		line(`{tier.rarity} toys, for each place`, color:Lerp(C.text, 0.3), heading)
		chips(Odds.toys(names), nil, color)
		line("No toy stands there twice while there are enough different ones.", C.soft, note)
		if luck > 1 then
			line(ClawMenu.lucky(luck), C.green, note)
		end
		for row = 1, #rules.rows do
			local times = rules.rows[row].traits
			if not times then
				line(`Trait in the gold row at the {PLACES[row]}, always one`, C.gold, heading)
			else
				line(`Trait in the {PLACES[row]} row{if times > 1 then `, {times} times as often` else ""}`, C.cream, heading)
			end
			chips(Odds.rowTraits(row, luck), "trait_", C.edge)
		end
		line("Size, in every row", C.cream, heading)
		chips(Odds.sizes(), "size_", C.edge)
		line("A fuse comes from every frenzy you start once the cannon is built. Fuses are never sold.", C.cream, note)
	end,
}

function CannonMenu.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	return MachineMenu.panel(KIND, parent, compact, actions)
end

return CannonMenu
