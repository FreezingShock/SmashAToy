-- Messages for the claw game, Toy Drop, the Toy Cannon, the Worker Chute and the machines' upgrades.
local Client = script.Parent.Parent
local CannonGame = require(Client.CannonGame)
local ChuteGame = require(Client.ChuteGame)
local ClawGame = require(Client.ClawGame)
local ClawUpgrade = require(Client.ClawUpgrade)
local DropGame = require(Client.DropGame)
local PlayStand = require(Client.PlayStand)

return {
	pit = ClawGame.setPit,
	aim = function(data)
		if data.ticket then
			PlayStand.feed("tickets")
		end
		ClawGame.start(data)
	end,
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
		ChuteGame.leave()
	end,
	cups = DropGame.setCups,
	dropAim = function(data)
		PlayStand.feed("capsules")
		DropGame.start(data)
	end,
	dropRolls = DropGame.onRolls,
	cannonToys = CannonGame.setToys,
	cannonAim = function(data)
		PlayStand.feed("fuses")
		CannonGame.start(data)
	end,
	rideFloor = ChuteGame.onFloor,
	rideDone = ChuteGame.onDone,
	clawUpgrade = ClawUpgrade.start,
} :: { [string]: (any) -> () }
