-- The statue and the leaderboard in the hall.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)

local Server = script.Parent
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)
local ToyView = require(Server.ToyView)
local Numbers = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Numbers"))

local sessions = Sessions.all
local toysByTier = ToyList.byTier

local HallShow = {}

function HallShow.open(plots: { any }, hall: any)
	-- the rarest toy in the game stands at the far end of the hall
	local tier = #toysByTier
	local toy = toysByTier[tier][1]
	local scale = Config.StatueSize / math.max(toy.grid[1], toy.grid[2], toy.grid[3])
	ToyView.new(hall.model, toy, hall.statue, scale, false)

	local function refreshLeaderboard()
		local rows = {}
		for player, session in sessions do
			table.insert(rows, { name = player.DisplayName, coins = session.data.coins })
		end
		table.sort(rows, function(a, b)
			return a.coins > b.coins
		end)
		local lines = {}
		for i, row in rows do
			table.insert(lines, `{i}. {row.name}   {Numbers.amount(row.coins)} coins`)
		end
		for _ = #rows + 1, #plots do
			table.insert(lines, "-")
		end
		hall.leaderboard.Text = table.concat(lines, "\n")
	end

	task.spawn(function()
		while true do
			refreshLeaderboard()
			task.wait(2)
		end
	end)
end

return HallShow
