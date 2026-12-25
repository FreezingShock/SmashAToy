-- The bag worn, and which toy is on the pad.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local Tools = require(Shared.Tools)

local Server = script.Parent.Parent
local Buying = require(Server.Buying)
local Gear = require(Server.Gear)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)
local ToyPad = require(Server.ToyPad)

type Session = Sessions.Session

local toast = Sessions.toast
local toys = ToyList.byId

local Inventory = {}

local handlers: { [string]: (Session, any) -> () } = {}

handlers.equipBag = function(session, index)
	if type(index) ~= "number" or Buying.playing(session) then
		return
	end
	if Rules.equipBag(session.data, Economy, index) then
		Gear.wearBag(session)
		session.dirty = true
	elseif Rules.ownsBag(session.data, index) then
		toast(session.player, "That bag is too small for what you carry. Sell first.", "warn", { kind = "bagFull", bag = index })
	end
end

-- Puts a waiting toy on the pad, by its number (ToyPad.number); the toy on the pad takes its place in
-- the queue. Both move in one step, so a toy is always in exactly one place.
handlers.placeToy = function(session, number)
	if type(number) ~= "number" or Buying.playing(session) then
		return
	end
	local stash = session.data.stash
	local slot = nil
	for i, record in stash do
		if toys[record.id] and ToyPad.number(record) == number then
			slot = i
			break
		end
	end
	if not slot then
		return -- it is on the pad already, or smashed
	end
	local record, current = stash[slot], session.data.pad
	ToyPad.clear(session)
	if current then
		stash[slot] = current
	else
		table.remove(stash, slot)
	end
	ToyPad.set(session, toys[record.id], record.mult, record.removed, record.trait, record.size, number)
	ToyPad.deliver(session, 0.2)
	session.dirty = true
end

-- a weapon that was put away as too weak, taken back out in ITEMS: it stays on the hotbar from now on
handlers.keepTool = function(session, id)
	local tool = Tools.get(id)
	if tool and Rules.ownsTool(session.data, tool) then
		session.data.pinned[tool.id] = true
		session.dirty = true
	end
end

Inventory.handlers = handlers

return Inventory
