-- What a worker breaks at its smash station (Stations builds them, Crew walks the workers there).
-- A station toy is a plain toy one tier below the player's best. It has no Core, is not won, and
-- its parts carry only a share of its value and bag space, set by the worker's level.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local VoxelGrid = require(Shared.VoxelGrid)
local Workers = require(Shared.Workers)

local Loose = require(script.Parent.Loose)
local Stations = require(script.Parent.Stations)
local ToyView = require(script.Parent.ToyView)

local S = Workers.Station

local StationWork = {}

type Job = {
	view: any?,
	perVoxel: number,
	unit: number, -- bag space per voxel
	nextAt: number, -- server time the next toy may appear
}

local function job(session: any, index: number): Job
	local found = session.stations[index]
	if not found then
		found = { view = nil, perVoxel = 0, unit = 0, nextAt = 0 }
		session.stations[index] = found
	end
	return found
end

-- true when there is a toy on the station to swing at; puts a new one out when it is time.
-- `pick(tier)` returns a toy of that tier, or nil.
function StationWork.ready(session: any, index: number, level: number, pick: (number) -> any): boolean
	local station = Stations.get(session.plot)[index]
	if not station or Loose.count(session.player) >= S.maxLoose then
		return false
	end
	local work = job(session, index)
	if work.view then
		return true
	end
	if Workspace:GetServerTimeNow() < work.nextAt then
		return false
	end
	local tier = math.max(1, session.data.tier - 1)
	local toy = pick(tier)
	if not toy then
		return false
	end
	local view = ToyView.new(station.toy, toy, station.toyCFrame, Stations.scaleFor(toy), true)
	local share = S.share[level]
	work.view = view
	work.perVoxel = Economy.ToyTiers[tier].value * share / view.grid.total
	work.unit = Economy.ToyTiers[tier].voxels * share / view.grid.total
	return true
end

local function spill(session: any, station: any, work: Job, voxels: { any })
	local view = work.view
	for _, chunk in VoxelGrid.chunk(voxels, 2) do
		local style = view:style(chunk)
		local at = view:position(chunk.x, chunk.y, chunk.z, chunk.w, chunk.h, chunk.d)
		Loose.add(session.player, session.plot.loose, {
			cframe = at,
			size = (Vector3.new(chunk.w, chunk.h, chunk.d) * view.scale * 0.92):Min(Vector3.one * Config.Debris.MaxEdge),
			color = style.color,
			material = style.material,
			reflectance = style.reflectance,
			velocity = Vector3.new(math.random(-6, 6), math.random(10, 18), math.random(-6, 6)),
			voxels = chunk.voxels * work.unit,
			value = chunk.voxels * work.perVoxel,
			core = false,
			home = station.toyCFrame.Position,
		})
	end
end

-- one swing: takes a slice off the top, and clears the station after the last one
function StationWork.hit(session: any, index: number)
	local station = Stations.get(session.plot)[index]
	local work = session.stations[index]
	local view = work and work.view
	if not station or not view then
		return
	end
	local grid = view.grid
	local n = math.ceil(grid.total / S.swings)
	spill(session, station, work, view:remove(grid:nearest(math.random(0, grid.gx), grid.gy, math.random(0, grid.gz), n)))
	local loose = grid:floating()
	if #loose > 0 then
		spill(session, station, work, view:remove(loose))
	end
	if grid.count - grid.coreCount <= 0 then
		-- the centre falls apart as ordinary parts: only your own toys drop a Core
		if grid.count > 0 then
			spill(session, station, work, view:remove(grid:allKeys()))
		end
		view:destroy()
		work.view = nil
		work.nextAt = Workspace:GetServerTimeNow() + S.rest
	end
	session.dirty = true
end

-- the room is being freed
function StationWork.clear(session: any)
	for _, work in session.stations do
		if work.view then
			work.view:destroy()
		end
	end
	session.stations = {}
	Stations.reset(session.plot)
end

return StationWork
