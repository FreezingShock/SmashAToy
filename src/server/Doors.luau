-- What the prompts on a room's machines and in the walk-in shops open.
local Server = script.Parent
local CannonUpgrade = require(Server.CannonUpgrade)
local ClawUpgrade = require(Server.ClawUpgrade)
local Conveyor = require(Server.Conveyor)
local DropUpgrade = require(Server.DropUpgrade)
local Sales = require(Server.Sales)
local Sessions = require(Server.Sessions)
local ToyPad = require(Server.ToyPad)
local Upgrades = require(Server.Features.Upgrades)
local World = require(Server.World)

type Session = Sessions.Session

local sessions, send = Sessions.all, Sessions.send

local Doors = {}

function Doors.open(plots: { World.Plot }, hall: any)
	-- what each room's prompts do
	for _, plot in plots do
		ClawUpgrade.reset(plot)
		DropUpgrade.reset(plot)
		CannonUpgrade.reset(plot)
		local function owner(player: Player): Session?
			local session = sessions[player]
			return if session and session.plot == plot then session else nil
		end
		Conveyor.onPick(plot, function(player, record)
			local session = owner(player)
			if session then
				ToyPad.sendNext(session, record)
			end
		end)
		plot.prompts.sell.Triggered:Connect(function(player)
			local session = owner(player)
			if session then
				Sales.sell(session, (plot.prompts.sell.Parent :: BasePart).Position)
			end
		end)
		-- a play stand: its first button plays at once, its second opens the machine's ODDS window
		for play, message in { claw = "openMachine", drop = "openDrop", cannon = "openCannon" } do
			plot.prompts[play].Triggered:Connect(function(player)
				local session = owner(player)
				if session and not session.game then
					send(player, "playStand", { play = play })
				end
			end)
			plot.prompts[play .. "Odds"].Triggered:Connect(function(player)
				local session = owner(player)
				if session and not session.game then
					send(player, message) -- the cannon's stand is only there once it is built
				end
			end)
		end
		plot.prompts.chute.Triggered:Connect(function(player)
			local session = owner(player)
			if session and not session.game then
				send(player, "openChute")
			end
		end)
		plot.prompts.shop.Triggered:Connect(function(player)
			local session = owner(player)
			if session and not session.game then
				send(player, "openUpgrades")
			end
		end)
		plot.prompts.blueprint.Triggered:Connect(function(player)
			local session = owner(player)
			if session and not session.game then
				send(player, "openArcade")
			end
		end)
		plot.prompts.keepers.Triggered:Connect(function(player)
			local session = owner(player)
			if session and not session.game then
				send(player, "openKeepers")
			end
		end)
		plot.prompts.rebirth.Triggered:Connect(function(player)
			local session = owner(player)
			if session and not session.game and not session.below then
				send(player, "openRebirth")
			end
		end)
	end

	-- the walk-in shops: the counter opens the buy screen; a stand and the BUY MAX station buy right there
	for _, offer in hall.shopOffers do
		offer.prompt.Triggered:Connect(function(player)
			local session = sessions[player]
			if not session or session.game then
				return
			end
			if offer.action then
				Upgrades.shop(session, offer.kind, offer.item, offer.action == "max")
			else
				send(player, if offer.kind == "bag" then "openBags" else "openTools", {})
			end
		end)
	end
end

return Doors
