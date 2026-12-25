-- A stick on a chain. It hangs and swings by its own weight, and an attack drives its end round the
-- hand; the links in between trail behind, which is what makes it whip.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AttackPose = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AttackPose"))

local Chain = {}
Chain.__index = Chain

local GRAVITY = Vector3.new(0, -70, 0)
local DRAG = 0.985
local ROUNDS = 6 -- times the lengths are put right each frame
local FAR = 12 -- studs: further than this in a frame is a teleport

-- the way a flail pose points, seen from the root part
local function aim(flail: { number }?): Vector3
	local f = flail or { 0, 0 }
	local angle, side = math.rad(f[1] or 0), math.rad(f[2] or 0)
	return CFrame.Angles(0, 0, side) * Vector3.new(0, -math.cos(angle), -math.sin(angle))
end

local function lengths(data: any): ({ number }, number)
	local out, total = {}, 0
	for i, name in data.chain do
		local here = AttackPose.vector(data.joints[name].at)
		local after = data.chain[i + 1]
		local there = AttackPose.vector(if after then data.joints[after].at else data.tip)
		out[i] = (there - here).Magnitude
		total += out[i]
	end
	return out, total
end

-- where the end is when the chain is pulled straight, seen from the root part; `turn` is how the body
-- is turned, which the flail turns with
function Chain.reach(data: any, model: CFrame, flail: { number }?, turn: CFrame): Vector3
	local _, total = lengths(data)
	return model * AttackPose.vector(data.joints[data.chain[1]].at) + turn * aim(flail) * total
end

function Chain.new(data: any): any
	local each, total = lengths(data)
	return setmetatable({ data = data, each = each, total = total, points = nil, before = nil, turns = {} }, Chain)
end

-- the shortest turn that takes the up axis of `frame` to `direction`
local function bend(frame: CFrame, direction: Vector3): CFrame
	local d = frame:VectorToObjectSpace(direction)
	local axis = Vector3.yAxis:Cross(d)
	if axis.Magnitude < 1e-4 then
		return if d.Y > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0)
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(d.Y, -1, 1)))
end

-- the hand is about to be somewhere else, so nothing is dragged along behind it
function Chain.reset(self)
	self.points, self.before = nil, nil
end

-- `model` and `root` are in the world; `flail` is nil while nothing drives it
function Chain.step(self, dt: number, model: CFrame, root: CFrame, flail: { number }?, weight: number)
	local start = model * AttackPose.vector(self.data.joints[self.data.chain[1]].at)
	local points, before = self.points, self.before
	if not points or (points[1] - start).Magnitude > FAR then
		points, before = { start }, { start }
		for i, length in self.each do
			points[i + 1] = points[i] - Vector3.new(0, length, 0)
			before[i + 1] = points[i + 1]
		end
		self.points, self.before = points, before
	end
	dt = math.min(dt, 1 / 20)
	local count = #points
	for i = 2, count do
		local velocity = (points[i] - before[i]) * DRAG
		before[i] = points[i]
		points[i] += velocity + GRAVITY * dt * dt
	end
	points[1] = start
	if flail then
		local goal = start + root:VectorToWorldSpace(aim(flail)) * self.total
		local pull = 1 - math.exp(-45 * weight * dt)
		points[count] = points[count]:Lerp(goal, pull)
	end
	for _ = 1, ROUNDS do
		for i, length in self.each do
			local gap = points[i + 1] - points[i]
			local fix = gap.Unit * (gap.Magnitude - length)
			if gap.Magnitude > 1e-3 then
				if i == 1 then
					points[2] -= fix
				else
					points[i] += fix * 0.5
					points[i + 1] -= fix * 0.5
				end
			end
		end
	end
	local frame = model.Rotation
	for i, name in self.data.chain do
		local turn = bend(frame, (points[i + 1] - points[i]).Unit)
		self.turns[name] = turn
		frame *= turn
	end
end

function Chain.turn(self, name: string): CFrame
	return self.turns[name] or CFrame.identity
end

return Chain
