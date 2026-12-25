-- The seven daily chests: one that was opened, with what was in it (server/Features/Rewards), and the window that
-- comes up by itself on joining while today's is still shut.
local Client = script.Parent.Parent
local Arrivals = require(Client.Arrivals)
local DailyWindow = require(Client.DailyWindow)
local Hud = require(Client.Hud)

local asked = false -- it comes once a visit
local ready = false

DailyWindow.onState = function(state)
	ready = state.rewards ~= nil and state.rewards.daily ~= nil and state.rewards.daily.ready
	if ready then
		DailyWindow.warm(state.rewards.daily)
	end
	-- WELCOME BACK goes first, and the server may still be working out whether there is one
	if asked or state.greeting then
		return
	end
	asked = true
	-- Not for somebody who has never sold a toy: their first minutes are for smashing one, and the badge on REWARDS
	-- says the chest is there.
	if ready and state.sold then
		Arrivals.put("daily", 2, function()
			if ready then -- not opened meanwhile, from REWARDS
				Hud.open("daily")
			end
		end)
	end
end

return {
	dailyOpened = DailyWindow.opened,
} :: { [string]: (any) -> () }
