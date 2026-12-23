-- The Toy Cannon and its upgrade board, joined to the room and the player's screen.
local Server = script.Parent.Parent
local CannonGame = require(Server.CannonGame)
local CannonUpgrade = require(Server.CannonUpgrade)
local ClawUpgrade = require(Server.ClawUpgrade)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)

type Session = Sessions.Session

local CannonFeature = {}

function CannonFeature.init()
	CannonGame.init({
		toysByTier = ToyList.byTier,
		toys = ToyList.byId,
		send = Sessions.send,
		toast = Sessions.toast,
		near = Sessions.near,
		alive = function(session: Session): boolean
			return Sessions.all[session.player] == session
		end,
	})
end

CannonFeature.handlers = {
	cannonPlay = function(session: Session)
		if not ClawUpgrade.busy(session) then
			CannonGame.play(session)
		end
	end,
	cannonFire = function(session: Session, payload: any)
		local time = type(payload) == "table" and Sessions.pressTime(payload.time)
		if time then
			CannonGame.fire(session, time, payload.yaw, payload.held)
		end
	end,
	cannonNoshow = function(session: Session)
		CannonGame.refuse(session)
	end,
	cannonReady = function(session: Session)
		CannonGame.stock(session)
	end,
	cannonUp = function(session: Session, target: any)
		CannonUpgrade.buy(session, target)
	end,
} :: { [string]: (Session, any) -> () }

return CannonFeature
