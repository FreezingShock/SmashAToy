-- Tells the chat what goes on in the arcade: the welcome, who comes and goes, rebirths and a tip now and then.
-- Everything here is seen by this player's own client, so no message travels between players.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChatNews = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ChatNews"))

local Device = require(script.Parent.Device)
local Chat = require(script.Parent.Chat)

local ChatFeed = {}

local greeted = false
local nextTip = 0

local function nameOf(player: Player): string
	return if player.DisplayName ~= "" then player.DisplayName else player.Name
end

-- the play screen is up for the first time; `back` for somebody who has played before
function ChatFeed.greet(back: boolean)
	if greeted then
		return
	end
	greeted = true
	Chat.news("welcome", ChatNews.welcome(nameOf(Players.LocalPlayer), back), { name = nameOf(Players.LocalPlayer), back = back })
end

local function watch(player: Player)
	-- the server sets it once their save is there, and only then counts up
	local before: number? = player:GetAttribute("Rebirth")
	player:GetAttributeChangedSignal("Rebirth"):Connect(function()
		local now = player:GetAttribute("Rebirth")
		if before and now == before + 1 then
			Chat.news("rebirth", ChatNews.rebirth(nameOf(player), now), { name = nameOf(player), count = now })
		end
		before = now
	end)
end

function ChatFeed.start()
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(function(player)
		watch(player)
		if player ~= Players.LocalPlayer then
			Chat.news("join", ChatNews.joined(nameOf(player)), { name = nameOf(player) })
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if player ~= Players.LocalPlayer then
			Chat.news("leave", ChatNews.left(nameOf(player)), { name = nameOf(player) })
		end
	end)
	task.spawn(function()
		while true do
			task.wait(ChatNews.TipSeconds)
			if greeted and Chat.quietFor() >= ChatNews.QuietSeconds then
				local tips = ChatNews.tips(Device.current() == "touch")
				Chat.news("tip", tips[nextTip % #tips + 1])
				nextTip += 1
			end
		end
	end)
end

return ChatFeed
