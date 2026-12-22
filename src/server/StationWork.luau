-- What a worker breaks at its smash station (Stations builds them, Crew walks the workers there).
-- A station toy is a plain toy one tier below the player's best. It has no Core and is not won.
-- Each swing pays its share of the toy's value straight into the player's coins: nothing lands on
-- the floor or in the bag, so a station never stalls waiting for the player.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local VoxelGrid = require(Shared.VoxelGrid)
local Workers = require(Shared.Workers)

local Stations = require(script.Parent.Stations)
local ToyView = require(script.Parent.ToyView)

local S = Workers.Station

local StationWork = {}

type Job = {
	view: any?,
	perVoxel: number, -- coins
	value: number, -- coins for the whole toy
	owed: number, -- earned but not yet a whole coin
	nextAt: number, -- server time the next toy may appear
	level: number,
}

-- what one swing pays, and where and in what colour to show it
export type Pay = { coins: number, at: Vector3, color: Color3 }

local function job(session: any, index: number): Job
	local found = session.stations[index]
	if not found then
		found = { view = nil, perVoxel = 0, value = 0, owed = 0, nextAt = 0, level = 1 }
		session.stations[index] = found
	end
	return found
end

-- true when there is a toy on the station to swing at; puts a new one out when it is time.
-- `pick(tier)` returns a toy of that tier, or nil.
function StationWork.ready(session: any, index: number, level: number, pick: (number) -> any): boolean
	local station = Stations.get(session.plot)[index]
	if not station then
		return false
	end
	local work = job(session, index)
	work.level = level
	if work.view then
		work.view.cframe = station.toyCFrame -- the station moves when the room grows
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
	work.view = view
	work.value = Economy.ToyTiers[tier].value * S.share[level]
	work.perVoxel = work.value / view.grid.total
	return true
end

-- whole coins out of what is owed; the rest waits for the next swing
local function cash(work: Job, extra: number): number
	work.owed += extra
	local coins = math.floor(work.owed + 1e-6)
	work.owed -= coins
	return coins
end

local function pay(view: any, station: any, voxels: { any }, coins: number): Pay
	local style = view:style(VoxelGrid.chunk(voxels, 2)[1])
	return { coins = coins, at = station.lookAt + Vector3.new(0, 2, 0), color = style.color }
end

-- one swing: takes a slice off the top, and clears the station after the last one
function StationWork.hit(session: any, index: number): Pay?
	local station = Stations.get(session.plot)[index]
	local work = session.stations[index]
	local view = work and work.view
	if not station or not view then
		return nil
	end
	local grid = view.grid
	local n = math.ceil(grid.total / S.swings)
	local gone = view:remove(grid:nearest(math.random(0, grid.gx), grid.gy, math.random(0, grid.gz), n))
	local broken = #gone
	local loose = grid:floating()
	if #loose > 0 then
		broken += #view:remove(loose)
	end
	local done = grid.count - grid.coreCount <= 0
	if done and grid.count > 0 then
		broken += #view:remove(grid:allKeys())
	end
	if broken == 0 then
		return nil
	end
	local result = pay(view, station, gone, cash(work, broken * work.perVoxel * (if math.random() < Workers.lucky(work.level) then 2 else 1)))
	if done then
		view:destroy()
		work.view = nil
		work.nextAt = Workspace:GetServerTimeNow() + S.rest[work.level]
	end
	return result
end

-- the Sweeper tidying up round a station that has a toy on it
function StationWork.scraps(session: any, index: number): Pay?
	local station = Stations.get(session.plot)[index]
	local work = session.stations[index]
	if not station or not work or not work.view then
		return nil
	end
	local coins = cash(work, work.value / S.swings * S.scraps)
	return { coins = coins, at = station.lookAt + Vector3.new(0, 1, 0), color = Color3.fromRGB(255, 204, 60) }
end

-- the stations with a toy out
function StationWork.busy(session: any): { number }
	local out = {}
	for index = 1, #Stations.get(session.plot) do
		if session.stations[index] and session.stations[index].view then
			table.insert(out, index)
		end
	end
	return out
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
