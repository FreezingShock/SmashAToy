-- What coins buy in UPGRADES: gear, weapons and their levels, the room.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Rooms = require(Shared.Rooms)
local Rules = require(Shared.Rules)
local Tools = require(Shared.Tools)

local Server = script.Parent.Parent
local Buying = require(Server.Buying)
local ClawGame = require(Server.ClawGame)
local ClawUpgrade = require(Server.ClawUpgrade)
local Gear = require(Server.Gear)
local Room = require(Server.Room)
local Sessions = require(Server.Sessions)

type Session = Sessions.Session

local send, toast = Sessions.send, Sessions.toast

local Upgrades = {}

local handlers: { [string]: (Session, any) -> () } = {}

handlers.buy = function(session, payload)
	local key, toTier = Buying.wanted(payload)
	if not key or not Economy.Upgrades[key] or Buying.playing(session) then
		return
	end
	if Buying.climb(session, "gear", key, Rules.gearStep(session.data, Economy, key), toTier) and key == "bag" then
		Gear.wearBag(session)
	end
end

handlers.upgradeTool = function(session, payload)
	local id, toTier = Buying.wanted(payload)
	local tool = Tools.get(id)
	if not tool or not Rules.ownsTool(session.data, tool) or Buying.playing(session) then
		return
	end
	local _, changed = Buying.climb(session, "weapon", tool.id, Rules.weaponStep(session.data, Economy, tool.id), toTier)
	if changed then
		Gear.remakeTool(session, tool)
	end
end

-- the sign's window: a step's index on the claw path, one ahead or many
handlers.clawUp = function(session, index)
	if type(index) == "number" then
		ClawUpgrade.buy(session, index)
	end
end

handlers.expand = function(session)
	if not Economy.RoomExpansions.open or session.game or ClawUpgrade.busy(session) then
		return
	end
	if Rules.expand(session.data, Economy) then
		Room.refresh(session)
		Room.refreshTrophies(session)
		ClawGame.stock(session, session.pitTier) -- the machine moved with the wall
		send(session.player, "bought", { key = "room" })
		local width, depth = Rooms.size(session.data.expansion)
		toast(session.player, `Arcade expanded to {width} x {depth}!`, "good", { kind = "room" })
		session.dirty = true
	else
		Buying.short(session, Rules.expansionCost(session.data, Economy))
	end
end

handlers.buyTool = function(session, id)
	local tool = Tools.get(id)
	if not tool or session.game or Rules.ownsTool(session.data, tool) then
		return
	end
	if Rules.buyTool(session.data, tool) then
		Gear.giveTools(session)
		send(session.player, "bought", { key = "tool", tool = tool.id })
		toast(session.player, `{tool.name} unlocked!`, "good", { kind = "tool", tool = tool.id })
		session.dirty = true
	else
		Buying.short(session, tool.cost)
	end
end

Upgrades.handlers = handlers

return Upgrades
