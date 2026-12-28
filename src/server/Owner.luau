-- Who the game obeys: one Roblox account, by its UserId. Roblox gives every account its own number and tells
-- the server who sent each message, so a name, a display name, a group rank, an attribute or anything a client
-- says never counts. Everything only the owner may do asks `Owner.is` on the server, at the moment it is done.
-- The code is public and that is fine: knowing the number does not make anyone that account.
local Players = game:GetService("Players")

local ID = 288851273 -- @Freezing_Shock, who also owns the group the game belongs to

local Owner = {}

function Owner.isId(userId: any): boolean
	return type(userId) == "number" and userId == ID
end

function Owner.is(player: any): boolean
	return typeof(player) == "Instance" and player:IsA("Player") and player.Parent == Players and Owner.isId(player.UserId)
end

return table.freeze(Owner)
