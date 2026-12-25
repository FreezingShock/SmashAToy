-- The DICE part of an odds window: what one of this player's dice can show at that machine, then the rare rolls
-- and the traits they bring, which are the same at all three (Shared/Odds has the numbers).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DiceKinds = require(Shared:WaitForChild("DiceKinds"))
local Economy = require(Shared:WaitForChild("Economy"))
local Odds = require(Shared:WaitForChild("Odds"))
local Rules = require(Shared:WaitForChild("Rules"))

local Theme = require(script.Parent.Theme)
local C = Theme.Colors

local DiceOdds = {}

local STARS = "Three stars put a trait on every toy or grab a second one, four scramble the toys, five do all of it."

-- `machine` is "claw", "drop" or "cannon", `when` the moment they roll and `what` what its own faces do
function DiceOdds.cards(state: any, machine: string, when: string, what: string): ({ any }, { any })
	local list, lines = {}, {}
	local set = Rules.diceSet(state, Economy)
	local kind = DiceKinds.get(set.worn).name
	for i, line in Odds.cards(set, machine) do
		list[i] = { id = `face_{line.id}`, name = line.name, icon = (DiceKinds.roll(line.id :: string) :: DiceKinds.Roll).icon, line = line }
	end
	for _, roll in DiceKinds.Rolls do
		if roll.rank then
			table.insert(lines, `{roll.name}: {string.lower(string.sub(roll.line, 1, 1))}{string.sub(roll.line, 2)}.`)
		end
	end
	local every = if machine == "claw" then "" else " Here a rare roll changes every toy on show, so it counts whichever you win."
	return list, {
		{ note = `You roll {set.count} {kind} dice {when}. These are the chances for one die. {what} Steady does nothing. {STARS} Better and more dice are in UPGRADES, under DICE.` },
		{ title = "Rare rolls in a play", color = C.gold, note = `The chance that at least one of your {set.count} dice shows it.{every} {table.concat(lines, " ")}`, lines = Odds.rolls(set) },
		{ title = "Enchantment: which trait", color = C.pink, note = `{kind} dice favor their own. A toy whose own trait is worth more keeps it.`, lines = Odds.rollTraits(set, "enchant") },
		{ title = "Big Bang: which trait", color = C.violet, lines = Odds.rollTraits(set, "bigbang") },
		{ title = "Divine Roll: which trait", color = Color3.fromRGB(table.unpack((DiceKinds.roll("divine") :: DiceKinds.Roll).color)), lines = Odds.rollTraits(set, "divine") },
		{ title = "Trait for all: which trait every toy gets", color = C.pink, note = "A toy whose own trait is worth more keeps it.", lines = Odds.starTraits() },
	}
end

return DiceOdds
