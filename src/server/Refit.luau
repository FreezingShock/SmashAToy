-- Puts a player's whole room, tools and crew in step with their save after it changed all at once:
-- a rebirth, or Studio's test controls.
local Server = script.Parent
local CannonGame = require(Server.CannonGame)
local CannonUpgrade = require(Server.CannonUpgrade)
local ClawGame = require(Server.ClawGame)
local ClawUpgrade = require(Server.ClawUpgrade)
local Crew = require(Server.Crew)
local DropGame = require(Server.DropGame)
local DropUpgrade = require(Server.DropUpgrade)
local Gear = require(Server.Gear)
local Room = require(Server.Room)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)

local Refit = {}

local BEAT = 0.3 -- seconds between two parts of the room that `later` changes: a machine needs a few frames for its toys

-- One part of the room each, in this order. Each can wait for the one before it, and none needs the next.
local PARTS: { (Sessions.Session) -> () } = {
	Room.refresh,
	Room.refreshTrophies,
	function(session)
		ClawGame.stock(session, math.min(session.data.tier, #ToyList.byTier))
	end,
	ClawUpgrade.sign,
	DropGame.stock,
	DropUpgrade.sign,
	CannonGame.stock,
	CannonUpgrade.sign,
	function(session)
		for _, place in { session.player.Character, session.player:FindFirstChildOfClass("Backpack") } do
			for _, object in place and place:GetChildren() or {} do
				if object:IsA("Tool") and object:GetAttribute("SmashTool") then
					object:Destroy()
				end
			end
		end
		Gear.giveTools(session)
		Gear.wearBag(session)
	end,
	Crew.clear, -- the next step hires again from the save
}

local function from(session: Sessions.Session, first: number)
	for i = first, #PARTS do
		PARTS[i](session)
	end
	session.dirty = true
end

function Refit.all(session: Sessions.Session)
	session.refit = nil
	from(session, 1)
end

-- Starts `seconds` from now, and then changes one part of the room at a time: all of it at once is a
-- frame everybody feels. The player is down in the rebirth area and does not see any of it.
function Refit.later(session: Sessions.Session, seconds: number)
	session.refit = 1
	task.delay(seconds, function()
		while session.refit and Sessions.all[session.player] == session do
			local part = session.refit
			PARTS[part](session)
			session.refit = if part < #PARTS then part + 1 else nil
			session.dirty = true
			task.wait(BEAT)
		end
	end)
end

-- whatever is still missing of it, now: the player is on the way back, or has a new body
function Refit.settle(session: Sessions.Session)
	local part = session.refit
	if part and Sessions.all[session.player] == session then
		session.refit = nil
		from(session, part)
	end
end

return Refit
