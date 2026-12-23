-- What the prompts on a room's machines and in the walk-in shops open.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cannon = require(ReplicatedStorage.Shared.Cannon)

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
		plot.prompts.claw.Triggered:Connect(function(player)
			local session = owner(player)
			if session and not session.game then
				send(player, "openMachine")
			end
		end)
		plot.prompts.clawUp.Triggered:Connect(function(player)
			local session = owner(player)
			if session and not session.game and not ClawUpgrade.busy(session) then
				send(player, "openClawPath") -- the window buys with "clawUp"
			end
		end)
		plot.prompts.drop.Triggered:Connect(function(player)
			local session = owner(player)
			if session and not session.game then
				send(player, "openDrop")
			end
		end)
		plot.prompts.dropUp.Triggered:Connect(function(player)
			local session = owner(player)
			if session and not session.game and not ClawUpgrade.busy(session) then
				send(player, "openDropPath") -- the window buys with "dropUp"
			end
		end)
		plot.prompts.cannon.Triggered:Connect(function(player)
			local session = owner(player)
			if session and not session.game then
				if Cannon.built(session.data) then
					send(player, "openCannon")
				else
					send(player, "openCannonPath") -- until it is built, the machine opens the board that builds it
				end
			end
		end)
		plot.prompts.cannonUp.Triggered:Connect(function(player)
			local session = owner(player)
			if session and not session.game and not ClawUpgrade.busy(session) then
				send(player, "openCannonPath") -- the window buys with "cannonUp"
			end
		end)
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
		for id, prompts in plot.gear do
			for reach, prompt in prompts do
				prompt.Triggered:Connect(function(player)
					local session = owner(player)
					if session then
						Upgrades.gear(session, id, reach :: any)
					end
				end)
			end
		end
	end

	-- the walk-in shops: the counter opens the buy screen, a stand opens it on that item
	for _, offer in hall.shopOffers do
		local message = if offer.kind == "bag" then "openBags" else "openTools"
		offer.prompt.Triggered:Connect(function(player)
			local session = sessions[player]
			if session and not session.game then
				send(player, message, { item = offer.item })
			end
		end)
	end
end

return Doors
