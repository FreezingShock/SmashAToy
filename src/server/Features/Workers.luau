-- Hired workers: hiring and resting them, and what the crew may do to the pad and the bag.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local Workers = require(Shared.Workers)

local Server = script.Parent.Parent
local Buying = require(Server.Buying)
local Crew = require(Server.Crew)
local Loose = require(Server.Loose)
local Sales = require(Server.Sales)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)
local ToyPad = require(Server.ToyPad)

type Session = Sessions.Session

local toast = Sessions.toast
local toys, toysByTier = ToyList.byId, ToyList.byTier

local WorkerDesk = {}

-- the ordinary voxels the Basher must leave on the toy
local function bashFloor(view: any): number
	return math.ceil((view.grid.total - view.grid.coreTotal) * Workers.SmashFloor)
end

-- the voxels the Basher may still take before it must leave the toy to the player
local function bashable(session: Session): number
	local view, info = session.pad, session.padInfo
	if not view or not info or info.softened then
		return 0
	end
	return view.grid.count - view.grid.coreCount - bashFloor(view)
end

-- the toys the Stocker may fetch: the last one on the pad, else the best tier already won
local function restockToy(session: Session): any
	local data = session.data
	local last = session.lastToy and toys[session.lastToy]
	if last and (data.won[last.id] or 0) > 0 then
		return last
	end
	for tier = math.min(data.tier, #toysByTier), 1, -1 do
		for _, toy in toysByTier[tier] do
			if (data.won[toy.id] or 0) > 0 then
				return toy
			end
		end
	end
	return nil
end

function WorkerDesk.init()
	Crew.init({
		stationToy = function(tier: number)
			local list = toysByTier[tier]
			return if list and #list > 0 then list[math.random(#list)] else nil
		end,
		canBash = function(session: Session)
			return os.clock() >= session.risingUntil and bashable(session) > 0
		end,
		bash = function(session: Session, from: Vector3, power: number, rate: number)
			local view, info = session.pad, session.padInfo
			local left = bashable(session)
			if not view or not info or left <= 0 then
				return false
			end
			-- chips from the top down, so little is left hanging to fall off
			local px, pz = math.random(0, view.grid.gx), math.random(0, view.grid.gz)
			local py = view.grid.gy
			local n = math.min(left, Rules.voxelsPerSwing(Economy.Weapon.damage[Rules.bestLevel(session.data) + 1] * power,
				info.power, view.grid.total))
			local at = view:position(px, py, pz, 1, 1, 1).Position
			-- a hit can drop a whole hanging piece, so shrink it until it stays above the floor
			local keys = view.grid:nearest(px, py, pz, n)
			while view.grid:ordinaryAfter(keys) < bashFloor(view) do
				if #keys <= 1 then
					-- try elsewhere next swing; after several dead ends the toy is soft enough
					info.misses = (info.misses or 0) + 1
					info.softened = info.misses >= 8
					return false
				end
				keys = view.grid:nearest(px, py, pz, #keys // 2)
			end
			info.misses = 0
			local chipped, fallen = view:carve(keys)
			ToyPad.spill(session, chipped, at, { pieces = 3, fling = 0.6, rate = rate })
			ToyPad.spill(session, fallen, at, { pieces = 3, fling = 0.6, rate = rate, falls = true })
			-- the toy minds a worker too, but only the player's own hits fill the smash meter
			if session.mood then
				session.mood:hit((view.grid.count - view.grid.coreCount) / (view.grid.total - view.grid.coreTotal))
			end
			ToyPad.save(session)
			session.dirty = true
			return true
		end,
		canStock = function(session: Session)
			-- the line comes first: the Stocker only fetches when nothing is waiting
			if session.pad or session.game or ToyPad.queued(session) or not restockToy(session) then
				return false
			end
			-- an uncollected Core waits for its owner, which also stops an idle player farming toys
			for _, piece in Loose.list(session.player, session.plot.padPosition) do
				if piece.core then
					return false
				end
			end
			return true
		end,
		stock = function(session: Session, rate: number)
			local toy = restockToy(session)
			ToyPad.set(session, toy, rate, 0, nil, nil, true)
			session.dirty = true
		end,
		collect = function(session: Session, voxels: number, value: number)
			return Rules.collect(session.data, Economy, voxels, value)
		end,
		bagFull = function(session: Session)
			return session.data.bagVoxels >= Rules.stat(session.data, Economy, "bag") - 1
		end,
		sell = function(session: Session, share: number)
			local earned = Rules.sell(session.data, Economy, Sales.saleBonus(session), share)
			if earned > 0 then
				toast(session.player, `{Workers.List[2].name} sold your bag`, "good", { kind = "sale", amount = earned })
				session.dirty = true
			end
			return earned
		end,
	})
end

local handlers: { [string]: (Session, any) -> () } = {}

handlers.hire = function(session, payload)
	local id, reach = Buying.wanted(payload)
	local info = Workers.get(id)
	if not info or Buying.playing(session) then
		return
	end
	local hired = Workers.level(session.data, info.id) > 0
	if hired and os.clock() - (session.hiredAt[info.id] or -math.huge) < Config.HireAgain then
		return -- the second half of a double click on HIRE
	end
	if not hired and session.data.tier < info.tier then
		Buying.short(session, nil)
		return
	end
	local done = Buying.climb(session, "worker", info.id, Workers.step(session.data, info.id), if hired then reach else "one")
	if done and not hired then
		session.hiredAt[info.id] = os.clock()
		toast(session.player, `{info.name} joined your crew!`, "good", { kind = "hired", worker = info.id })
	end
end

handlers.restWorker = function(session, id)
	local info = Workers.get(id)
	if not info or Workers.level(session.data, info.id) == 0 then
		return
	end
	session.data.resting[info.id] = if session.data.resting[info.id] then nil else true
	session.dirty = true
end

WorkerDesk.handlers = handlers

return WorkerDesk
