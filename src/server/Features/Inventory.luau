-- The bag worn, and moving toys between the pad and the queue.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)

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
	elseif index >= 1 and index <= session.data.upgrades.bag + 1 then
		toast(session.player, "That bag is too small for what you carry. Sell first.", "warn", { kind = "bagFull", bag = index })
	end
end

-- puts a toy from the inventory on the pad; the toy already there goes into its slot
handlers.placeToy = function(session, slot)
	if type(slot) ~= "number" or Buying.playing(session) then
		return
	end
	local record = session.data.stash[slot]
	if not record or not toys[record.id] then
		return
	end
	local current = session.data.pad
	ToyPad.clear(session)
	-- a fetched toy is a loan: it is never kept in the inventory
	if current and not current.stocked then
		session.data.stash[slot] = current
	else
		table.remove(session.data.stash, slot)
	end
	ToyPad.set(session, toys[record.id], record.mult, record.removed, record.trait, record.size)
	ToyPad.deliver(session, 0.2)
	session.held = false
	session.dirty = true
end

handlers.storeToy = function(session)
	local current = session.data.pad
	if Buying.playing(session) or not session.pad or not current then
		return
	end
	if current.stocked then
		ToyPad.clear(session)
		session.dirty = true
		return
	end
	if #session.data.stash >= Rules.StashMax then
		toast(session.player, "Smash a toy to make room.", "warn", { kind = "shelfFull" })
		return
	end
	table.insert(session.data.stash, current)
	ToyPad.clear(session)
	-- it goes to the back of the line; alone there, it stays until picked or another is won
	session.held = #session.data.stash == 1
	session.dirty = true
end

Inventory.handlers = handlers

return Inventory
