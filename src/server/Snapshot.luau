-- The state the screen draws from, sent whenever a session is dirty.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bags = require(Shared.Bags)
local Breaking = require(Shared.Breaking)
local Codex = require(Shared.Codex)
local Config = require(Shared.Config)
local Pool = require(Shared.Pool)
local Economy = require(Shared.Economy)
local Layout = require(Shared.MapLayout)
local Loadout = require(Shared.Loadout)
local Rules = require(Shared.Rules)
local StateDelta = require(Shared.StateDelta)
local Welcome = require(Shared.Welcome)

local Server = script.Parent
local Checkout = require(Server.Checkout)
local ClawGame = require(Server.ClawGame)
local Conveyor = require(Server.Conveyor)
local InstantSell = require(Server.InstantSell)
local Rewards = require(Server.Features.Rewards)
local KeeperShelf = require(Server.KeeperShelf)
local Loose = require(Server.Loose)
local PlayPrompts = require(Server.PlayPrompts)
local Npcs = require(Server.Npcs)
local Sales = require(Server.Sales)
local Sessions = require(Server.Sessions)
local Tickets = require(Server.Tickets)
local ToyList = require(Server.ToyList)
local ToyPad = require(Server.ToyPad)
local World = require(Server.World)
local UpgradeStand = require(Server.UpgradeStand)

type Session = Sessions.Session

local send, toast = Sessions.send, Sessions.toast
local toys, toysByTier, toyVoxels, book = ToyList.byId, ToyList.byTier, ToyList.voxels, ToyList.book

local Snapshot = {}

