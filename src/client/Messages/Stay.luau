-- The leaving offer. A game cannot see someone leaving, only Roblox's menu opening and shutting, so that
-- is when the server is asked (server/Features/Stay) and StayWindow plays.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent
local Hud = require(Client.Hud)
local Panorama = require(Client.Panorama)
local StayWindow = require(Client.StayWindow)
local Teleport = require(Client.Teleport)

local toServer = ReplicatedStorage:WaitForChild("ToServer") :: RemoteEvent

-- never over a game, a conversation, the title screen, a trip or another window
local function clear(): boolean
	return Hud.free() and not Hud.isPanelOpen() and not Panorama.active() and not Teleport.active()
end

GuiService.MenuOpened:Connect(function()
	if clear() then
		toServer:FireServer("stayAsk")
	end
end)

GuiService.MenuClosed:Connect(StayWindow.back)

return {
	stayOffer = function(offer)
		-- an open one is replaced: what it offered is gone
		if clear() or StayWindow.isOpen() then
			StayWindow.set(offer)
			Hud.open("leaving")
		end
	end,
	stayGiven = function(data)
		if data.kind == "smash" then
			Hud.closePanel() -- the toy bursting on the pad is the show
			Hud.toast("Smashed! Your parts are waiting on the pad.", "good", { kind = "stay" })
		elseif not StayWindow.won(data.toy) then
			Hud.toast(`Your free {data.toy.name} is waiting in your line!`, "good", { kind = "stay" })
		end
	end,
} :: { [string]: (any) -> () }
