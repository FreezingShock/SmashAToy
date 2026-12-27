-- What other players do nearby (server/Spectate), and whether anybody sees this one play.
local Client = script.Parent.Parent
local Peek = require(Client.Peek)
local Spectate = require(Client.Spectate)

return {
	show = Spectate.onShow,
	showToys = Spectate.onToys,
	showMoment = Spectate.onMoment,
	watched = function(data)
		Peek.watched(data.on)
	end,
} :: { [string]: (any) -> () }
