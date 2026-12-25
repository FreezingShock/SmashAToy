-- A returning player (server/Away): the WELCOME BACK card, or a line for a crew's short absence. It arrives
-- during the title screen, so it takes its turn with what else opens on joining (Arrivals). However the card
-- is shut, the server is told once, and only then does it pay.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local toServer = ReplicatedStorage:WaitForChild("ToServer") :: RemoteEvent

local Client = script.Parent.Parent
local Arrivals = require(Client.Arrivals)
local AwayWindow = require(Client.AwayWindow)
local Hud = require(Client.Hud)

local TICK = 0.2 -- seconds between two looks at whether the card is still up
local PAY = 3 -- seconds to wait for the pay to show in the state, at most

local waiting = false

AwayWindow.onCollect = function(report)
	if not waiting then
		return
	end
	waiting = false
	local before = Hud.coins()
	if report.coins > 0 then
		Hud.holdCoins() -- or the pay rolls into the counter before its coins do
	end
	toServer:FireServer("welcomeDone")
	if report.coins > 0 then
		-- into the counter once whatever else opens on joining is done too
		Arrivals.after(function()
			task.spawn(function()
				-- the sale needs the total that already holds the pay: without it the counter adds the pay again
				local left = PAY
				while Hud.coins() == before and left > 0 do
					task.wait(TICK)
					left -= TICK
				end
				if Hud.coins() ~= before then -- else it was paid before the card shut, and is counted already
					Hud.sale(report.coins, Hud.coins())
				end
				Hud.releaseCoins() -- nothing was thrown: the counter shows the total
			end)
		end)
	end
end

return {
	away = function(data)
		if not data.card then
			-- a crew's short absence is only a line
			Arrivals.after(function()
				Hud.toast("Your crew kept smashing while you were away", "good", { kind = "away", amount = data.coins })
			end)
			return
		end
		waiting = true
		Arrivals.put("welcome", 1, function()
			AwayWindow.set(data)
			Hud.open("away")
			task.spawn(function()
				while waiting and Hud.isPanelOpen() do -- a gamepad's B shuts it too
					task.wait(TICK)
				end
				AwayWindow.onCollect(data)
			end)
		end)
	end,
} :: { [string]: (any) -> () }
