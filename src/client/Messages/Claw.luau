-- Messages for the claw game, Toy Drop and the machines' upgrades.
local Client = script.Parent.Parent
local ClawGame = require(Client.ClawGame)
local ClawUpgrade = require(Client.ClawUpgrade)
local DropGame = require(Client.DropGame)

return {
	pit = ClawGame.setPit,
	aim = ClawGame.start,
	drift = ClawGame.onDrift,
	grab = ClawGame.onGrab,
	empty = ClawGame.onEmpty,
	-- the two machines share the win and the end of a game
	result = function(data)
		(if data.machine == "drop" then DropGame else ClawGame).onResult(data)
	end,
	cancel = function()
		ClawGame.leave()
		DropGame.leave()
	end,
	cups = DropGame.setCups,
	dropAim = DropGame.start,
	dropRolls = DropGame.onRolls,
	clawUpgrade = ClawUpgrade.start,
} :: { [string]: (any) -> () }
