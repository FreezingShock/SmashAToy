-- The claw machine's window: its Kind of OddsWindow.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local Odds = require(Shared:WaitForChild("Odds"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))

local OddsWindow = require(script.Parent.OddsWindow)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local C = Theme.Colors

local ClawMenu = {}

-- the picture of each face of the dice
local FACES: { [string]: string } = {
	up = "drift_up", left = "drift_left", right = "drift_right", hold = "drift_none", gold = "gold_up",
	pull = "magnet", star = "star",
}

local KIND: OddsWindow.Kind = {
	name = "machine",
	machine = "CLAW",
	rim = C.blue,
	icon = "claw",
	dry = "claw",
	level = function(state)
		return state.tier, state.tiers[state.tier].stage or 1
	end,
	after = function(state)
		return Rules.nextClawStep(state, Economy)
	end,
	luck = function(state)
		local claw = if state.luck then state.luck.claw else { trait = 1, size = 1 }
		return { trait = claw.trait, size = claw.size, rarity = state.luck ~= nil and state.luck.other > 1 }
	end,
	intro = `You always win the toy you touch, and one spot holds a toy you have not won yet. Toys rarer than your machine stand in the hardest spots, leave after {Economy.Pool.stay} plays and are tougher to smash.`,
	-- the machine's own play, or a free Common I one for a player who cannot pay it
	offer = function(state, actions)
		local mine = state.tiers[state.tier]
		local function play(text: string, icon: string, tier: number, ready: boolean): OddsWindow.Offer
			return { text = text, icon = icon, ready = ready, face = if ready then "lime" else "grey", press = function()
				actions.play(tier)
			end }
		end
		if mine.ticket then
			return play(`TICKET x{state.tickets}`, "ticket", state.tier, true)
		elseif mine.playCost == 0 then
			return play("PLAY FREE", "play", state.tier, true)
		elseif state.coins < mine.playCost and state.tiers[1].playCost == 0 then
			return play("PLAY FREE", "play", 1, true)
		end
		return play(`PLAY {require(script.Parent.Ui).number(mine.playCost)}`, "coin", state.tier, state.coins >= mine.playCost)
	end,
	traits = function(_, luck)
		local blocks: { OddsWindow.Block } = {}
		table.insert(blocks, { note = `A trait is rolled for each toy on show, and trait and size values multiply. {if luck.trait > 1 then OddsWindow.lucky(luck.trait) else ""}` })
		return blocks
	end,
	-- the faces of this player's own dice, which better dice change
	cards = function(state)
		local list = {}
		local level = state.upgrades and state.upgrades.claw.level
		for i, line in Odds.cards(level) do
			list[i] = { id = `face_{line.id}`, name = line.name, icon = FACES[line.id :: string], line = line }
		end
		return list, {
			{ note = `{Economy.Drift.cards} dice are rolled before the claw goes down. These are the chances for one die, averaged over your five. An arrow moves the claw one toy, hold keeps it still, gold keeps it still and adds {math.round(Economy.Drift.goldValue * 100)}% to what the toy is worth, and pull moves it one toy back to your pick. Three stars put a trait on every toy or grab a second one, four scramble the toys, five do all of it.` },
			{ title = "Trait for all: which trait every toy gets", color = C.pink, note = "A toy whose own trait is worth more keeps it.", lines = Odds.starTraits() },
		}
	end,
	parts = function()
		local cores = {}
		for i, info in Economy.ToyTiers do
			table.insert(cores, { name = `{info.rarity} Core`, percent = Economy.Tickets.chance[i] * 100, color = Rarity.Info[info.rarity].trim })
		end
		return { { id = "tickets", title = "Claw tickets", color = Color3.fromRGB(255, 92, 190), icon = "ticket", blocks = {
			{ note = `Bag a toy's Core for this chance of a claw ticket, a free play on your newest machine. One also arrives every {Economy.Tickets.every / 60} minutes you play ({Economy.Tickets.premium / 60} with Roblox Plus or Premium).`, lines = cores },
		} } }
	end,
}

-- what PLAY does, for the stand's button as well as the window's
ClawMenu.offer = KIND.offer

function ClawMenu.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	return OddsWindow.panel(KIND, parent, compact, actions)
end

return ClawMenu
