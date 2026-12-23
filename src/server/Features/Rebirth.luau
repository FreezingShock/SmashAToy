-- Starting over for Stars, and buying upgrades with them. What a rebirth takes and keeps is
-- Rules.rebirth; the upgrades are shared/Prestige.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Prestige = require(Shared.Prestige)
local Rules = require(Shared.Rules)
local Store = require(Shared.Store)

local Server = script.Parent.Parent
local ClawUpgrade = require(Server.ClawUpgrade)
local Pickup = require(Server.Pickup)
local Refit = require(Server.Refit)
local Sales = require(Server.Sales)
local Sessions = require(Server.Sessions)
local ToyPad = require(Server.ToyPad)

type Session = Sessions.Session

local send, toast, near = Sessions.send, Sessions.toast, Sessions.near

local Rebirth = {}

local REACH = 40 -- studs from the middle of the pad

-- Weapons from products bought before the save kept a list of them. One that was swapped for coins
-- because the player already had it counts too: it was paid for.
local function keepBought(data: Rules.Data)
	for id in data.purchases do
		local item = Store.get(id)
		for _, content in if item then (Store.contents(item, {}, {})) else {} do
			if content.tool then
				data.kept[content.tool] = true
			end
		end
	end
end

local handlers: { [string]: (Session, any) -> () } = {}

handlers.rebirth = function(session)
	local data = session.data
	if session.game or ClawUpgrade.busy(session) or not near(session.player, session.plot.padPosition, REACH) then
		return
	end
	local ok, missing = Prestige.ready(data)
	if not ok then
		toast(session.player, if missing == "machine" then `Get the {Economy.ToyTiers[Prestige.Tier].rarity} claw machine first.` else "Earn more coins this run first.",
			"warn", { kind = "locked" })
		return
	end
	-- parts on the floor and in the bag count for this run
	Pickup.bank(session.player, data)
	Rules.sell(data, Economy, Sales.saleBonus(session))
	-- the toy on the pad goes with the other stored ones; one the Stocker fetched is not the player's
	local info = session.padInfo
	local pad = if info and not info.stocked then data.pad else nil
	ToyPad.clear(session)
	data.pad = pad
	keepBought(data)
	local stars = Rules.rebirth(data, Economy, ToyPad.tierOf)
	Refit.all(session)
	send(session.player, "rebirthed", { stars = stars, rebirths = data.rebirths })
end

-- one upgrade of the tree
handlers.star = function(session, id)
	if Prestige.buy(session.data, id) then
		session.dirty = true
		send(session.player, "star", { id = id })
	else
		send(session.player, "star", { no = true })
	end
end

Rebirth.handlers = handlers

return Rebirth
