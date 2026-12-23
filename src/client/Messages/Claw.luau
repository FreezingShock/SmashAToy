-- Messages for the claw game, Toy Drop, the Toy Cannon and the machines' upgrades.
local Client = script.Parent.Parent
local CannonGame = require(Client.CannonGame)
local ClawGame = require(Client.ClawGame)
local ClawUpgrade = require(Client.ClawUpgrade)
local DropGame = require(Client.DropGame)

return {
	pit = ClawGame.setPit,
	aim = ClawGame.start,
	drift = ClawGame.onDrift,
	grab = ClawGame.onGrab,
	empty = ClawGame.onEmpty,
	-- the machines share the win and the end of a game
	result = function(data)
		(if data.machine == "drop" then DropGame elseif data.machine == "cannon" then CannonGame else ClawGame).onResult(data)
	end,
	cancel = function()
		ClawGame.leave()
		DropGame.leave()
		CannonGame.leave()
	end,
	cups = DropGame.setCups,
	dropAim = DropGame.start,
	dropRolls = DropGame.onRolls,
	cannonToys = CannonGame.setToys,
	cannonAim = CannonGame.start,
	clawUpgrade = ClawUpgrade.start,
} :: { [string]: (any) -> () }
