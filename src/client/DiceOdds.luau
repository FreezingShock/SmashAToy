-- The DICE page of an odds window: what one of this player's dice can show at that machine, in good, rare and bad
-- rolls, then the rare rolls of a whole play and the traits they bring, which are the same at all three
-- (Shared/Odds has the numbers).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DiceKinds = require(Shared:WaitForChild("DiceKinds"))
local Economy = require(Shared:WaitForChild("Economy"))
local Odds = require(Shared:WaitForChild("Odds"))
local Rules = require(Shared:WaitForChild("Rules"))

local Theme = require(script.Parent.Theme)
local TooltipCard = require(script.Parent.TooltipCard)
local C = Theme.Colors

local DiceOdds = {}

export type Card = { id: string, name: string, icon: string, line: Odds.Line, does: string }
export type Page = {
	title: string,
	note: string,
	groups: { { id: string, title: string, color: Color3, icon: string, cards: { Card } } },
	parts: { any }, -- as a Kind's `parts` (OddsWindow.luau)
}

local STARS = "*Three stars* put a trait on every toy or grab a second one, five do both. Four scramble the toys."
local CLAW_STARS = "*Three stars* put a trait on the toy or grab a second one, five do both. The fourth is gold."
local GROUPS = {
	{ id = "good", title = "Good rolls", color = C.green, icon = "luck", of = { good = true, plain = true } },
	{ id = "rare", title = "Rare rolls", color = C.gold, icon = "star", of = { rare = true } },
	{ id = "bad", title = "Bad rolls", color = C.red, icon = "scrap", of = { bad = true } },
}

-- a word for what it does, where the one on the die only says its name again
local DOES = { hold = "NOTHING", star = "3 MAKE A TRAIT", pegs = "MORE GOLD" }

local function rollOf(line: Odds.Line): DiceKinds.Roll
	return DiceKinds.roll(line.id :: string) :: DiceKinds.Roll
end

local function rollIcon(line: Odds.Line): string
	return rollOf(line).icon
end
local function traitIcon(line: Odds.Line): string
	return "trait_" .. line.id :: string
end

-- a roll's hover card: what it does, and its chance
local function tipFor(line: Odds.Line, chance: string, of: string): TooltipCard.Tip
	local roll = rollOf(line)
	return { title = roll.name, kicker = "Dice roll", icon = roll.icon, color = Color3.fromRGB(table.unpack(DiceKinds.bright(roll))), glow = if roll.rank then math.min(7, 2 + roll.rank) else 1,
		text = roll.line .. ".", rows = { { icon = "luck", name = of, value = chance } } }
end
local function tipOf(line: Odds.Line, chance: string): TooltipCard.Tip
	return tipFor(line, chance, "A play")
end
local function told(id: string): string
	return (DiceKinds.roll(id) :: DiceKinds.Roll).line .. "."
end

-- `machine` is "claw", "drop" or "cannon", `when` the moment they roll and `what` what its own faces do
function DiceOdds.page(state: any, machine: string, when: string, what: string): Page
	local set = Rules.diceSet(state)
	local kind = DiceKinds.get(set.worn).name
	local groups = {}
	for i, group in GROUPS do
		groups[i] = { id = group.id, title = group.title, color = group.color, icon = group.icon, cards = {} :: { Card } }
	end
	for _, line in Odds.cards(set, machine) do
		local roll = rollOf(line)
		for i, group in GROUPS do
			if (group.of :: any)[roll.group] then
				table.insert(groups[i].cards, { id = `face_{line.id}`, name = line.name, icon = roll.icon, line = line,
					does = DOES[line.id :: string] or (if string.upper(roll.name) == roll.short then "" else roll.short) })
			end
		end
	end
	for i = #groups, 1, -1 do
		if #groups[i].cards == 0 then
			table.remove(groups, i) -- the claw's dice have no bad side
		end
	end
	local every = if machine == "claw" then "" else " Here a rare roll changes every toy on show, so it counts whichever you win."
	local divine = DiceKinds.roll("divine") :: DiceKinds.Roll
	return {
		title = `{set.count} {kind} DICE`,
		note = `They roll {when}. Each die shows one of these. The cards say how often.`,
		groups = groups,
		parts = {
			{ id = "work", title = "How dice work", color = C.blue, icon = "info", blocks = { { head = "What each face does", note = if machine == "claw" then what else `{what} Steady does nothing.` } } },
			{ id = "play", title = "Rare in a play", color = C.orange, icon = "luck", blocks = {
				{ head = "All your dice together", note = `The chance that at least one of your {set.count} dice shows it.{every}`, lines = Odds.rolls(set), icon = rollIcon, tip = tipOf } } },
			{ id = "enchant", title = "Enchantment", color = C.pink, icon = "shiny", blocks = {
				{ head = "A free trait", note = `{told("enchant")} *{kind} dice* favor their own. A toy whose own trait is worth more keeps it.`, lines = Odds.rollTraits(set, "enchant"), icon = traitIcon } } },
			{ id = "bigbang", title = "Big Bang", color = Theme.Faces.violet[1], icon = "blackhole", blocks = {
				{ head = "Huge and rare", note = `{told("bigbang")} The list shows which.`, lines = Odds.rollTraits(set, "bigbang"), icon = traitIcon } } },
			{ id = "divine", title = "Divine Roll", color = Color3.fromRGB(table.unpack(divine.color)), icon = divine.icon, blocks = {
				{ head = "The best roll there is", note = `{told("divine")} The list shows which trait.`, lines = Odds.rollTraits(set, "divine"), icon = traitIcon } } },
			{ id = "stars", title = "Star traits", color = Theme.Faces.violet[2], icon = "star", blocks = {
				{ head = "Collect three stars", note = `{if machine == "claw" then CLAW_STARS else STARS} This is which trait every toy gets. One whose own trait is worth more keeps it.`, lines = Odds.starTraits(), icon = traitIcon } } },
		},
	}
end

function DiceOdds.tip(card: Card, said: (number) -> string): TooltipCard.Tip
	return tipFor(card.line, said(card.line.percent), "One die")
end

return DiceOdds