function Snapshot.send(session: Session)
	local data = session.data
	local prize = Codex.payToys(data, book)
	if prize > 0 then
		Rules.earn(data, prize)
		toast(session.player, "Toy set reward", "good", { kind = "prize", amount = prize })
	end
	local waiting = Codex.waiting(data, book)
	if waiting > session.waiting then
		toast(session.player, "Set reward ready! Claim it in your BOOK.", "good", { kind = "reward" })
	end
	session.waiting = waiting
	local stats, costs = {}, {}
	for key, upgrade in Economy.Upgrades do
		local level = (data.upgrades :: any)[key]
		stats[key] = Rules.stat(data, Economy, key)
		costs[key] = { level = level, max = #upgrade.cost, cost = Rules.nextCost(data, Economy, key) }
	end
	-- the room is bought beside the upgrades, but saved on its own
	if Economy.RoomExpansions.open then
		costs.room = { level = data.expansion, max = #Economy.RoomExpansions.cost, cost = Rules.expansionCost(data, Economy) }
	end
	local tiers = {}
	for i, info in Economy.ToyTiers do
		local names = {}
		for _, toy in toysByTier[i] do
			table.insert(names, { id = toy.id, name = toy.name, won = data.won[toy.id] or 0, bonus = Economy.ToyBonus[toy.rarity] })
		end
		local fee, ticket = Rules.playFee(data, Economy, i)
		tiers[i] = { rarity = info.rarity, value = info.value, stage = Rules.clawStage(data, Economy, i),
			playCost = fee or Pool.price(Economy, i, Rules.clawStage(data, Economy, i)), ticket = ticket, toys = names }
	end
	-- the rarities past Divine, tiers 8 and on: their toys, apart from the machines' `tiers`
	local beyond = {}
	for i, info in Economy.Beyond do
		local names = {}
		for _, toy in toysByTier[#Economy.ToyTiers + i] do
			table.insert(names, { id = toy.id, name = toy.name, won = data.won[toy.id] or 0, bonus = Economy.ToyBonus[toy.rarity] })
		end
		beyond[i] = { rarity = info.rarity, value = info.value, rebirths = info.rebirths, toys = names }
	end
	local looseVoxels, looseCore = Loose.left(session.player, session.plot.padPosition)
	local stash = {}
	for i, record in data.stash do
		local toy = toys[record.id]
		-- a toy that is no longer in the game keeps its slot in the save, but cannot be shown
		if toy then
			table.insert(stash, {
				slot = i,
				number = ToyPad.number(record),
				id = toy.id,
				name = toy.name,
				rarity = toy.rarity,
				power = Breaking.power(toy, Config.Rarity[toy.rarity].tier, record.trait, record.size)
					* Pool.ease(Economy, Config.Rarity[toy.rarity].tier, data.tier),
				mult = record.mult,
				trait = record.trait,
				size = record.size,
				total = toyVoxels[toy.id],
				left = math.clamp(1 - record.removed / toyVoxels[toy.id], 0, 1),
			})
		end
	end
	Conveyor.show(session.plot, data.stash, toys, session.from, session.fromRecord)
	PlayPrompts.price(session.plot.prompts, data)
	UpgradeStand.price(session.plot.model, data)
	-- the bags that are not bought with coins, by id: what each holds for this player, and whether it is theirs
	local special = {}
	for _, bag in Bags.Special do
		special[bag.id] = { owned = Rules.ownsBag(data, bag.index), room = Rules.bagRoom(data, Economy, bag.index) }
	end
	local worn = Rules.equippedBag(data)
	local sellRate = Rules.sellMultiplier(data, Economy, Sales.saleBonus(session))
	session.resting, session.strongest = Loadout.rest(data, session.resting)
	local state = {
		coins = data.coins,
		tickets = data.tickets,
		ticketLeft = math.max(0, Rules.ticketEvery(Economy, Tickets.premium(session.player), data) - data.ticketClock),
		ticketEvery = Rules.ticketEvery(Economy, Tickets.premium(session.player), data),
		capsules = data.capsules,
		capsuleToys = data.dropSmashed, -- toys smashed toward the next one
		dropTier = data.dropTier,
		dropStage = data.dropStage,
		drops = data.drops,
		fuses = data.fuses,
		cannonTier = data.cannonTier, -- 0 until it is built
		cannonStage = data.cannonStage,
		cannons = data.cannons,
		bagCores = data.bagCores,
		bagValue = data.bagValue * sellRate,
		sellRate = sellRate, -- for the price tags on loose parts
		toyBonus = Sales.toyBonus(session),
		bagVoxels = data.bagVoxels,
		capacity = stats.bag,
		tier = data.tier,
		clawStage = data.clawStage,
		diceKind = data.diceKind,
		diceWorn = data.diceWorn,
		diceCount = data.diceCount,
		dry = data.dry, -- wins towards a golden play, by machine
		upgrades = costs,
		stats = stats,
		tiers = tiers,
		beyond = beyond,
		bag = worn,
		bags = data.upgrades.bag + 1, -- bags 1 to this are owned
		special = special,
		endless = Bags.get(worn).endless, -- it never fills up
		load = Rules.bagRoom(data, Economy, data.upgrades.bag + 1), -- the biggest bag bought: a full load, for the guide
		stash = stash,
		stashMax = Rules.StashMax,
		tools = data.tools,
		toolLevels = data.toolLevels,
		resting = session.resting, -- weapons off the hotbar (shared/Loadout)
		strongest = session.strongest,
		settings = data.settings,
		news = Welcome.unseen(data.seenVersion),
		won = data.won,
		finds = data.finds,
		seen = data.seen,
		offered = data.offered,
		claimed = data.claimed,
		charms = data.charms,
		grabs = data.grabs,
		sold = data.sold,
		instant = InstantSell.view(session), -- walking up to a sell stand sells (shared/InstantSell)
		built = data.built, -- shared/Builds
		arcade = data.arcade, -- shared/ArcadeStages
		vip = Checkout.perk(session, "arch") > 1, -- the gold buttons are theirs
		workers = data.workers,
		crew = data.crew,
		workerRoom = data.workerRoom,
		workerTickets = data.workerTickets,
		workerDry = data.workerDry,
		workerRolls = data.workerRolls,
		workerSince = data.workerSince,
		supplyWindow = data.supplyWindow,
		supplyBought = data.supplyBought,
		paidCoins = data.paidCoins, -- the Supply Counter keeps these from a player Roblox restricts
		toy = ToyPad.info(session),
		loose = Loose.count(session.player, session.plot.padPosition),
		looseVoxels = looseVoxels,
		looseCore = looseCore,
		pad = session.plot.padPosition,
		sell = session.plot.prompts.sell.Parent and (session.plot.prompts.sell.Parent :: BasePart).Position,
		cart = Npcs.CartSpot, -- where the hall's cart buys parts
		claw = session.plot.prompts.claw.Parent and (session.plot.prompts.claw.Parent :: BasePart).Position,
		clawUp = session.plot.prompts.clawUp.Parent and (session.plot.prompts.clawUp.Parent :: BasePart).Position,
		drop = session.plot.prompts.drop.Parent and (session.plot.prompts.drop.Parent :: BasePart).Position,
		cannon = session.plot.prompts.cannon.Parent and (session.plot.prompts.cannon.Parent :: BasePart).Position,
		chute = session.plot.prompts.chute.Parent and (session.plot.prompts.chute.Parent :: BasePart).Position,
		door = (session.plot.origin * CFrame.new(0, 3, Layout.roomSize / 2)).Position, -- the room's doorway
		plot = session.plot.index,
		expansion = Rules.roomLevel(session.data, Economy),
		playing = session.game ~= nil,
		rebirths = data.rebirths,
		run = data.run,
		stars = data.stars,
		tree = data.tree,
		vault = #data.vault, -- toys that come back with a better machine
		keepers = data.keepers,
		keeperOut = data.keeperOut,
		keeperClock = data.keeperClock, -- when it has rebuilt itself
		-- how many times as often as usual new toys have a trait or size, for the odds: the claw also counts the tree
		luck = { claw = ClawGame.luck(session), other = Checkout.perk(session, "luck") },
		store = Checkout.state(session),
		rewards = Rewards.state(session),
	}
	KeeperShelf.show(session.plot.model, data)
	local news = StateDelta.pack(session.sent, state)
	if news then
		send(session.player, "state", news)
	end
end

return Snapshot
