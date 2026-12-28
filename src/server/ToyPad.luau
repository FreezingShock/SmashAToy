-- The toy on the smash pad: setting it down, breaking pieces off it, and the queue behind it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Breaking = require(Shared.Breaking)
local Config = require(Shared.Config)
local Drop = require(Shared.Drop)
local Coop = require(Shared.Coop)
local Economy = require(Shared.Economy)
local Keepers = require(Shared.Keepers)
local Loadout = require(Shared.Loadout)
local Layout = require(Shared.MapLayout)
local Prestige = require(Shared.Prestige)
local Rules = require(Shared.Rules)
local Starter = require(Shared.Starter)
local Pool = require(Shared.Pool)
local Traits = require(Shared.Traits)
local VoxelFlight = require(Shared.VoxelFlight)
local VoxelGrid = require(Shared.VoxelGrid)

local Server = script.Parent
local Conveyor = require(Server.Conveyor)
local Loose = require(Server.Loose)
local Mood = require(Server.Mood)
local Pickup = require(Server.Pickup)
local Sessions = require(Server.Sessions)
local Spectate = require(Server.Spectate)
local ToyList = require(Server.ToyList)
local ToyView = require(Server.ToyView)
local World = require(Server.World)

type Session = Sessions.Session

local send = Sessions.send
local toys = ToyList.byId

local ToyPad = {}

-- Every toy a player has goes by one number for as long as they play, on the pad and in the queue.
-- The ITEMS window asks for a toy by it, so a late or doubled press can never move another toy.
local numbers: { [any]: number } = setmetatable({} :: any, { __mode = "k" })
local given = 0

-- `record` is one of `data.stash`, or `data.pad`
function ToyPad.number(record: any): number
	if not numbers[record] then
		given += 1
		numbers[record] = given
	end
	return numbers[record]
end

-- what the save keeps about the toy on the pad
function ToyPad.save(session: Session)
	local view, info = session.pad, session.padInfo
	if view and info and info.keeper then
		-- nothing about it is in `data.pad`. Whoever leaves with a broken one waits for it to rebuild.
		session.data.pad = nil
		session.keeperCut = view.grid.total - view.grid.count
		if session.keeperCut > 0 then
			session.data.keeperClock = os.time() + Economy.Keepers.rebuild
		end
	elseif view and info then
		local record = {
			id = view.toy.id,
			mult = info.mult,
			removed = view.grid.total - view.grid.count,
			trait = info.trait,
			size = info.size,
		}
		numbers[record] = info.number
		session.data.pad = record
	end
end

-- how voxels come off:
--   pieces  the most loose pieces they make       fling  how hard they fly from the hit
--   falls   they lost what held them up           toward  tossed to this spot instead
--   blast   the hit was an explosion this big     rate   share of full value they are worth (workers)
--   helper  a visitor made the hit: parts of their own drop too, at this share of the value and bag space
export type Helper = { player: Player, value: number, voxels: number }
export type How = { pieces: number, fling: number, falls: boolean?, toward: Vector3?, blast: number?, rate: number?, helper: Helper? }

-- where loose pieces may lie round the toy on the pad
local function area(session: Session): VoxelFlight.Area
	local bay = Layout.smashBay
	local view = session.pad
	-- the toy's own floor may be turned, but only by quarter turns
	local turned = math.abs(view.cframe.RightVector.X) < 0.5
	local x, z = view.grid.gx * view.scale / 2, view.grid.gz * view.scale / 2
	-- loose pieces bounce off what is still standing; the Core alone is about to pop
	local function solid(position: Vector3): boolean
		local grid = view.grid
		if session.pad ~= view or grid.count <= grid.coreCount then
			return false
		end
		local x, y, z = view:toVoxel(position)
		if x < 0 or y < 0 or z < 0 or x >= grid.gx or y >= grid.gy or z >= grid.gz then
			return false
		end
		return grid.cells[grid:key(math.floor(x), math.floor(y), math.floor(z))] ~= nil
	end
	return { solid = solid, middle = session.plot.padPosition, plate = bay.padSize / 2 - 0.8, floor = bay.size / 2 - 0.8, step = bay.padTop,
		toyX = if turned then z else x, toyZ = if turned then x else z }
