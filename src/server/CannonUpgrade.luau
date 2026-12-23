-- The Toy Cannon's upgrade board, whose first step builds the machine (MachineUpgrade has the buying and
-- the animation).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cannon = require(Shared.Cannon)
local Economy = require(Shared.Economy)
local Rarity = require(Shared.Rarity)
local CannonGame = require(script.Parent.CannonGame)
local MachineUpgrade = require(script.Parent.MachineUpgrade)
local World = require(script.Parent.World)

return MachineUpgrade.new({
	machine = "cannon",
	name = "Toy Cannon",
	notice = "fuse",
	here = function(data)
		return data.cannonTier, data.cannonStage
	end,
	path = function(data)
		return Cannon.upgradePath(data, Economy)
	end,
	buy = function(data, index)
		return Cannon.upgradeTo(data, Economy, index)
	end,
	bonus = function(step, percent)
		return if step.stage > 1 then `Toys +{percent}%` else `{Rarity.Order[step.tier]} toys, fast`
	end,
	wait = function(data)
		return Rarity.Order[math.max(data.cannonTier + 1, Economy.Cannon.needs)]
	end,
	stock = CannonGame.stock,
	board = World.setCannonSign,
	empty = function(plot)
		World.skinCannon(plot, nil, 0)
	end,
	fresh = { tier = 0, stage = 0 },
})
