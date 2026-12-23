-- What the crew made while the player was away (server/Away). It arrives during the title screen, so it
-- waits until the player stands in the game with nothing open. A short time away is only a line.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Client = script.Parent.Parent
local AwayWindow = require(Client.AwayWindow)
local Hud = require(Client.Hud)
local Panorama = require(Client.Panorama)
local Teleport = require(Client.Teleport)

local CALM, TICK = 0.8, 0.2 -- seconds the screen has to be clear first, and between two looks

AwayWindow.onCollect = function(report)
	Hud.sale(report.coins)
end

return {
	away = function(data)
		task.spawn(function()
			local clear = 0
			while clear < CALM do
				task.wait(TICK)
				clear += TICK
				if Panorama.active() or Teleport.active() or Hud.isPanelOpen() or not Hud.free() then
					clear = 0
				end
			end
			if data.seconds < Config.Workers.Away.Show then
				Hud.toast("Your crew kept smashing while you were away", "good", { kind = "away", amount = data.coins })
			else
				AwayWindow.set(data)
				Hud.open("away")
			end
		end)
	end,
} :: { [string]: (any) -> () }
