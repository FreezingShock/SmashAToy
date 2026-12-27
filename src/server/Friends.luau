-- Who is friends with whom on this server. Roblox is asked in the background; until it answers, two players
-- count as strangers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rewards = require(ReplicatedStorage.Shared.Rewards)
local Sessions = require(script.Parent.Sessions)

local Friends = {}

local RETRY = 10 -- seconds after Roblox failed to answer
local LOOK = 60 -- seconds until a "no" is asked again: they may have become friends here

local answers: { [Player]: { [number]: boolean } } = setmetatable({} :: any, { __mode = "k" })

function Friends.are(player: Player, other: Player): boolean
	local known = answers[player]
	if not known then
		known = {}
		answers[player] = known
	end
	if known[other.UserId] == nil then
		known[other.UserId] = false
		task.spawn(function()
			local ok, yes = pcall(function()
				return (player :: any):IsFriendsWithAsync(other.UserId)
			end)
			if ok and yes == true then
				known[other.UserId] = true
			else
				task.wait(if ok then LOOK else RETRY)
				known[other.UserId] = nil
			end
		end)
	end
	return known[other.UserId] == true
end

-- ask again now
function Friends.forget(player: Player, other: Player)
	if answers[player] then
		answers[player][other.UserId] = nil
	end
end

-- the friends playing on this server now
function Friends.here(player: Player): { Player }
	local list = {}
	for other in Sessions.all do
		if other ~= player and Friends.are(player, other) then
			table.insert(list, other)
		end
	end
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	return list
end

-- more from every sale for playing with them
function Friends.bonus(player: Player): number
	return Rewards.friendBonus(#Friends.here(player))
end

return Friends
