-- Toy Drop's window: its Kind of OddsWindow.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Machines = require(Shared:WaitForChild("Models"):WaitForChild("DropMachines"))
local Drop = require(Shared:WaitForChild("Drop"))
local Economy = require(Shared:WaitForChild("Economy"))
local Odds = require(Shared:WaitForChild("Odds"))

local DiceOdds = require(script.Parent.DiceOdds)
local OddsWindow = require(script.Parent.OddsWindow)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local C = Theme.Colors

local DropMenu = {}

local KIND: OddsWindow.Kind = {
	name = "drop",
	machine = "DROP",
	rim = C.pink,
	icon = "capsule",
	dry = "drop",
	level = function(state)
		return state.dropTier, state.dropStage
	end,
	made = Machines,
	cost = function()
		return { value = "1 CAPSULE", icon = "capsule" }
	end,
	after = function(state)
		return Drop.upgradePath(state, Economy)[1]
	end,
	luck = function(state)
		local other = if state.luck then state.luck.other else 1
		return { trait = other, size = 1, rarity = other > 1 }
	end,
	intro = "Every drop wins the toy it lands on. All seven are on show before you let go, and one cup holds a toy you have not won yet, while the machine has one to give.",
	path = "droppath",
	offer = function(state, actions)
		local have = state.capsules
		local ready = have > 0
		return { text = if ready then "PLAY" else "NO CAPSULE", face = if ready then "lime" else "grey", icon = "capsule", ready = ready,
			count = { have = have, icon = "capsule", words = `{have} {if have == 1 then "CAPSULE" else "CAPSULES"}`, coming = `Next one: {state.capsuleToys} of {Economy.Drop.every} toys smashed`, tip = Tips.capsule },
			press = function()
				if ready then
					actions.roll("drop", function()
						actions.send("dropPlay")
					end)
				else
					actions.warn(`Smash {Economy.Drop.every - state.capsuleToys} more for a capsule.`, { kind = "capsule" })
				end
			end }
	end,
	traits = function(_, luck)
		return {
			{ head = "The other cups", face = "capsule", color = C.pink, note = `For the toys in the other cups. {if luck.trait > 1 then OddsWindow.lucky(luck.trait) else ""}` },
			{ title = "In the two star cups, at the ends", color = C.gold, note = "A star cup's toy always has a trait.", lines = Odds.starTraits(), icon = OddsWindow.traitIcon },
		}
	end,
	-- the faces of this player's own dice, which better dice change
	dice = function(state)
		local rules = Economy.Drop
		return DiceOdds.page(state, "drop", "before the capsule falls",
			`Without wind a bounce goes left or right as often, and each gust moves that by {math.round(rules.gust * 100)} points. A shuffle moves all toys one cup over, Gold Pegs lights {rules.dicePegs} more, and an Extra Push is one more nudge. A perfect nudge always works, a good one {math.round(rules.goodChance * 100)}% of the time.`)
	end,
	parts = function()
		return {
			{ id = "how", title = "How it goes", color = C.blue, icon = "play", blocks = { { rows = {
				{ "drop_cups_right", "Seven toys wait in the cups. You win the one you land on." },
				{ "luck", "Your dice change the board: wind, toys moving, gold pegs, more pushes, and rare rolls." },
				{ "drop_gold", `Every gold peg you hit adds {math.round(Economy.Drop.pegValue * 100)}% value.` },
				{ "play", `Nudge {Economy.Drop.nudges} times, or more with Extra Push, as the ring closes to steer the bounce.` },
				{ "capsule", `A capsule comes from every {Economy.Drop.every} toys you smash. Capsules are never sold.` },
			} } } },
		}
	end,
}

-- what PLAY does, for the stand's button as well as the window's
DropMenu.offer = KIND.offer

function DropMenu.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	return OddsWindow.panel(KIND, parent, compact, actions)
end

return DropMenu
