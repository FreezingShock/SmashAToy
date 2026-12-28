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
local Spectate = require(Server.Spectate)
local ToyPad = require(Server.ToyPad)

type Session = Sessions.Session

local send, toast, near = Sessions.send, Sessions.toast, Sessions.near

local Rebirth = {}

local REACH = 16 -- studs from the console
local SURE = 10 -- seconds the first press counts for
local AWAY = 5.5 -- seconds until the player is in the space room and the Arcade can be put back to its start
local SINK = 0.75 -- seconds until the body is moved: by then it has come apart on every screen
local UNDER = CFrame.new(21, -14, 0) -- where it waits, from the middle of the bay: under the floor, beside the shaft
local SHUT = 5 -- seconds from there until the doors have shut and the next toy may come: it would land on the open hatch
local OUT = CFrame.new(0, 3.5, 26) * CFrame.Angles(0, math.pi, 0) -- where it is put back: in front of the pad, facing the door

-- what a player may ask for while they are down there
local BELOW = { star = true, surface = true, setting = true, ready = true, admin = true }

function Rebirth.allows(kind: string): boolean
	return BELOW[kind] == true
end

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

-- everyone else sees the body come apart, and later come back together (client/Teleport)
local function tellOthers(player: Player, kind: string, payload: any)
	for other in Sessions.all do
		if other ~= player then
			send(other, kind, payload)
		end
	end
end

-- The player goes down to the rebirth area. The place itself is only on their own screen; here the
-- body waits under the floor until they ask to come back, die or leave.
local function goBelow(session: Session)
	local player = session.player
	local model, root = Sessions.character(player)
	if not model or not root then
		return
	end
	session.below = true
	root.Anchored = true
	send(player, "below", { at = session.plot.bayCFrame, room = session.plot.index })
	tellOthers(player, "warp", { who = player })
	task.delay(SINK, function()
		if session.below and model.Parent and Sessions.all[player] == session then
			model:PivotTo(session.plot.bayCFrame * UNDER)
		end
	end)
end

local handlers: { [string]: (Session, any) -> () } = {}

local function canGo(session: Session): boolean
	return not session.game and not session.below and not ClawUpgrade.busy(session)
		and near(session.player, session.plot.prompts.rebirth.Parent.Position, REACH)
end

-- the first press of the button; the second one is `rebirth`
handlers.rebirthAsk = function(session)
	session.rebirthAsked = if canGo(session) then os.clock() else nil
end

handlers.rebirth = function(session)
	local data, asked = session.data, session.rebirthAsked
	session.rebirthAsked = nil
	if not asked or os.clock() - asked > SURE or not canGo(session) then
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
	local pad = data.pad -- the toy on the pad goes with the other stored ones
	ToyPad.clear(session)
	data.pad = pad
	keepBought(data)
	local stars = Rules.rebirth(data, Economy, ToyPad.tierOf)
	session.dirty = true
	send(session.player, "rebirthed", { stars = stars, rebirths = data.rebirths })
	Spectate.moment(session, "rebirth", session.plot.padPosition, { rebirths = data.rebirths })
	goBelow(session)
	Refit.later(session, if session.below then AWAY else 0)
end

-- down to the tree again, without starting over; it is there from the first rebirth on
handlers.dive = function(session)
	if session.data.rebirths < 1 or not canGo(session) then
		return
	end
	Pickup.bank(session.player, session.data) -- nothing may lie on the pad when it opens
	session.dirty = true
	goBelow(session)
end

-- back up into the room
handlers.surface = function(session, how)
	if not session.below then
		return
	end
	session.below = false
	if how == "show" then
		session.feedAt = os.clock() + SHUT
	end
	Refit.settle(session)
	local player = session.player
	local model, root = Sessions.character(player)
	if not model or not root then
		return -- a new body is on its way
	end
	local at = session.plot.bayCFrame * OUT
	model:PivotTo(at)
	root.Anchored = false
	send(player, "surfaced", { at = at })
	tellOthers(player, "warped", { who = player, at = at, ok = true })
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
