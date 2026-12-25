-- What the workers may do to the rest of the game (server/Crew asks for it all here), and the two things
-- a player tells one: its job, and which weapon it is lent. Who works at all: Features/Roster.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local DiceKinds = require(Shared.DiceKinds)
local Economy = require(Shared.Economy)
local Layout = require(Shared.MapLayout)
local Rules = require(Shared.Rules)
local WorkerJobs = require(Shared.WorkerJobs)
local WorkerPay = require(Shared.WorkerPay)

local Server = script.Parent.Parent
local CannonGame = require(Server.CannonGame)
local ClawGame = require(Server.ClawGame)
local ClawUpgrade = require(Server.ClawUpgrade)
local Crew = require(Server.Crew)
local DropGame = require(Server.DropGame)
local Gear = require(Server.Gear)
local Loose = require(Server.Loose)
local Sales = require(Server.Sales)
local Sessions = require(Server.Sessions)
local Tickets = require(Server.Tickets)
local CharmFinds = require(Server.CharmFinds)
local ToyList = require(Server.ToyList)
local ToyPad = require(Server.ToyPad)
local World = require(Server.World)

type Session = Sessions.Session

local toast = Sessions.toast

local WorkerDesk = {}

local function padTarget(session: Session): (any, string?)
	local view, info = session.pad, session.padInfo
	if not view or not info then
		return nil, "Waiting for your next toy"
	elseif info.first then
		return nil, "Your first toy is all yours"
	elseif info.keeper then
		return nil, "Keepers are yours to smash"
	elseif session.unseen or os.clock() < session.risingUntil then
		return nil, "Your toy is on its way"
	elseif World.padDue(session.plot) then
		return nil, "The pad is moving"
	end
	return {
		view = view,
		power = info.power,
		worth = info.perVoxel,
		ring = Layout.smashBay.padSize / 2,
		alive = function()
			return session.pad == view
		end,
		broke = function(removed, fallen, at, tool)
			ToyPad.spill(session, removed, at, { pieces = tool.pieces, fling = tool.fling, blast = tool.blast })
			ToyPad.spill(session, fallen, at, { pieces = tool.pieces, fling = tool.fling, falls = true })
			-- only players' own hits fill the smash meter
			local left = view.grid.count - view.grid.coreCount
			if left <= 0 then
				ToyPad.finish(session)
			else
				if session.mood then
					session.mood:hit(left / (view.grid.total - view.grid.coreTotal))
				end
				ToyPad.save(session)
			end
			session.dirty = true
		end,
	}, nil
end

-- why a worker cannot play this machine now, or nil
local function machineBusy(session: Session, id: string): string?
	local data = session.data
	if id == "cannon" and not session.range then
		return "Build the Toy Cannon first"
	elseif id == "claw" and data.tickets < 1 then
		return "Out of claw tickets"
	elseif id == "drop" and (data.capsules < 1 or not session.board) then
		return "Out of capsules"
	elseif id == "cannon" and data.fuses < 1 then
		return "Out of fuses"
	elseif #data.stash >= Rules.StashMax then
		return "Your toy line is full"
	elseif session.game or ClawUpgrade.busy(session) then
		return "Your turn at the machines"
	end
	return nil
end

function WorkerDesk.init()
	Crew.init({
		zoneToy = function(tier: number)
			local list = ToyList.byTier[tier]
			return if list and #list > 0 then list[math.random(#list)] else nil
		end,
		pay = function(session: Session, coins: number)
			local paid = math.max(1, math.floor(coins + 0.5))
			Rules.earn(session.data, paid)
			session.dirty = true
			return paid
		end,
		rate = function(session: Session)
			return (1 + Sales.saleBonus(session)) * WorkerPay.lift(session.data)
		end,
		smashed = function(session: Session, record: any)
			if Rules.rollWorkerTicket(session.data, Economy, "worker", math.random()) then
				toast(session.player, `{record.name} found a worker ticket!`, "good", { kind = "ticketFound" })
				session.dirty = true
			end
		end,
		padTarget = padTarget,
		collect = function(session: Session, piece: any, to: Vector3)
			return Loose.take(session.player, piece, function(voxels, value, taking)
				local taken, worth = Rules.collect(session.data, Economy, voxels, value)
				if taking and taking.core and taking.rarity and taken >= voxels - 1e-6 then
					Tickets.core(session, taking.rarity, taking.id)
					CharmFinds.core(session, taking)
				end
				if taken > 0 then
					session.dirty = true
				end
				return taken, worth
			end, to + Vector3.new(0, 2, 0))
		end,
		bag = function(session: Session)
			local data = session.data
			return data.bagVoxels / math.max(1, Rules.stat(data, Economy, "bag")), data.bagVoxels > 0
		end,
		sell = function(session: Session, name: string)
			local earned = Rules.sell(session.data, Economy, Sales.saleBonus(session))
			if earned > 0 then
				toast(session.player, `{name} sold your bag`, "good", { kind = "sale", amount = earned, key = "crewSale" })
				session.dirty = true
			end
		end,
		machineBusy = machineBusy,
		machine = function(session: Session, id: string, luck: number, name: string)
			local won = if id == "claw" then ClawGame.auto(session, luck)
				elseif id == "drop" then DropGame.auto(session)
				else CannonGame.auto(session)
			if won then
				toast(session.player, if won.roll then `{name} rolled a {(DiceKinds.roll(won.roll) :: DiceKinds.Roll).name} and won you a {won.name}!` else `{name} won you a {won.name}!`, "good", { kind = "crewWin", toy = won.toy, trait = won.trait, rarity = won.rarity })
			end
			return won
		end,
	})
end

local handlers: { [string]: (Session, any) -> () } = {}

handlers.workerJob = function(session, payload)
	if type(payload) == "table" and WorkerJobs.setJob(session.data, payload.id, payload.job) then
		session.dirty = true
	end
end

-- `weapon` nil takes it back
handlers.workerWeapon = function(session, payload)
	if type(payload) == "table" and WorkerJobs.setWeapon(session.data, payload.id, payload.weapon) then
		Gear.giveTools(session)
		session.dirty = true
	end
end

WorkerDesk.handlers = handlers

return WorkerDesk
