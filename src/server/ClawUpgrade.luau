-- The claw machine's upgrades (MachineUpgrade has the buying and the animation).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Rarity = require(Shared.Rarity)
local Rules = require(Shared.Rules)
local ClawGame = require(script.Parent.ClawGame)
local MachineUpgrade = require(script.Parent.MachineUpgrade)
local World = require(script.Parent.World)

local host: MachineUpgrade.Host

local made = MachineUpgrade.new({
	machine = "claw",
	model = "machine",
	name = "claw machine",
	notice = "top",
	here = function(data)
		return data.tier, data.clawStage
	end,
	path = function(data)
		return Rules.clawPath(data, Economy)
	end,
	buy = function(data, index)
		return Rules.upgradeClawTo(data, Economy, index)
	end,
	wait = function()
		return nil
	end,
	stock = function(session)
		ClawGame.stock(session, session.data.tier)
		host.refresh(session)
	end,
	empty = function(plot)
		World.skinClaw(plot, Rarity.Order[1], 1)
	end,
})

local ClawUpgrade = { buy = made.buy, reset = made.reset, busy = MachineUpgrade.busy }

function ClawUpgrade.init(given: MachineUpgrade.Host)
	host = given
	MachineUpgrade.init(given)
end

return ClawUpgrade
