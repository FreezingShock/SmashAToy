-- The fuse counter, left of the capsules once the Toy Cannon is built: how many rounds the player has.
local PlayCounter = require(script.Parent.PlayCounter)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)

return PlayCounter.new({
	name = "Fuses",
	icon = "fuse",
	color = Theme.Colors.orange,
	tip = Tips.fuse,
	dots = 0,
	place = 2,
	read = function(state)
		return state.fuses or 0, 0, (state.cannonTier or 0) > 0
	end,
})
