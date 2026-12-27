-- The claw machine's window: its Kind of OddsWindow.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Machines = require(Shared:WaitForChild("Models"):WaitForChild("ClawMachines"))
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
		return { value = if cost == 0 then "FREE" else require(script.Parent.Ui).number(cost), icon = "coin" }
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
	path = "clawpath",
	offer = function(state, actions)
		local mine = state.tiers[state.tier]
		local function play(text: string, icon: string, tier: number, ready: boolean): OddsWindow.Offer
			return {
				text = text,
				icon = icon,
				ready = ready,
				face = if ready then "lime" else "grey",
				press = function()
					actions.play(tier)
				end,
			}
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
		return play(
			`PLAY {require(script.Parent.Ui).number(mine.playCost)}`,
			"coin",
			state.tier,
			state.coins >= mine.playCost
		)
	end,
	traits = function(_, luck)
		local blocks: { OddsWindow.Block } = {}
		table.insert(
			blocks,
			{
				head = "Traits multiply",
				face = "star",
				color = Theme.Colors.pink,
				note = `A trait is rolled for each toy on show, and trait and size values multiply. {if luck.trait
						> 1
					then OddsWindow.lucky(luck.trait)
					else ""}`,
			}
		)
		return blocks
	end,
	-- the faces of this player's own dice, which better dice change
	dice = function(state)
		return DiceOdds.page(
			state,
			"claw",
			"before the claw goes down",
			`A slip knocks the claw one toy away, a chipped die takes {math.round(Economy.Drift.chipValue * 100)}% off the toy's worth, Pocket Gold adds {math.round(
				Economy.Drift.goldValue * 100
			)}%, and a magnet pulls the claw one toy back to your pick.`
		)
	end,
	parts = function()
		local cores = {}
		for i, info in Economy.ToyTiers do
			table.insert(
				cores,
				{
					name = `{info.rarity} Core`,
					percent = Economy.Tickets.chance[i] * 100,
					color = Rarity.Info[info.rarity].trim,
				}
			)
		end
		return {
			{
				id = "tickets",
				title = "Claw tickets",
				color = Color3.fromRGB(255, 92, 190),
				icon = "ticket",
				blocks = {
					{
						head = "Win free plays",
						note = `Bag a toy's *Core* for this chance of a claw ticket, a free play on your newest machine. One also arrives every {Economy.Tickets.every / 60} minutes you play ({Economy.Tickets.premium / 60} with Roblox Plus or Premium).`,
						lines = cores,
						icon = function(line)
							return `shard_{string.lower(string.match(line.name, "^%a+") :: string)}`
						end,
					},
				},
			},
		}
	end,
}

-- what PLAY does, for the stand's button as well as the window's
ClawMenu.offer = KIND.offer

function ClawMenu.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	return OddsWindow.panel(KIND, parent, compact, actions)
end

return ClawMenu
