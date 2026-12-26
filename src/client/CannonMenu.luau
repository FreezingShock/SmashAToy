-- The Toy Cannon's window: its Kind of OddsWindow.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Machines = require(Shared:WaitForChild("Models"):WaitForChild("CannonMachines"))
local Cannon = require(Shared:WaitForChild("Cannon"))
local Economy = require(Shared:WaitForChild("Economy"))
local Odds = require(Shared:WaitForChild("Odds"))

local DiceOdds = require(script.Parent.DiceOdds)
local OddsWindow = require(script.Parent.OddsWindow)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local C = Theme.Colors

local CannonMenu = {}

local rules = Economy.Cannon
local PLACES = { "front", "second", "third", "fourth", "back" }

local KIND: OddsWindow.Kind = {
	name = "cannon",
	machine = "CANNON",
	rim = C.orange,
	icon = "fuse",
	dry = "cannon",
	level = function(state)
		return state.cannonTier, state.cannonStage
	end,
	made = Machines,
	cost = function()
		return { value = "1 FUSE", icon = "fuse" }
	end,
	after = function(state)
		return Cannon.upgradePath(state, Economy)[1]
	end,
	luck = function(state)
		local other = if state.luck then state.luck.other else 1
		return { trait = other, size = 1, rarity = other > 1 }
	end,
	intro = `You win the first toy a ball touches, and one place holds a toy you have not won yet, while the machine has one to give. Without a hit in {rules.balls} balls you win a front row toy without a trait of its own.`,
	path = "cannonpath",
	offer = function(state, actions)
		local have = state.fuses
		local ready = have > 0
		return { text = if ready then "PLAY" else "NO FUSE", face = if ready then "lime" else "grey", icon = "fuse", ready = ready,
			count = { have = have, icon = "fuse", words = `{have} {if have == 1 then "FUSE" else "FUSES"}`, coming = "Every frenzy you start makes one", tip = Tips.fuse },
			press = function()
				if ready then
					actions.roll("cannon", function()
						actions.send("cannonPlay")
					end)
				else
					actions.warn("Start a frenzy for a fuse: smash without stopping.", { kind = "fuse" })
				end
			end }
	end,
	roll = function(luck)
		return Odds.rowTraits(1, luck.trait)
	end,
	-- a row has its own trait chances, so the cards say what a front row toy gets and these say the rest
	traits = function(_, luck)
		local blocks: { OddsWindow.Block } = { { head = "The front row", face = "fuse", color = C.pink, note = `The cards are for the front row. {if luck.trait > 1 then OddsWindow.lucky(luck.trait) else ""}` } }
		for row = 2, #rules.rows do
			local times = rules.rows[row].traits
			local lines = Odds.rowTraits(row, luck.trait)
			table.insert(blocks, { title = if not times then `In the gold row at the {PLACES[row]}, always one` else `In the {PLACES[row]} row{if times > 1 then `, {times} times as often` else ""}`,
				color = if not times then C.gold else C.pink, note = if times then `No trait: {OddsWindow.without(lines)}` else nil, lines = lines, icon = OddsWindow.traitIcon })
		end
		return blocks
	end,
	-- the faces of this player's own dice, which better dice change
	dice = function(state)
		return DiceOdds.page(state, "cannon", "before the first ball",
			`Each gust adds {rules.gust} to the wind of every ball, up to {rules.wind}. A Short Fuse makes the power swing {math.round((1 / rules.fuse - 1) * 100)}% faster, a Big Ball reaches {math.round(rules.bigger / rules.reach * 100)}% further beside a toy, Slow Shelves take {math.round((1 - rules.slower) * 100)}% off the toys' speed, and an Extra Ball is one more shot, up to {rules.most.balls}.`)
	end,
	parts = function()
		return {
			{ id = "how", title = "How it goes", color = C.blue, icon = "play", blocks = { { rows = {
				{ "luck", "Your dice roll first: wind, a faster fuse, bigger or more balls, slower toys, and rare rolls." },
				{ "cannon", "Hold where you want to shoot. The power swings up and down." },
				{ "play", "Let go to fire. You win the first toy you hit." },
				{ "star", "Rows at the back have more traits. The gold one always does." },
				{ "fuse", `One fuse is {rules.balls} balls, and you always win a toy. Fuses are never sold.` },
				{ "drop_wind_right", `{math.round(rules.calm * 100)}% of balls have no wind, the others any strength up to full, left or right as often, and the gusts you rolled on top. It is shown before you fire.` },
			} } } },
		}
	end,
}

-- what PLAY does, for the stand's button as well as the window's
CannonMenu.offer = KIND.offer

function CannonMenu.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	return OddsWindow.panel(KIND, parent, compact, actions)
end

return CannonMenu
