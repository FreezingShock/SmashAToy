-- The Toy Cannon's upgrades once its button has built it (MachineUpgrade has the buying and the
-- animation, BuildPads the button).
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
	model = "cannon",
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
	wait = function(data)
		return Rarity.Order[math.max(data.cannonTier + 1, Economy.Cannon.needs)]
	end,
	stock = CannonGame.stock,
	empty = function(plot)
		World.skinCannon(plot, Rarity.Order[Cannon.First], 1)
	end,
})
