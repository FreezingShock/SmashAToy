-- The Toy Cannon and its upgrades, joined to the room and the player's screen.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Server = script.Parent.Parent
local CannonGame = require(Server.CannonGame)
local CannonUpgrade = require(Server.CannonUpgrade)
local ClawUpgrade = require(Server.ClawUpgrade)
local Reach = require(Server.Reach)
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
		near = Reach.near,
		alive = function(session: Session): boolean
			return Sessions.all[session.player] == session
		end,
	})
end

CannonFeature.handlers = {
	cannonPlay = function(session: Session)
		if not ClawUpgrade.busy(session) then
			Reach.show(session, session.plot.prompts.cannon.Parent :: BasePart, Config.Cannon.PlayRange)
			CannonGame.play(session)
		end
	end,
	cannonFire = function(session: Session, payload: any)
		local time = type(payload) == "table" and Sessions.pressTime(payload.time)
		if time then
			CannonGame.fire(session, time, payload.yaw, payload.held)
		end
	end,
	cannonRoll = function(session: Session)
		CannonGame.roll(session)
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
