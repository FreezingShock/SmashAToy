-- Toy Drop's upgrade board (MachineUpgrade has the buying and the animation).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Drop = require(Shared.Drop)
local Economy = require(Shared.Economy)
local Rarity = require(Shared.Rarity)
local DropGame = require(script.Parent.DropGame)
local MachineUpgrade = require(script.Parent.MachineUpgrade)
local World = require(script.Parent.World)

return MachineUpgrade.new({
	machine = "drop",
	name = "Toy Drop",
	notice = "capsule",
	here = function(data)
		return data.dropTier, data.dropStage
	end,
	path = function(data)
		return Drop.upgradePath(data, Economy)
	end,
	buy = function(data, index)
		return Drop.upgradeTo(data, Economy, index)
	end,
	bonus = function(step, percent)
		return if step.stage > 1 then `Toys +{percent}%, {Drop.litPegs(Economy, step.stage)} gold pegs` else `{Rarity.Order[step.tier]} toys`
	end,
	wait = function(data)
		return Rarity.Order[data.dropTier + 1]
	end,
	stock = DropGame.stock,
	board = World.setDropSign,
	empty = function(plot)
		World.skinDrop(plot, "Common", 1)
	end,
	fresh = { tier = 1, stage = 1 },
})
