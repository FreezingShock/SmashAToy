-- What is in the camera's way, and the way from the title screen's camera into the character
-- (Panorama.fly). Parts are tested by their boxes, not with a raycast: walls, roofs and shop
-- fronts that no query can touch still fill the screen.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Sight = {}

local ROOM = 1.2 -- studs kept between the camera's path and anything solid
local CLEAR = 0.8 -- this see-through or more, a part hides nothing
local FAR = 80 -- a longer flight than this is a blur, so it dips instead
-- the short way in, when the long one is blocked: how far behind and above the landing it starts
local STEPS = { Vector2.new(8, 3), Vector2.new(5, 2), Vector2.new(2.5, 1) }
local KEEP = 7 -- studs a straight flight stays from their head, so they never fill the screen
local BRUSH = 6.6 -- closer than this after all, and it dips instead
local BOWS = { 2, 4, 6, 8, 10 } -- how far the path's middle may swing out to manage that
local LOOKS = 24 -- places a bowed path is checked at

-- `x`, `y`, `z` and `reach` are the sphere round a part, in plain numbers so most are passed over fast
export type Solid = { frame: CFrame, half: Vector3, x: number, y: number, z: number, reach: number }

export type Flight = {
	from: CFrame,
	to: CFrame,
	bow: Vector3, -- how far the middle of the way swings out, zero for a straight line
	dip: boolean, -- the screen goes dark for the cut to `from`
}

-- everything that would be seen, but the players themselves
function Sight.solids(): { Solid }
	local bodies = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(bodies, player.Character)
		end
	end
	local solids: { Solid } = {}
	for _, part in Workspace:GetDescendants() do
		-- Terrain is a BasePart the size of the whole place, and the game has no voxels in it
		if part:IsA("BasePart") and not part:IsA("Terrain") and part.Transparency < CLEAR then
			local body = false
			for _, character in bodies do
				body = body or part:IsDescendantOf(character)
			end
			if not body then
				local half = part.Size / 2
				local frame = part.CFrame
				local at = frame.Position
				table.insert(solids, { frame = frame, half = half, x = at.X, y = at.Y, z = at.Z, reach = half.Magnitude })
			end
		end
	end
	return solids
end

-- the parts whose spheres come near the line from `a` to `b`, or within `wide` more of it
local function near(solids: { Solid }, a: Vector3, b: Vector3, wide: number?): { Solid }
	local ax, ay, az = a.X, a.Y, a.Z
	local dx, dy, dz = b.X - ax, b.Y - ay, b.Z - az
	local length = dx * dx + dy * dy + dz * dz
	local out = {}
	for _, solid in solids do
		local px, py, pz = solid.x - ax, solid.y - ay, solid.z - az
		local t = if length > 0 then math.clamp((px * dx + py * dy + pz * dz) / length, 0, 1) else 0
		px, py, pz = px - dx * t, py - dy * t, pz - dz * t
		local reach = solid.reach + ROOM * 2 + (wide or 0)
		if px * px + py * py + pz * pz <= reach * reach then
			table.insert(out, solid)
		end
	end
	return out
end

-- how far along from `a` to `b` (0 to 1) the line meets a part's box grown by `ROOM`, or nil
local function meets(solid: Solid, a: Vector3, b: Vector3): number?
	local from = solid.frame:PointToObjectSpace(a)
	local along = solid.frame:PointToObjectSpace(b) - from
	local enter, leave = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local start, move = (from :: any)[axis], (along :: any)[axis]
		local half = (solid.half :: any)[axis] + ROOM
		if math.abs(move) < 1e-6 then
			if math.abs(start) > half then
				return nil
			end
		else
			local one, two = (-half - start) / move, (half - start) / move
			enter = math.max(enter, math.min(one, two))
			leave = math.min(leave, math.max(one, two))
			if enter > leave then
				return nil
			end
		end
	end
	return enter
end

function Sight.clear(solids: { Solid }, a: Vector3, b: Vector3): boolean
	for _, solid in near(solids, a, b) do
		if meets(solid, a, b) then
			return false
		end
	end
	return true
end

