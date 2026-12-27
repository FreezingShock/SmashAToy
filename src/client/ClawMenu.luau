-- The claw machine's window: its Kind of OddsWindow.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Claw = require(Shared:WaitForChild("Claw"))
local Machines = require(Shared:WaitForChild("Models"):WaitForChild("ClawMachines"))
local Drift = require(Shared:WaitForChild("Drift"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))

local DiceOdds = require(script.Parent.DiceOdds)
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
	made = Machines,
	cost = function(state)
		if state.tiers[state.tier].ticket then
			return { value = "1 TICKET", icon = "ticket" }
		end
		local cost = state.tiers[state.tier].playCost
		return { value = if cost == 0 then "FREE" else require(script.Parent.Ui).priceText(cost), icon = "coin" }
	end,
	after = function(state)
		return Rules.nextClawStep(state, Economy)
	end,
	luck = function(state)
		local claw = if state.luck then state.luck.claw else { trait = 1, size = 1 }
		return { trait = claw.trait, size = claw.size, rarity = state.luck ~= nil and state.luck.other > 1 }
	end,
	intro = `You always win a toy. Pick one, and a light scatters from it over the toys around it: the one it stops on is yours. Every toy shows its own chance before you pay. One spot holds a toy you have not won yet. Toys rarer than your machine are harder to get and to smash, and leave after {Economy.Pool.stay} plays.`,
	-- the machine's own play, or a free Common I one for a player who cannot pay it
	path = "clawpath",
	offer = function(state, actions)
		local mine = state.tiers[state.tier]
		local function play(text: string, icon: string, tier: number, ready: boolean): OddsWindow.Offer
			return { text = text, icon = icon, ready = ready, face = if ready then "lime" else "grey", press = function()
				actions.play(tier)
			end }
		end
		if mine.ticket then
			return play("USE TICKET", "ticket", state.tier, true)
		elseif mine.playCost == 0 then
			return play("PLAY FREE", "play", state.tier, true)
		elseif state.coins < mine.playCost and state.tiers[1].playCost == 0 then
			-- too few coins: the free play is on a Common I machine, so its chances are on show first
			local offer = play("FREE COMMON", "play", 1, true)
			offer.common = true
			return offer
		end
		return play(`PLAY {require(script.Parent.Ui).priceText(mine.playCost)}`, "coin", state.tier, state.coins >= mine.playCost)
	end,
	traits = function(_, luck)
		local blocks: { OddsWindow.Block } = {}
		table.insert(blocks, { head = "Traits multiply", face = "star", color = Theme.Colors.pink, note = `A trait is rolled for each toy on show, and trait and size values multiply. {if luck.trait > 1 then OddsWindow.lucky(luck.trait) else ""}` })
		return blocks
	end,
	-- the faces of this player's own dice, which better dice change
	dice = function(state)
		return DiceOdds.page(state, "claw", "into the toy once the claw has it",
			`Every die adds something: Pocket Change makes the toy worth {math.round(Economy.Drift.changeValue * 100)}% more, Pocket Gold {math.round(Economy.Drift.goldValue * 100)}%.`)
	end,
	parts = function(state)
		local cores = {}
		for i, info in Economy.ToyTiers do
			table.insert(cores, { name = `{info.rarity} Core`, percent = Economy.Tickets.chance[i] * 100, color = Rarity.Info[info.rarity].trim })
		end
		local set = Rules.diceSet(state)
		local luck = Drift.luck(Economy, set)
		local function light(share: number): { any }
			return { { name = "The toy you pick", percent = share * 100, color = { 110, 235, 130 } }, { name = "One of the others", percent = 100 - share * 100, color = { 150, 160, 210 } } }
		end
		return { { id = "light", title = "The light", color = C.green, icon = "claw", blocks = {
			{ head = "Where it stops", note = `The nearer a toy stands to your pick, the likelier the light ends there. *Better dice* keep it on your pick, up to {math.round(Economy.Call.best * 100)}%. Your pick pays {math.round((Economy.Qte.grades[1].multiplier - 1) * 100)}% more.`, lines = light(Claw.mine(Economy, luck, false)), icon = function()
				return "claw"
			end },
			{ head = "A pick rarer than your machine", note = "The light holds on to it less.", lines = light(Claw.mine(Economy, luck, true)), icon = function()
				return "claw"
			end },
		} }, { id = "tickets", title = "Claw tickets", color = Color3.fromRGB(255, 92, 190), icon = "ticket", blocks = {
			{ head = "Win free plays", note = `Bag a toy's *Core* for this chance of a claw ticket, a free play on your newest machine. One also arrives every {Economy.Tickets.every / 60} minutes you play ({Economy.Tickets.premium / 60} with Roblox Plus or Premium).`, lines = cores, icon = function(line)
				return `shard_{string.lower(string.match(line.name, "^%a+") :: string)}`
			end },
		} } }
	end,
}

-- what PLAY does, for the stand's button as well as the window's
ClawMenu.offer = KIND.offer

function ClawMenu.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	return OddsWindow.panel(KIND, parent, compact, actions)
end

return ClawMenu