end

-- `from` is the hit
function ToyPad.spill(session: Session, voxels: { VoxelGrid.Voxel }, from: Vector3, how: How)
	local view, info = session.pad, session.padInfo
	if not info then
		return
	end
	local round = area(session)
	Loose.settle(round.middle, round) -- what this hit left unsupported
	-- the weapon's own count for a light hit; a big break makes as many as what came off calls for
	local plain = Config.voxel(view.toy.grid)
	-- a finer toy loses more voxels to the same hit, but no more toy: count them by how big they are
	local grown = math.max(1, view.scale / plain) * (plain / Config.VoxelSize) ^ 3
	local many = math.max(how.pieces, math.ceil(#voxels * grown / Config.Debris.VoxelsPerPiece))
	many = math.min(many, math.ceil(#voxels / Config.Debris.LeastVoxels), Config.Debris.MaxPerPlayer)
	local function drop(player: Player, pieces: number, value: number, space: number)
		for _, chunk in VoxelGrid.chunk(voxels, pieces) do
			local style = view:style(chunk)
			local cf = view:position(chunk.x, chunk.y, chunk.z, chunk.w, chunk.h, chunk.d)
			Loose.add(player, {
				cframe = cf,
				size = (Vector3.new(chunk.w, chunk.h, chunk.d) * view.scale * 0.92):Min(Vector3.one * Config.Debris.MaxEdge),
				color = style.color,
				material = style.material,
				reflectance = style.reflectance,
				rarity = view.toy.rarity,
				voxels = chunk.voxels * info.unit * space,
				value = chunk.voxels * info.perVoxel * value,
				from = from,
				fling = how.fling,
				falls = how.falls,
				toward = how.toward,
				blast = how.blast,
				area = round,
			})
		end
	end
	drop(session.player, many, how.rate or 1, 1)
	local helper = how.helper
	if helper and #voxels > 0 then
		drop(helper.player, math.ceil(many * helper.voxels), helper.value * (how.rate or 1), helper.voxels)
	end
end

-- the toy on the pad, as the health bar needs it
function ToyPad.info(session: Session): { [string]: any }?
	local pad, info = session.pad, session.padInfo
	if not pad or not info then
		return nil
	end
	return {
		id = pad.toy.id,
		name = pad.toy.name,
		rarity = pad.toy.rarity,
		power = info.power,
		first = info.first,
		pace = info.pace,
		number = info.number,
		mult = info.mult,
		left = pad.grid.count,
		total = pad.grid.total,
		core = pad.grid.coreCount, -- the toy is smashed when only these are left
		trait = info.trait,
		size = info.size,
		keeper = info.keeper,
	}
end

function ToyPad.set(session: Session, toy: any, mult: number, removed: number, trait: string?, size: string?, number: number?, keeper: boolean?)
	if session.pad then
		session.pad:destroy()
	end
	if not number then
		given += 1
	end
	local tier = Config.Rarity[toy.rarity].tier
	local sizeInfo = Traits.size(size)
	local scale = Traits.scale(toy.grid, Config.voxel(toy.grid), if sizeInfo then sizeInfo.scale else 1,
		Config.MaxToyWidth, Config.MaxToyHeight)
	local view = ToyView.new(session.plot.toy, toy, session.plot.padCFrame, scale, true, { trait = trait, size = size }, "glow")
	local worth = mult * Traits.value(trait, size)
	local perVoxel, core = Rules.toyValues(Economy, tier, worth, view.grid.total, view.grid.coreTotal)
	if keeper then
		perVoxel, core = Keepers.values(Economy, tier, view.grid.total, view.grid.coreTotal)
	end
	session.pad = view
	-- bag space per voxel: a whole toy fills its tier's target, however detailed it is; a Colossal one more
	local unit = Economy.toy(tier).voxels / view.grid.total * (if size == "colossal" then Economy.ColossalBulk else 1)
		* (if keeper then Economy.Keepers.share else 1) -- a Keeper's parts pay less and take less room
	local pace = if keeper then nil else Starter.pace(session.data, toy)
	session.padInfo = { tier = tier, power = Breaking.power(toy, tier, trait, size) * Pool.ease(Economy, tier, session.data.tier), mult = mult, trait = trait, size = size, perVoxel = perVoxel, core = core, unit = unit, number = number or given,
		first = pace == "first", pace = pace, keeper = keeper }
	if not keeper and not pace then
		Loadout.saw(session.data, session.padInfo.power)
	end
	-- restore a half-smashed toy by taking the same number of voxels off the top
	local paid = removed
	removed = math.min(removed, view.grid.total - view.grid.coreTotal - 1)
	if removed > 0 then
		view:remove(view.grid:nearest(view.grid.gx / 2, view.grid.gy, view.grid.gz / 2, removed))
		-- the rebuilt cut is not exactly the old one: anything left in the air drops as parts
		local loose = view:remove(view.grid:floating())
		-- never more than was still on it, or swapping an almost smashed toy would make parts from nothing
		local owed = math.clamp(view.grid.total - view.grid.count - paid, 0, #loose)
		ToyPad.spill(session, table.move(loose, 1, owed, 1, {}), session.plot.padPosition, { pieces = 6, fling = 1, falls = true })
	end
	session.mood = Mood.new(view)
	session.mood:rest()
	ToyPad.save(session)
end

-- Drops the toy just set down onto the pad, `after` seconds from now. `carried`: the arm of the
-- ceiling line brings it from the front of the line first (client/BeltQueue plays it).
function ToyPad.deliver(session: Session, after: number, carried: boolean?)
	local view = session.pad
	if not view then
		return
	end
	local K = Config.Conveyor
	view.folder.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- it moves as one on screen
	view.folder:SetAttribute("Small", Conveyor.scale(view.toy, session.padInfo.size) / view.scale)
	view.folder:SetAttribute("Arrive", Workspace:GetServerTimeNow() + after - (if carried then 0 else K.Carry))
	view.folder:SetAttribute("Tall", view.grid.gy * view.scale)
	view.folder:SetAttribute("Carried", carried == true)
	local seconds = after + (if carried then K.Carry else 0) + K.Fall
	session.risingUntil, session.unseen = os.clock() + seconds, false
	session.busyUntil = math.max(session.busyUntil, session.risingUntil)
end

-- whether a toy is standing in line for the pad
function ToyPad.queued(session: Session): boolean
	for _, record in session.data.stash do
		if toys[record.id] then
			return true
		end
	end
	return false
end

local function tierOf(id: string): number?
	return if toys[id] then Config.Rarity[toys[id].rarity].tier else nil
end
ToyPad.tierOf = tierOf

local KEEPER_WAIT = 2.5 -- seconds after the pad empties, to see the Core pop and grab the parts

-- the Keeper leaves the pad for a won toy, and comes back later as it was
function ToyPad.stepAside(session: Session)
	if session.pad and session.padInfo.keeper then
		ToyPad.save(session)
		ToyPad.clear(session)
		session.dirty = true
	end
end

-- with nothing won waiting, the Keeper that is out stands on the pad once it has rebuilt itself
local function feedKeeper(session: Session)
	local data = session.data
	local keeper = Keepers.out(data)
	local cut = session.keeperCut or 0
	if not keeper or not ToyList.keepers[keeper.id] or cut == 0 and Keepers.left(data, Economy, os.time()) > 0 then
		session.keeperAt = nil
		return
	end
	local now = os.clock()
	session.keeperAt = session.keeperAt or now + KEEPER_WAIT
	if now < session.keeperAt then
		return
	end
	session.keeperAt = nil
	-- it wears the newest rarity, so its parts, bar and toughness are that rarity's
	local toy = table.clone(ToyList.keepers[keeper.id])
	toy.rarity = Economy.ToyTiers[data.tier].rarity
	ToyPad.set(session, toy, 1, cut, nil, nil, nil, true)
	session.pad.folder:SetAttribute("Rebuild", Workspace:GetServerTimeNow()) -- client/KeeperShow plays it
	session.risingUntil, session.unseen = now + Config.Keepers.Rebuild, false
	session.busyUntil = math.max(session.busyUntil, session.risingUntil)
	session.dirty = true
end

-- the player chose another one, or none
function ToyPad.changeKeeper(session: Session, id: string): boolean
	if not Keepers.put(session.data, Economy, id, (session.keeperCut or 0) > 0, os.time()) then
		return false
	end
	if session.pad and session.padInfo.keeper then
		ToyPad.clear(session)
	end
	session.keeperCut, session.keeperAt = 0, nil
	session.dirty = true
	return true
end

-- an empty pad takes the toy at the front of the queue, after a moment to grab the Core
function ToyPad.feed(session: Session)
	if #session.data.vault > 0 and #session.data.stash < Rules.StashMax and Rules.openVault(session.data, tierOf) > 0 then
		session.dirty = true
	end
	local queued = ToyPad.queued(session)
	if queued and session.pad and session.padInfo.keeper and not session.game and os.clock() > session.landsAt then
		ToyPad.stepAside(session)
	end
	if session.lineHold and os.clock() < session.lineHold and not session.pad then
		session.feedAt = nil
		return
	end
	if session.pad or session.game or session.below or World.padDue(session.plot) or not queued then
		session.feedAt = nil
		if session.pad or session.game or session.below or World.padDue(session.plot) then
			session.keeperAt = nil
		else
			feedKeeper(session)
		end
		return
	end
	local now = os.clock()
	session.feedAt = session.feedAt or now + Config.Conveyor.Wait
	if now < session.feedAt then
		return
	end
	session.feedAt = nil
	for i, record in session.data.stash do
		if toys[record.id] then
			-- out of the line and onto the pad in one step, so a save never sees it twice or not at all
			table.remove(session.data.stash, i)
			ToyPad.set(session, toys[record.id], record.mult, record.removed, record.trait, record.size, ToyPad.number(record))
			ToyPad.deliver(session, 0, true)
			session.dirty = true
			return
		end
	end
end

-- the player picked a waiting toy to go next: it moves to the front, the others keep their order
function ToyPad.sendNext(session: Session, record: any)
	local at = table.find(session.data.stash, record)
	if not at or at == 1 then
		return
	end
	table.remove(session.data.stash, at)
	table.insert(session.data.stash, 1, record)
	session.dirty = true
end

-- takes the toy off the pad, keeping its record so it can be put back
function ToyPad.clear(session: Session)
	if session.pad then
		session.pad:destroy()
	end
	session.pad, session.padInfo = nil, nil
	session.data.pad = nil
	Loose.settle(session.plot.padPosition)
end

local SMASHING = 30 -- seconds since a player's last hit that still make a broken toy theirs to collect

-- Every ordinary voxel is gone: pop the core and clear the pad. The Core is always the owner's.
-- `helpers` are the visitors who smashed enough of it, with what their bonus piece is worth of the Core.
function ToyPad.finish(session: Session, helpers: { { player: Player, name: string, share: number, value: number, voxels: number } }?)
	local view, info = session.pad, session.padInfo
	if not info then
		return
	end
	local coreVoxels = view.grid:remove(view.grid:allKeys())
	local first = coreVoxels[1]
	local color = Color3.fromRGB(120, 240, 255)
	local position = session.plot.padCFrame * CFrame.new(0, 2, 0)
	if first then
		color = view:style({ x = first.x, y = first.y, z = first.z, w = 1, h = 1, d = 1, p = first.p }).color
		position = view:position(first.x, first.y, first.z, 1, 1, 1)
	end
	if info.keeper then
		-- no Core: one more part, a word, and the wait starts. No capsule, ticket or fuse comes from it.
		Loose.add(session.player, {
			cframe = position, size = Vector3.one * 1.1, color = color, material = Enum.Material.Neon,
			voxels = math.max(1, #coreVoxels) * info.unit, value = info.core, rarity = view.toy.rarity, from = position.Position, fling = 1, area = area(session),
		})
		send(session.player, "core", { position = position.Position, color = color, toy = view.toy.id, rarity = view.toy.rarity, name = view.toy.name,
			keeper = Economy.Keepers.rebuild })
		view:destroy()
		session.pad, session.padInfo, session.data.pad = nil, nil, nil
		session.keeperCut = 0
		session.data.keeperClock = os.time() + Economy.Keepers.rebuild
		session.dirty = true
		if session.hitAt and os.clock() - session.hitAt < SMASHING then
			Pickup.all(session)
		end
		Loose.settle(session.plot.padPosition)
		return
	end
	local twin = math.random() < Prestige.perk(session.data, "twinCore")
	Loose.add(session.player, {
		cframe = position,
		size = Vector3.new(1.3, 1.3, 1.3),
		color = color,
		material = Enum.Material.Neon,
		voxels = math.max(1, #coreVoxels) * info.unit,
		value = info.core * Rules.stat(session.data, Economy, "core") * (if twin then 2 else 1),
		core = true,
		charm = true, -- may hold one; a Keeper, which was not won, leaves no Core
		rarity = view.toy.rarity,
		from = position.Position,
		fling = 1,
		area = area(session),
	})
	local owner = session.player.DisplayName
	local told: { [Player]: boolean } = {}
	for _, helper in helpers or {} do
		told[helper.player] = true
		Loose.add(helper.player, {
			cframe = position, size = Vector3.new(0.9, 0.9, 0.9), color = color, material = Enum.Material.Neon,
			voxels = math.max(1, #coreVoxels) * info.unit * helper.voxels, value = info.core * helper.value,
			rarity = view.toy.rarity, from = position.Position, fling = 1, area = area(session),
		})
		send(helper.player, "core", { position = position.Position, color = color, toy = view.toy.id, trait = info.trait, size = info.size,
			rarity = view.toy.rarity, owner = owner, share = helper.share })
	end
	send(session.player, "core", { position = position.Position, color = color, toy = view.toy.id, trait = info.trait, size = info.size, rarity = view.toy.rarity,
		name = Traits.title(view.toy.name, info.trait, info.size), twin = twin, first = info.first,
		helpers = if helpers and #helpers > 0 then Coop.names(helpers) else nil })
	Spectate.moment(session, "popped", position.Position, { color = color, rarity = view.toy.rarity }, told)
	-- the parts fly to whoever smashed it; a worker's finish leaves them for the player who is not there
	local function fetch(one: Session?)
		if one and one.hitAt and os.clock() - one.hitAt < SMASHING then
			Pickup.all(one)
		end
	end
	if info.first and not session.data.sold then
		Pickup.all(session) -- a new player's first, however it broke
	else
		fetch(session)
	end
	for _, helper in helpers or {} do
		fetch(Sessions.all[helper.player])
	end
	if Drop.smashed(session.data, Economy) then
		send(session.player, "capsule", { position = position.Position, count = session.data.capsules })
	end
	if Rules.rollWorkerTicket(session.data, Economy, Config.Rarity[view.toy.rarity].tier, math.random()) then
		Sessions.toast(session.player, "Ride the Worker Chute for a new worker!", "good", { kind = "ticketFound" })
	end
	session.dirty = true
	view:destroy()
	session.pad, session.padInfo = nil, nil
	session.data.pad = nil
	Loose.settle(session.plot.padPosition)
end

return ToyPad
