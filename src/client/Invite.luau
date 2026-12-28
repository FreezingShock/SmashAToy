-- Roblox's own window for inviting friends to this server. Roblox decides who may use it; what an invite is
-- worth is decided by the server (Features/Rewards).
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

local Invite = {}

local asking = false

-- `warn` says why nothing opened
function Invite.open(warn: (string) -> ())
	if asking then
		return
	end
	asking = true
	task.spawn(function()
		local player = Players.LocalPlayer
		local asked, can = pcall(function()
			return (SocialService :: any):CanSendGameInviteAsync(player)
		end)
		local shown = asked and can and pcall(function()
			(SocialService :: any):PromptGameInvite(player)
		end)
		asking = false
		if not shown then
			warn("Roblox can't send invites from here right now.")
		end
	end)
end

return Invite
