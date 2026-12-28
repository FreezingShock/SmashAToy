-- The capsule counter: how many drops of Toy Drop the player has, and a dot for every toy smashed toward
-- the next one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Builds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Builds"))
local Economy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Economy"))
local PlayCounter = require(script.Parent.PlayCounter)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)

return PlayCounter.new({
	name = "Capsules",
	icon = "capsule",
	title = "CAPSULES",
	face = "pink",
	color = Theme.Colors.pink,
	tip = Tips.capsule,
	dots = Economy.Drop.every,
	place = 1,
	read = function(state)
		-- not before there is a Toy Drop to use them on
		return state.capsules or 0, state.capsuleToys or 0, Builds.has(state, "drop")
	end,
})
