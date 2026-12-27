-- Messages for talking, turning and moving the player.
local Client = script.Parent.Parent
local Map = require(Client.Map)
local Talk = require(Client.Talk)
local Teleport = require(Client.Teleport)

return {
	talk = Talk.show,
	talkEnd = Talk.finish,
	face = Map.face,
	warp = Teleport.leave,
	warped = Teleport.arrive,
} :: { [string]: (any) -> () }
