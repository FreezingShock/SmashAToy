-- The claw machine's window: its Kind of OddsWindow.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DiceKinds = require(Shared:WaitForChild("DiceKinds"))
local Economy = require(Shared:WaitForChild("Economy"))
local Odds = require(Shared:WaitForChild("Odds"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))

local OddsWindow = require(script.Parent.OddsWindow)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local C = Theme.Colors

local ClawMenu = {}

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
		local set = Rules.diceSet(state, Economy)
		for i, line in Odds.cards(set) do
			list[i] = { id = `face_{line.id}`, name = line.name, icon = (DiceKinds.roll(line.id :: string) :: DiceKinds.Roll).icon, line = line }
		end
		local lines = {}
		for _, roll in DiceKinds.Rolls do
			if roll.rank then
				table.insert(lines, `{roll.name}: {string.lower(string.sub(roll.line, 1, 1))}{string.sub(roll.line, 2)}.`)
			end
		end
		return list, {
			{ note = `You roll {set.count} {DiceKinds.get(set.worn).name} dice before the claw goes down. These are the chances for one die. A slip knocks the claw one toy away, a chipped die takes {math.round(Economy.Drift.chipValue * 100)}% off the toy's worth, steady does nothing, Pocket Gold adds {math.round(Economy.Drift.goldValue * 100)}%, and a magnet pulls the claw one toy back to your pick. Three stars put a trait on every toy or grab a second one, four scramble the toys, five do all of it. Better and more dice are in UPGRADES, under DICE.` },
			{ title = "Rare rolls in a play", color = C.gold, note = `The chance that at least one of your {set.count} dice shows it. {table.concat(lines, " ")}`, lines = Odds.rolls(set) },
			{ title = "Enchantment: which trait", color = C.pink, note = `{DiceKinds.get(set.worn).name} dice favor their own. A toy whose own trait is worth more keeps it.`, lines = Odds.rollTraits(set, "enchant") },
			{ title = "Big Bang: which trait", color = C.violet, lines = Odds.rollTraits(set, "bigbang") },
			{ title = "Divine Roll: which trait", color = C.gold, lines = Odds.rollTraits(set, "divine") },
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
