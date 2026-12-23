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

function Refit.all(session: Sessions.Session)
	Room.refresh(session)
	Room.refreshTrophies(session)
	ClawGame.stock(session, math.min(session.data.tier, #ToyList.byTier))
	ClawUpgrade.sign(session)
	DropGame.stock(session)
	DropUpgrade.sign(session)
	CannonGame.stock(session)
	CannonUpgrade.sign(session)
	for _, place in { session.player.Character, session.player:FindFirstChildOfClass("Backpack") } do
		for _, object in place and place:GetChildren() or {} do
			if object:IsA("Tool") and object:GetAttribute("SmashTool") then
				object:Destroy()
			end
		end
	end
	Gear.giveTools(session)
	Gear.wearBag(session)
	Crew.clear(session) -- the next step hires again from the save
	session.dirty = true
end

-- Does it `seconds` from now, or at the first `settle` before that: the player goes down to the rebirth
-- area first, and does not see the room change.
function Refit.later(session: Sessions.Session, seconds: number)
	session.refit = true
	task.delay(seconds, Refit.settle, session)
end

function Refit.settle(session: Sessions.Session)
	if session.refit and Sessions.all[session.player] == session then
		session.refit = false
		Refit.all(session)
	end
end

return Refit
