-- A camera that is handed from one move to the next without a jump. Each move only says where the
-- camera should be now (`step`). At a change of moves (`cut`) the camera keeps the place, the speed
-- and the turn it had, and what is left between that and the new move dies away smoothly. So nothing
-- lags behind, and nothing starts or stops with a jerk. `carry` takes it along to another place in
-- the world, for two places that look the same at the moment of the change.
local Glide = {}
Glide.__index = Glide

local ZERO = Vector3.zero

local function turnOf(rotation: CFrame): Vector3
	local axis, angle = rotation:ToAxisAngle()
	return if math.abs(angle) < 1e-5 then ZERO else axis * angle
end

local function rotation(turn: Vector3): CFrame
	return if turn.Magnitude < 1e-5 then CFrame.identity else CFrame.fromAxisAngle(turn.Unit, turn.Magnitude)
end

-- a critically damped spring back to nothing, exact for any length of frame
local function settle(x: any, v: any, rate: number, dt: number): (any, any)
	local fade, pull = math.exp(-rate * dt), v + x * rate
	return (x + pull * dt) * fade, (v - pull * (rate * dt)) * fade
end

function Glide.new(frame: CFrame, fov: number, now: number)
	return setmetatable({
		frame = frame, fov = fov, now = now,
		move = ZERO, turn = ZERO, zoom = 0, -- its speed: studs, radians (in its own directions) and degrees a second
		off = ZERO, offMove = ZERO, -- what is left of the last move
		tilt = ZERO, tiltMove = ZERO,
		wide = 0, wideMove = 0,
		rate = 4, new = false,
		last = nil :: CFrame?, lastFov = 0, -- the first place the new move asked for
	}, Glide)
end

export type Glide = typeof(Glide.new(CFrame.identity, 70, 0))

-- the next `step` belongs to another move. `rate` is how fast the old one is forgotten: about 5 / rate seconds
function Glide.cut(self: any, rate: number, carry: CFrame?)
	if carry then
		self.frame = carry * self.frame
		self.move = carry:VectorToWorldSpace(self.move)
	end
	self.rate, self.new, self.last = rate, true, nil
end

function Glide.step(self: any, now: number, target: CFrame, fov: number): (CFrame, number)
	local dt = math.clamp(now - self.now, 1e-3, 0.1)
	self.now = now
	if self.new then
		-- one more frame of the old move; the difference is what has to go
		self.new = false
		self.off = self.frame.Position + self.move * dt - target.Position
		self.tilt = turnOf(target.Rotation:Inverse() * self.frame.Rotation * rotation(self.turn * dt))
		self.wide = self.fov + self.zoom * dt - fov
		self.last, self.lastFov = target, fov
	else
		if self.last then
			-- now the new move's own speed is known too
			self.offMove = self.move - (target.Position - self.last.Position) / dt
			self.tiltMove = target:VectorToObjectSpace(self.frame:VectorToWorldSpace(self.turn)) - turnOf(self.last.Rotation:Inverse() * target.Rotation) / dt
			self.wideMove = self.zoom - (fov - self.lastFov) / dt
			self.last = nil
		end
		self.off, self.offMove = settle(self.off, self.offMove, self.rate, dt)
		self.tilt, self.tiltMove = settle(self.tilt, self.tiltMove, self.rate, dt)
		self.wide, self.wideMove = settle(self.wide, self.wideMove, self.rate, dt)
	end
	local frame = CFrame.new(target.Position + self.off) * target.Rotation * rotation(self.tilt)
	self.move = (frame.Position - self.frame.Position) / dt
	self.turn = turnOf(self.frame.Rotation:Inverse() * frame.Rotation) / dt
	self.zoom = (fov + self.wide - self.fov) / dt
	self.frame, self.fov = frame, fov + self.wide
	return self.frame, self.fov
end

-- the small, slow wander of something that floats, in the camera's own directions; it never repeats
function Glide.float(now: number, amount: number): CFrame
	local x = math.sin(now * 0.83) + 0.6 * math.sin(now * 1.37 + 1.1)
	local y = math.sin(now * 0.71 + 2.3) + 0.6 * math.sin(now * 1.61 + 0.4)
	local roll = math.sin(now * 0.47 + 0.9) + 0.5 * math.sin(now * 0.93)
	return CFrame.new(x * 0.35 * amount, y * 0.28 * amount, 0) * CFrame.Angles(math.rad(y * 0.45 * amount), math.rad(-x * 0.55 * amount), math.rad(roll * 0.9 * amount))
end

return Glide
