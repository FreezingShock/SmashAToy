-- What coins buy in UPGRADES: gear, weapons and their levels, the room.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ArcadeStages = require(Shared.ArcadeStages)
local Bags = require(Shared.Bags)
local Builds = require(Shared.Builds)
local DiceKinds = require(Shared.DiceKinds)
local Economy = require(Shared.Economy)
local Keepers = require(Shared.Keepers)
local ShopBuy = require(Shared.ShopBuy)
local Rooms = require(Shared.Rooms)
local Rules = require(Shared.Rules)
local Tools = require(Shared.Tools)

local Server = script.Parent.Parent
local Buying = require(Server.Buying)
local ClawGame = require(Server.ClawGame)
local ClawUpgrade = require(Server.ClawUpgrade)
local Gear = require(Server.Gear)
local Inventory = require(Server.Features.Inventory)
local Room = require(Server.Room)
local Sessions = require(Server.Sessions)
local ToyPad = require(Server.ToyPad)

type Session = Sessions.Session

local send, toast = Sessions.send, Sessions.toast

local Upgrades = {}

-- The one way gear is bought, from the menu or from where it stands in the Arcade.
function Upgrades.gear(session: Session, key: string, reach: Rules.Reach)
	if not Economy.Upgrades[key] or Buying.playing(session) or not Builds.has(session.data, Builds.Gear[key]) then
		return
	end
	if Buying.climb(session, "gear", key, Rules.gearStep(session.data, Economy, key), reach) and key == "bag" then
		Gear.wearBag(session)
	end
end

local handlers: { [string]: (Session, any) -> () } = {}

handlers.buy = function(session, payload)
	local key, reach = Buying.wanted(payload)
	if key then
		Upgrades.gear(session, key, reach)
	end
end

handlers.upgradeTool = function(session, payload)
	local id, reach = Buying.wanted(payload)
	local tool = Tools.get(id)
	if not tool or not Rules.ownsTool(session.data, tool) or Buying.playing(session) then
		return
	end
	local _, changed = Buying.climb(session, "weapon", tool.id, Rules.weaponStep(session.data, Economy, tool.id), reach)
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

-- a part of the Arcade, one stage up; every screen sees the room change (client/ArcadeShow)
handlers.upgradeArcade = function(session, id)
	local part = ArcadeStages.get(id)
	if not part or Buying.playing(session) or not ArcadeStages.open(session.data, part.id) then
		return
	end
	Buying.climb(session, "arcade", part.id, Rules.arcadeStep(session.data, part.id), "one")
end

handlers.expand = function(session)
	if not Economy.RoomExpansions.open or session.game or ClawUpgrade.busy(session) then
		return
	end
	if Rules.expand(session.data, Economy) then
		Room.refresh(session)
		Room.refreshTrophies(session)
		ClawGame.stock(session) -- the machine moved with the wall
		send(session.player, "bought", { key = "room" })
		local width, depth = Rooms.size(session.data.expansion)
		toast(session.player, `Arcade expanded to {width} x {depth}!`, "good", { kind = "room" })
		session.dirty = true
	else
		Buying.short(session, Rules.expansionCost(session.data, Economy))
	end
end

-- the next kind of dice, or one more to roll
local function dice(session: Session, what: string)
	if Buying.playing(session) then
		return
	end
	if not Rules.buyDice(session.data, Economy, what) then
		Buying.short(session, Rules.diceCost(session.data, Economy, what))
		return
	end
	Room.refresh(session) -- they lie on the Workbench
	session.dirty = true
	send(session.player, "bought", { key = "dice", id = what })
	toast(session.player, if what == "kind" then `{DiceKinds.get(session.data.diceKind).name} dice are yours!` else `You roll {session.data.diceCount} dice now!`, "good", { kind = "claw" })
end

handlers.buyDice = function(session)
	dice(session, "kind")
end

handlers.buyDie = function(session)
	dice(session, "slot")
end

