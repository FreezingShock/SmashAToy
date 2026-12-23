-- A timed reward was opened, with what was in it (server/Features/Rewards).
local RewardsWindow = require(script.Parent.Parent.RewardsWindow)

return {
	rewardOpened = function(data)
		RewardsWindow.opened(data.id, data.rows)
	end,
} :: { [string]: (any) -> () }
