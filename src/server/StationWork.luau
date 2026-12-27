-- The toy in a worker's own smash zone (Stations builds the zones, Crew sends the workers, WorkerFight
-- does the hitting). The zone's claw brings a toy of the player's best rarity; it has no Core and is not
-- won. It pays when it is smashed, straight into the player's coins, so a zone never waits for anyone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Breaking = require(Shared.Breaking)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local ZoneLift = require(Shared.ZoneLift)

local Stations = require(script.Parent.Stations)
local ToyView = require(script.Parent.ToyView)

local K = Config.Workers

local StationWork = {}

export type Job = {
	view: any?,
	power: number, -- what breaking it takes (shared/Breaking)
	pay: number, -- coins for the whole toy, before the player's sale bonuses
	gold: boolean, -- a golden toy, worth more
	readyAt: number, -- server time the claw has let go of it
}

-- what one of a zone's toys pays, for a player on this rarity
function StationWork.worth(tier: number): number
	return Economy.Income[tier] * K.Pay
end

-- The toy to hit in a zone, or nil while the claw is still bringing it. Sends the claw for a new one
-- when the pad is empty. `pick(tier)` returns a toy of that tier.
function StationWork.toy(session: any, index: number, luck: number, pick: (number) -> any): Job?
	local station = Stations.get(session.plot)[index]
	if not station then
		return nil
	end
	local now = Workspace:GetServerTimeNow()
	local job: Job? = session.stations[index]
	if not job then
		local tier = session.data.tier
		local toy = pick(tier)
		if not toy then
			return nil
		end
		local gold = math.random() < K.Gold * luck
		local variant = if gold then { trait = "golden" } else nil
		local view = ToyView.new(station.toy, toy, station.toyCFrame, Stations.scaleFor(toy), true, variant, if gold then "glow" else nil)
		view.folder.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- it moves as one on screen
		view.folder:SetAttribute("Floor", view.cframe)
		view.folder:SetAttribute("Tall", view.grid.gy * view.scale)
		view.folder:SetAttribute("Lift", now)
		job = {
			view = view,
			power = Breaking.power(toy, tier, if gold then "golden" else nil, nil),
			pay = StationWork.worth(tier) * (if gold then K.GoldPay else 1),
			gold = gold,
			readyAt = now + ZoneLift.Seconds,
		}
		session.stations[index] = job
	end
	local at = job :: Job
	if at.view.cframe ~= station.toyCFrame then
		at.view.cframe = station.toyCFrame -- the zone moves when the room grows
		at.view.folder:SetAttribute("Floor", station.toyCFrame)
	end
	return if now >= at.readyAt then at else nil
end

-- takes the toy away: smashed, or its worker has gone
function StationWork.remove(session: any, index: number)
	local job = session.stations[index]
	if job then
		job.view:destroy()
		session.stations[index] = nil
	end
end

-- the room is being freed
function StationWork.clear(session: any)
	for index in table.clone(session.stations) do
		StationWork.remove(session, index)
	end
	Stations.reset(session.plot)
end

return StationWork
