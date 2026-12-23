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

-- `x`, `y`, `z` and `reach` are the sphere round a part, in plain numbers so most are passed over fast
export type Solid = { frame: CFrame, half: Vector3, x: number, y: number, z: number, reach: number }

export type Flight = {
	from: CFrame,
	to: CFrame,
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

-- the parts whose spheres come near the line from `a` to `b`
local function near(solids: { Solid }, a: Vector3, b: Vector3): { Solid }
	local ax, ay, az = a.X, a.Y, a.Z
	local dx, dy, dz = b.X - ax, b.Y - ay, b.Z - az
	local length = dx * dx + dy * dy + dz * dz
	local out = {}
	for _, solid in solids do
		local px, py, pz = solid.x - ax, solid.y - ay, solid.z - az
		local t = if length > 0 then math.clamp((px * dx + py * dy + pz * dz) / length, 0, 1) else 0
		px, py, pz = px - dx * t, py - dy * t, pz - dz * t
		local reach = solid.reach + ROOM * 2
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

-- the flight from the camera at `from` to behind someone at `at`. Straight there if nothing is
-- in the way; otherwise a dip to dark and a short run in from just behind where it lands.
function Sight.plan(from: CFrame, at: CFrame, known: { Solid }?): Flight
	local solids = known or Sight.solids()
	local to = Sight.view(at, solids)
	if (to.Position - from.Position).Magnitude <= FAR and Sight.clear(solids, from.Position, to.Position) then
		return { from = from, to = to, dip = false }
	end
	for _, step in STEPS do
		local start = to * CFrame.new(0, step.Y, step.X)
		if Sight.clear(solids, start.Position, to.Position) then
			return { from = start, to = to, dip = true }
		end
	end
	return { from = to, to = to, dip = true }
end

return Sight