-- which owned kind is rolled
handlers.wearDice = function(session, kind)
	if type(kind) == "number" and kind % 1 == 0 and kind >= 1 and kind <= session.data.diceKind and not Buying.playing(session) then
		session.data.diceWorn = kind
		Room.refresh(session)
		session.dirty = true
	end
end

-- a Keeper: paid for once, and out on the pad at once
handlers.buyKeeper = function(session, id)
	local keeper = Keepers.get(id)
	if not keeper or session.data.keepers[keeper.id] or Buying.playing(session) then
		return
	end
	if not Keepers.buy(session.data, Economy, keeper.id) then
		Buying.short(session, Economy.Keepers.cost[keeper.id])
		return
	end
	ToyPad.changeKeeper(session, keeper.id)
	session.dirty = true
	send(session.player, "bought", { key = "keeper", id = keeper.id })
	toast(session.player, `{keeper.name} is yours to keep!`, "good", { kind = "keeper", toy = keeper.id })
end

-- which one stands on the pad; "" puts it away
handlers.putKeeper = function(session, id)
	if type(id) == "string" and not Buying.playing(session) then
		ToyPad.changeKeeper(session, id)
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

-- A walk-in shop's stand or BUY MAX station was pressed. `id` is nil at the station; `max` is the second
-- button. Nothing is bought that the card could not have shown: the sums are ShopBuy's.
function Upgrades.shop(session: Session, kind: string, id: string?, max: boolean)
	if Buying.playing(session) then
		return
	end
	local data = session.data
	if kind == "tool" then
		if not id then
			local list, _, cheapest = ShopBuy.maxWeapons(data)
			if #list == 0 then
				Buying.short(session, cheapest)
				return
			end
			for _, tool in list do
				Rules.buyTool(data, tool)
			end
			Gear.giveTools(session)
			send(session.player, "bought", { key = "tool", tool = list[#list].id })
			toast(session.player, if #list == 1 then `{list[1].name} unlocked!` else `{#list} new weapons!`, "good", { kind = "tool", tool = list[#list].id })
			session.dirty = true
			return
		end
		local tool = Tools.get(id)
		if not tool then
			return
		end
		if not Rules.ownsTool(data, tool) then
			handlers.buyTool(session, id)
			-- BUY MAX: the levels too, as far as the coins that are left go
			local view = if max and Rules.ownsTool(data, tool) then ShopBuy.item(data, kind, id) else nil
			if view and view.max and (view.max.count or 0) > 0 then
				handlers.upgradeTool(session, { id = id, all = true })
			end
		else
			handlers.upgradeTool(session, if max then { id = id, all = true } else id)
		end
		return
	end
	local owned = ShopBuy.bagsOwned(data)
	local target: number? = nil
	for _, bag in Bags.All do
		if bag.id == id then
			target = bag.index
		end
	end
	if id and not max and target then
		if Rules.ownsBag(data, target) then
			Inventory.handlers.equipBag(session, target)
			return
		elseif target > #Bags.List then
			toast(session.player, "That one comes from the Robux shop.", "warn")
			return
		end
	end
	if not Builds.has(data, Builds.Gear.bag) then
		toast(session.player, "Build the Bags stand in your Arcade first.", "warn")
		return
	end
	if owned >= #Bags.List then
		toast(session.player, "Every bag is already yours.", "warn")
		return
	end
	local step = Rules.gearStep(data, Economy, "bag")
	if not max and target then
		-- every bag up to this one, or none: a half-way buy would not be what the card said
		local total, real, last = 0, step.cost, target - 2
		for level = step.level, last do
			total += real(level) or 0
		end
		if total > data.coins then
			Buying.short(session, total)
			return
		end
		step.cost = function(level)
			return if level <= last then real(level) else nil
		end
	end
	if Buying.climb(session, "gear", "bag", step, "all") then
		Gear.wearBag(session)
	end
end

Upgrades.handlers = handlers

return Upgrades
