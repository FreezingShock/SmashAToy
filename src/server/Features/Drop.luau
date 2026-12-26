-- Toy Drop and its upgrades, joined to the room and the player's screen.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Server = script.Parent.Parent
local ClawUpgrade = require(Server.ClawUpgrade)
local DropGame = require(Server.DropGame)
local DropUpgrade = require(Server.DropUpgrade)
local MachineUpgrade = require(Server.MachineUpgrade)
local Reach = require(Server.Reach)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)

type Session = Sessions.Session

local DropFeature = {}

local function alive(session: Session): boolean
	return Sessions.all[session.player] == session
end

function DropFeature.init()
	DropGame.init({
		toysByTier = ToyList.byTier,
		toys = ToyList.byId,
		send = Sessions.send,
		toast = Sessions.toast,
		near = Reach.near,
		alive = alive,
	})
	-- for the Toy Cannon's board as well
	MachineUpgrade.init({ send = Sessions.send, toast = Sessions.toast, alive = alive })
end

DropFeature.handlers = {
	dropPlay = function(session: Session)
		if not ClawUpgrade.busy(session) then
			Reach.show(session, session.plot.prompts.drop.Parent :: BasePart, Config.Drop.PlayRange)
			DropGame.play(session)
		end
	end,
	dropStop = function(session: Session, payload: any)
		local time = type(payload) == "table" and Sessions.pressTime(payload.time)
		if time then
			DropGame.stop(session, time)
		end
	end,
	dropLand = function(session: Session, payload: any)
		DropGame.land(session, type(payload) == "table" and payload.nudges)
	end,
	dropNoshow = function(session: Session)
		DropGame.refuse(session)
	end,
	dropReady = function(session: Session)
		DropGame.stock(session)
	end,
	dropUp = function(session: Session, target: any)
		DropUpgrade.buy(session, target)
	end,
} :: { [string]: (Session, any) -> () }

return DropFeature
