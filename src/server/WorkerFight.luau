-- A worker's swing. It fights like a player: the same weapons, attacks, combos round the toy, cuts and
-- shots, from the same data. Only who decides differs: here the server picks the strike, its side and
-- its spot, and tells the players nearby, whose screens play it on the worker (client/Messages/Workers).
--
-- Messages, each with `plot` and `id` of the worker and `tool`:
--   workerSwing   to, from, strike, speed    an attack starts
--   workerLaunch  to, delay                  its shot is on the way
--   workerHit     position, color, count, share, worth, big, zone   it broke something
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AttackPose = require(Shared.AttackPose)
local Combo = require(Shared.Combo)
local Config = require(Shared.Config)
local Cuts = require(Shared.Cuts)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)

local Sessions = require(script.Parent.Sessions)

local K = Config.Workers

local WorkerFight = {}

export type Target = {
	view: any, -- the ToyView being smashed
	power: number, -- what breaking it takes
	worth: number, -- coins one voxel is worth, to show
	ring: number, -- studs from its middle that a strike comes from
	zone: number?, -- which smash zone it is in; nil for the player's own pad
	longest: number?, -- seconds it may last at most
	alive: () -> boolean, -- it is still there to be hit
	broke: (removed: { any }, fallen: { any }, at: Vector3, tool: any) -> (), -- after the voxels have gone
}

export type Fighter = {
	id: string,
	position: Vector3, -- where it stands, on the floor
	strike: number, -- counts its swings, which gives every one of them its place in a combo
	side: number, -- which side of the toy it is on
	sideAt: number, -- since when
}

-- tells everyone close enough to see it
function WorkerFight.tell(session: any, position: Vector3, kind: string, payload: { [string]: any })
	payload.plot = session.plot.index
	for player in Sessions.all do
		if Sessions.near(player, position, K.Tell) then
			Sessions.send(player, kind, payload)
		end
	end
end

-- seconds between two uses of a weapon in a worker's hand, and how much harder each one hits than a
-- player's because of it: very fast weapons are used less often, to send less
function WorkerFight.pace(tool: any, swing: number): (number, number)
	local gap = tool.interval * K.Slower / swing
	local real = math.max(gap, K.Least)
	return math.max(real, tool.cooldown / swing), real / gap
end

-- voxels one use takes off
function WorkerFight.voxels(data: any, tool: any, target: Target, strength: number, swing: number): number
	local gap, harder = WorkerFight.pace(tool, swing)
	local total = target.view.grid.total
	-- a worker is as well trained as the player's best weapon, whichever one it was given
	local damage = Economy.Weapon.damage[Rules.bestLevel(data) + 1] * tool.power * strength * K.Power * harder
	local n = Rules.voxelsPerSwing(damage, target.power, total)
	if target.longest then
		n = math.max(n, math.ceil(total * gap / target.longest / (tool.bites or 1)))
	end
	return n
end

-- one use of `tool`; returns the seconds until the next
function WorkerFight.swing(session: any, fighter: Fighter, tool: any, target: Target, stats: any): number
	local view = target.view
	local attack = AttackPose.get(tool.id)
	local gap = WorkerFight.pace(tool, stats.swing)
	local now = os.clock()
	fighter.strike += 1
	local floor = view.cframe.Position
	local out = (fighter.position - floor) * Vector3.new(1, 0, 1)
	out = if out.Magnitude < 0.5 then Vector3.zAxis else out.Unit

	-- where round the toy this strike comes from, as client/Combos works it out for a player
	local from: Vector3? = nil
	local high = false
	if attack.combo then
		if Combo.onward(fighter.sideAt, now, gap) then
			fighter.side += 1
			fighter.sideAt = now
		end
		local angle = Combo.route(attack.combo, fighter.strike, fighter.side)
		local _, up = Combo.place(attack.combo, fighter.strike)
		high = up
		from = floor + Vector3.new(0, 3, 0) + CFrame.Angles(0, math.rad(angle), 0) * out * target.ring
	end

	-- the voxel still standing nearest to that side
	local grid = view.grid
	local px, py, pz = view:toVoxel(from or fighter.position + Vector3.new(0, 3, 0))
	py = grid.gy * (if high then 0.85 else 0.25 + math.random() * 0.45)
	local key = grid:nearest(math.clamp(px, 0, grid.gx), py, math.clamp(pz, 0, grid.gz), 1)[1]
	local spot = key and grid.cells[key]
	if not spot then
		return gap
	end
	local at = view:position(spot.x, spot.y, spot.z, 1, 1, 1).Position
	local fromX, _, fromZ = view:toVoxel(from or fighter.position)
	local aim: Cuts.Aim = { x = spot.x + 0.5, y = spot.y + 0.5, z = spot.z + 0.5, fromX = fromX, fromZ = fromZ }

	local function land()
		if Sessions.all[session.player] ~= session or session.closing or not target.alive() or grid.count <= grid.coreCount then
			return
		end
		local big = math.random() < Rules.toolPerk(Economy, tool, Rules.bestLevel(session.data))
		local n = WorkerFight.voxels(session.data, tool, target, stats.power, stats.swing) * (if big then 2 else 1)
		local before = grid.count - grid.coreCount
		local removed, fallen = view:carve(Cuts.pick(grid, tool.cut, aim, n, tool.shape, math.random))
		local count = #removed + #fallen
		if count == 0 then
			return
		end
		local chip = removed[1] or fallen[1]
		WorkerFight.tell(session, at, "workerHit", {
			id = fighter.id,
			tool = tool.id,
			position = if tool.bites then view:position(chip.x, chip.y, chip.z, 1, 1, 1).Position else at,
			color = view:style({ x = chip.x, y = chip.y, z = chip.z, w = 2, h = 2, d = 1, p = chip.p }).color,
			count = count,
			big = big,
			share = (before - (grid.count - grid.coreCount)) / math.max(1, grid.total - grid.coreTotal),
			worth = count * target.worth,
			zone = target.zone,
		})
		target.broke(removed, fallen, at, tool)
	end

	local speed = math.clamp(stats.swing, 1, K.Quickest)
	WorkerFight.tell(session, at, "workerSwing", { id = fighter.id, tool = tool.id, to = at, from = from, strike = fighter.strike, speed = speed })
	task.delay(attack.hit / speed, function()
		if tool.delay == 0 then
			land()
			return
		end
		if not target.alive() then
			return
		end
		WorkerFight.tell(session, at, "workerLaunch", { id = fighter.id, tool = tool.id, to = at, delay = tool.delay })
		for bite = 1, tool.bites or 1 do
			task.delay(tool.delay + (bite - 1) * (tool.biteGap or 0), land)
		end
	end)
	return gap
end

return WorkerFight
