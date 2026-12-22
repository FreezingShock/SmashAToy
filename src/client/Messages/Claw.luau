-- Messages for the claw game and the machine's upgrade.
local Client = script.Parent.Parent
local ClawGame = require(Client.ClawGame)
local ClawUpgrade = require(Client.ClawUpgrade)

return {
	pit = ClawGame.setPit,
	aim = ClawGame.start,
	drift = ClawGame.onDrift,
	grab = ClawGame.onGrab,
	empty = ClawGame.onEmpty,
	result = ClawGame.onResult,
	cancel = ClawGame.leave,
	clawUpgrade = ClawUpgrade.start,
} :: { [string]: (any) -> () }
