-- The toy on the smash pad: setting it down, breaking pieces off it, and the queue behind it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Breaking = require(Shared.Breaking)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local Traits = require(Shared.Traits)
local VoxelGrid = require(Shared.VoxelGrid)

local Server = script.Parent
local Conveyor = require(Server.Conveyor)
local Loose = require(Server.Loose)
local Mood = require(Server.Mood)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)
local ToyView = require(Server.ToyView)
local World = require(Server.World)

type Session = Sessions.Session

local send = Sessions.send
local toys = ToyList.byId

local ToyPad = {}

-- what the save keeps about the toy on the pad
function ToyPad.save(session: Session)
	local view, info = session.pad, session.padInfo
	if view and info then
		session.data.pad = {
			id = view.toy.id,
			mult = info.mult,
			removed = view.grid.total - view.grid.count,
			trait = info.trait,
			size = info.size,
			stocked = info.stocked,
		}
	end
end

-- `toward` tosses the pieces to that spot instead of flinging them away from the hit. `rate` is the
-- share of full value they are worth (less than 1 when a worker breaks them).
function ToyPad.spill(
	session: Session,
	voxels: { VoxelGrid.Voxel },
	from: Vector3,
	maxPieces: number,
	fling: number,
	toward: Vector3?,
	rate: number?
)
	local view, info = session.pad, session.padInfo
	if not info then
		return
	end
	for _, chunk in VoxelGrid.chunk(voxels, maxPieces) do
		local style = view:style(chunk)
		local cf = view:position(chunk.x, chunk.y, chunk.z, chunk.w, chunk.h, chunk.d)
		local away = cf.Position - from
		local flat = Vector3.new(away.X, 0, away.Z)
		local direction = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		local velocity = direction * math.random(8, 18) * fling + Vector3.new(0, math.random(14, 30) * math.sqrt(fling), 0)
		if toward then
			velocity = Loose.lob(cf.Position, toward)
		end
		Loose.add(session.player, session.plot.loose, {
			cframe = cf,
			size = (Vector3.new(chunk.w, chunk.h, chunk.d) * view.scale * 0.92):Min(Vector3.one * Config.Debris.MaxEdge),
			color = style.color,
			material = style.material,
			reflectance = style.reflectance,
			velocity = velocity,
			voxels = chunk.voxels * info.unit,
			value = chunk.voxels * info.perVoxel * (rate or 1),
			core = false,
			home = session.plot.padPosition,
		})
	end
end

function ToyPad.set(session: Session, toy: any, mult: number, removed: number, trait: string?, size: string?, stocked: boolean?)
	if session.pad then
		session.pad:destroy()
	end
	session.lastToy = toy.id
	local tier = Config.Rarity[toy.rarity].tier
	local sizeInfo = Traits.size(size)
	local scale = Traits.scale(toy.grid, Config.VoxelSize, if sizeInfo then sizeInfo.scale else 1,
		Config.MaxToyWidth, Config.MaxToyHeight)
	local view = ToyView.new(session.plot.toy, toy, session.plot.padCFrame, scale, true, { trait = trait, size = size }, "glow")
	local worth = mult * Traits.value(trait, size)
	local perVoxel, core = Rules.toyValues(Economy, tier, worth, view.grid.total, view.grid.coreTotal)
	session.pad = view
	-- bag space per voxel: a whole toy fills its tier's target, however detailed it is; a Colossal one more
	local unit = Economy.ToyTiers[tier].voxels / view.grid.total * (if size == "colossal" then Economy.ColossalBulk else 1)
	session.padInfo = { tier = tier, power = Breaking.power(toy, tier, trait, size), mult = mult, trait = trait, size = size, perVoxel = perVoxel, core = core, unit = unit, stocked = stocked }
	-- restore a half-smashed toy by taking the same number of voxels off the top
	removed = math.min(removed, view.grid.total - view.grid.coreTotal - 1)
	if removed > 0 then
		view:remove(view.grid:nearest(view.grid.gx / 2, view.grid.gy, view.grid.gz / 2, removed))
		-- the rebuilt cut is not exactly the old one: anything left in the air drops as parts
		ToyPad.spill(session, view:remove(view.grid:floating()), session.plot.padPosition, 6, 1)
	end
	session.mood = Mood.new(view)
	session.mood:rest()
	ToyPad.save(session)
end

-- brings the toy just set down up through the pad, `after` seconds from now
function ToyPad.deliver(session: Session, after: number)
	local view = session.pad
	if not view then
		return
	end
	view.folder.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- it moves as one on screen
	view.folder:SetAttribute("Height", view.grid.gy * view.scale)
	view.folder:SetAttribute("Rise", Workspace:GetServerTimeNow() + after)
	local seconds = after + Config.Conveyor.Rise
	session.risingUntil = os.clock() + seconds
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

-- an empty pad takes the toy at the front of the queue, after a moment to grab the Core
function ToyPad.feed(session: Session)
	if session.pad or session.held or session.game or World.padDue(session.plot) or not ToyPad.queued(session) then
		session.feedAt = nil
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
			Conveyor.drop(session.plot, record)
			ToyPad.set(session, toys[record.id], record.mult, record.removed, record.trait, record.size)
			ToyPad.deliver(session, Config.Conveyor.Drop)
			session.dirty = true
			return
		end
	end
end

-- takes the toy off the pad, keeping its record so it can be put back
function ToyPad.clear(session: Session)
	if session.pad then
		session.pad:destroy()
	end
	session.pad, session.padInfo = nil, nil
	session.data.pad = nil
end

-- every ordinary voxel is gone: pop the core and clear the pad
function ToyPad.finish(session: Session)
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
	Loose.add(session.player, session.plot.loose, {
		cframe = position,
		size = Vector3.new(1.3, 1.3, 1.3),
		color = color,
		material = Enum.Material.Neon,
		velocity = Vector3.new(0, 34, 8),
		voxels = math.max(1, #coreVoxels) * info.unit,
		value = info.core * Rules.stat(session.data, Economy, "core"),
		core = true,
		home = session.plot.padPosition,
	})
	send(session.player, "core", { position = position.Position, color = color, toy = view.toy.id, trait = info.trait, size = info.size, rarity = view.toy.rarity,
		name = Traits.title(view.toy.name, info.trait, info.size) })
	view:destroy()
	session.pad, session.padInfo = nil, nil
	session.data.pad = nil
end

return ToyPad