-- the camera behind someone standing at `at`, drawn in if a wall is behind them
function Sight.view(at: CFrame, solids: { Solid }?, high: boolean?): CFrame
	local head = at.Position + Vector3.new(0, 1.5, 0)
	local eye = at.Position - at.LookVector * 12 + Vector3.new(0, if high then 7 else 6, 0)
	local reach = 1
	for _, solid in near(solids or Sight.solids(), head, eye) do
		local met = meets(solid, head, eye)
		-- something they stand in (0) is not behind them
		if met and met > 0 then
			reach = math.min(reach, met)
		end
	end
	return CFrame.lookAt(head:Lerp(eye, reach), head)
end

-- where the camera is `alpha` (0 to 1) of the way through a flight
function Sight.at(flight: Flight, alpha: number): CFrame
	return flight.from:Lerp(flight.to, alpha) + flight.bow * math.sin(math.pi * alpha)
end

-- how near a flight comes to `point`
local function nearest(flight: Flight, point: Vector3): number
	local least = math.huge
	for step = 0, LOOKS do
		least = math.min(least, (Sight.at(flight, step / LOOKS).Position - point).Magnitude)
	end
	return least
end

local function open(solids: { Solid }, flight: Flight): boolean
	for step = 1, LOOKS do
		local a, b = Sight.at(flight, (step - 1) / LOOKS), Sight.at(flight, step / LOOKS)
		if not Sight.clear(solids, a.Position, b.Position) then
			return false
		end
	end
	return true
end

-- a clear straight flight that would brush past their head swings out over or beside them
local function around(solids: { Solid }, flight: Flight, at: CFrame): Flight
	local head = at.Position + Vector3.new(0, 1.5, 0)
	local least = nearest(flight, head)
	if least >= KEEP then
		return flight
	end
	local side = (flight.to.Position - flight.from.Position):Cross(Vector3.yAxis)
	local ways = { Vector3.yAxis }
	if side.Magnitude > 0.1 then
		table.insert(ways, side.Unit)
		table.insert(ways, -side.Unit)
	end
	local best = flight
	for _, reach in BOWS do
		for _, way in ways do
			local bowed: Flight = { from = flight.from, to = flight.to, bow = way * reach, dip = false }
			local now = nearest(bowed, head)
			if now > least + 0.25 and open(solids, bowed) then
				if now >= KEEP then
					return bowed
				end
				best, least = bowed, now
			end
		end
	end
	return best
end

-- the flight from the camera at `from` to behind someone at `at`. Straight there if nothing is
-- in the way, bowed out if it would brush past them or if that clears what is; otherwise a dip to dark and a short run in from just behind where it lands.
function Sight.plan(from: CFrame, at: CFrame, known: { Solid }?): Flight
	local solids = known or Sight.solids()
	local to = Sight.view(at, solids)
	local head = at.Position + Vector3.new(0, 1.5, 0)
	local apart = (from.Position - head).Magnitude >= KEEP -- the tour camera is not on top of them
	if apart and (to.Position - from.Position).Magnitude <= FAR and Sight.clear(solids, from.Position, to.Position) then
		local flight = around(solids, { from = from, to = to, bow = Vector3.zero, dip = false }, at)
		if nearest(flight, head) >= BRUSH then
			return flight
		end
	end
	-- something thin is in the way, such as a candy cane: past it on a bow
	if apart and (to.Position - from.Position).Magnitude <= FAR then
		local side = (to.Position - from.Position):Cross(Vector3.yAxis)
		local close = near(solids, from.Position, to.Position, BOWS[#BOWS])
		for _, reach in BOWS do
			for _, way in if side.Magnitude > 0.1 then { Vector3.yAxis, side.Unit, -side.Unit } else { Vector3.yAxis } do
				local bowed: Flight = { from = from, to = to, bow = way * reach, dip = false }
				if nearest(bowed, head) >= KEEP and open(close, bowed) then
					return bowed
				end
			end
		end
	end
	for _, step in STEPS do
		local start = to * CFrame.new(0, step.Y, step.X)
		if Sight.clear(solids, start.Position, to.Position) then
			return { from = start, to = to, bow = Vector3.zero, dip = true }
		end
	end
	return { from = to, to = to, bow = Vector3.zero, dip = true }
end

return Sight
