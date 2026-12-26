-- What is in the camera's way, and the way from the title screen's camera into the character
-- (Panorama.fly). Parts are tested by their boxes, not with a raycast: walls, roofs and shop
-- fronts that no query can touch still fill the screen.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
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
-- the view handed back after a scene (Sight.giveBack)
local DOWN, UP = math.rad(-35), math.rad(10) -- never steeper than this, whatever the scene left
local BACK = 12 -- studs behind their head
local TIGHT = 7 -- less room than this behind them, and it looks another way
local SMALL = 2 -- a part whose half diagonal is less than this, such as a machine's joystick, is no wall
local TURNS = { 0, 45, -45, 90, -90, 135, -135, 180 } -- degrees off the way they were looking
local HOLD = 0.4 -- seconds it is held, while Roblox's own camera settles

-- `x`, `y`, `z` and `reach` are the sphere round a part, in plain numbers so most are passed over fast
export type Solid = { frame: CFrame, half: Vector3, x: number, y: number, z: number, reach: number, part: BasePart? }

export type Flight = {
	from: CFrame,
	to: CFrame,
	bow: Vector3, -- how far the middle of the way swings out, zero for a straight line
	dip: boolean, -- the screen goes dark for the cut to `from`
}

-- everything that would be seen, but the players themselves
function Sight.solids(under: Instance?): { Solid }
	local bodies = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(bodies, player.Character)
		end
	end
	local solids: { Solid } = {}
	for _, part in (under or Workspace):GetDescendants() do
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
				table.insert(solids, { frame = frame, half = half, x = at.X, y = at.Y, z = at.Z, reach = half.Magnitude, part = part })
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

-- how far along from `a` to `b` (0 to 1) the line meets a part's box grown by `room`, or nil
local function meets(solid: Solid, a: Vector3, b: Vector3, room: number?): number?
	local from = solid.frame:PointToObjectSpace(a)
	local along = solid.frame:PointToObjectSpace(b) - from
	local enter, leave = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local start, move = (from :: any)[axis], (along :: any)[axis]
		local half = (solid.half :: any)[axis] + (room or ROOM)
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

Sight.meets = meets

function Sight.clear(solids: { Solid }, a: Vector3, b: Vector3): boolean
	for _, solid in near(solids, a, b) do
		if meets(solid, a, b) then
			return false
		end
	end
	return true
end

-- how much of the way from `head` to `eye` is free (0 to 1)
local function free(solids: { Solid }, head: Vector3, eye: Vector3): number
	local reach = 1
	for _, solid in near(solids, head, eye) do
		local met = meets(solid, head, eye)
		-- something they stand in (0) is not behind them
		if met and met > 0 then
			reach = math.min(reach, met)
		end
	end
	return reach
end

-- the camera behind someone standing at `at`, drawn in if a wall is behind them
function Sight.view(at: CFrame, solids: { Solid }?, high: boolean?): CFrame
	local head = at.Position + Vector3.new(0, 1.5, 0)
	local eye = at.Position - at.LookVector * 12 + Vector3.new(0, if high then 7 else 6, 0)
	return CFrame.lookAt(head:Lerp(eye, free(solids or Sight.solids(), head, eye)), head)
end

-- The view to hand back to someone standing at `at` who was looking along `toward`: behind their
-- head, not steep, and turned another way only if a wall is right behind them.
function Sight.behind(at: CFrame, toward: Vector3, known: { Solid }?): CFrame
	local solids = {}
	for _, solid in known or Sight.solids() do
		if solid.reach >= SMALL then
			table.insert(solids, solid)
		end
	end
	local head = at.Position + Vector3.new(0, 1.5, 0)
	local flat = Vector3.new(toward.X, 0, toward.Z)
	if flat.Magnitude < 0.05 then
		flat = Vector3.new(at.LookVector.X, 0, at.LookVector.Z) -- straight down or up says nothing
	end
	local heading = math.atan2(-flat.X, -flat.Z)
	local pitch = math.clamp(math.asin(math.clamp(toward.Unit.Y, -1, 1)), DOWN, UP)
	local best, most = head, -1
	for _, turn in TURNS do
		local way = (CFrame.Angles(0, heading + math.rad(turn), 0) * CFrame.Angles(pitch, 0, 0)).LookVector
		local eye = head - way * BACK
		local reach = free(solids, head, eye)
		if reach > most then
			best, most = head:Lerp(eye, reach), reach
		end
		if reach * BACK >= TIGHT then
			break
		end
	end
	return CFrame.lookAt(best, head)
end

local holding = 0

-- Where Roblox's camera ends up for someone whose head is at `focus`, wanting to stand at `eye` (PR 549): drawn
-- in to whatever its own camera would not see past
function Sight.drawn(focus: Vector3, eye: Vector3, body: Instance): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { body }
	for _ = 1, 8 do
		params.FilterDescendantsInstances = skip
		local hit = Workspace:Raycast(focus, eye - focus, params)
		if not hit then
			break
		end
		local part = hit.Instance :: BasePart
		-- glass, glows and small trim are looked past. A large part that stops a body is solid even unseen: the
		-- sell booth's is, and the awning over it cannot be hit by a ray at all
		local large = math.max(part.Size.X, part.Size.Y, part.Size.Z) >= 4
		if (large and part.CanCollide) or (part.Transparency <= 0.25 and (large or part.CanCollide)) then
			return focus + (eye - focus).Unit * math.max(2, (hit.Position - focus).Magnitude - 1)
		end
		table.insert(skip, part)
	end
	return eye
end

-- degrees either side of the goal, nearest first, and how far down the view may look
local OFF = { 0, 8, -8, 16, -16, 24, -24, 32, -32, 40, -40 }
local TILT = { -14, -22, -30, -7 }
local BODY = 2.5 -- studs from their head within which the sight to a toy goes through them

-- The way to look for someone at `head`, zoomed `far` out, to have `toy` in view: the angle nearest to the line
-- from them to it at which the camera stands all the way out, sees the toy and is not looking through them.
-- nil where there is none.
function Sight.toward(head: Vector3, toy: Instance, far: number, body: Instance, known: { Solid }?): Vector3?
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in toy:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < CLEAR then
			low, high = low:Min(part.Position), high:Max(part.Position)
		end
	end
	if low.X > high.X then
		return nil
	end
	local target = (low + high) / 2
	local solids = {}
	for _, solid in known or Sight.solids() do
		local part = solid.part
		if solid.reach >= SMALL and not (part and (part:IsDescendantOf(toy) or part:IsDescendantOf(body))) then
			table.insert(solids, solid)
		end
	end
	local to = target - head
	local heading = math.atan2(-to.X, -to.Z)
	for _, off in OFF do
		for _, tilt in TILT do
			local way = (CFrame.Angles(0, heading + math.rad(off), 0) * CFrame.Angles(math.rad(tilt), 0, 0)).LookVector
			local eye = head - way * far
			local spare = head - way * (far + math.min(far, 2)) -- a little to spare
			if Sight.drawn(head, spare, body) ~= spare then
				continue
			end
			local line = target - eye
			local nearest = eye + line.Unit * math.clamp((head - eye):Dot(line.Unit), 0, line.Magnitude)
			if far > 3 and (nearest - head).Magnitude < BODY then
				continue
			end
			local hidden = false
			for _, solid in near(solids, eye, target) do
				local met = meets(solid, eye, target, 0)
				hidden = hidden or (met ~= nil and met > 0)
			end
			if not hidden then
				return way
			end
		end
	end
	return nil
end

-- Brings a player zoomed `far` out in to `near` studs while `holds`, then puts their zoom back. Roblox keeps
-- a zoom that was cut short, so it is pushed out again before the old limits return.
function Sight.closer(near: number, far: number, holds: () -> boolean)
	local player = Players.LocalPlayer
	local most, least = player.CameraMaxZoomDistance, player.CameraMinZoomDistance
	player.CameraMaxZoomDistance = math.max(least, near)
	task.spawn(function()
		repeat
			task.wait(0.2)
		until not holds()
		local back = math.min(far, most)
		player.CameraMaxZoomDistance = most
		player.CameraMinZoomDistance = back
		task.wait(0.2)
		player.CameraMinZoomDistance = least
	end)
end

-- Puts Roblox's camera at `view`. It is held for a moment, because Roblox's own camera script may
-- still be settling. On a touch screen that camera is switched off meanwhile: its follow camera
-- undoes a turn it did not make, and switched back on it starts from wherever it is. A scene that
-- already has the camera, or takes it meanwhile, keeps it.
function Sight.hold(view: CFrame, focus: Vector3)
	holding += 1
	local mine = holding
	local camera = Workspace.CurrentCamera
	task.spawn(function()
		local started, held = os.clock(), false
		local function ours(): boolean
			return held and (camera.CFrame.Position - view.Position).Magnitude < 0.05
		end
		repeat
			if camera.CameraType ~= Enum.CameraType.Scriptable or ours() then
				if UserInputService.TouchEnabled then
					camera.CameraType = Enum.CameraType.Scriptable
					held = true
				end
				camera.CFrame, camera.Focus = view, CFrame.new(focus)
			end
			RunService.RenderStepped:Wait()
		until mine ~= holding or os.clock() - started > HOLD
		if camera.CameraType == Enum.CameraType.Scriptable and ours() then
			camera.CameraType = Enum.CameraType.Custom
		end
	end)
end

-- The end of a scene that had the camera. Without this Roblox carries on from wherever the scene
-- left it: looking down a shaft, or from inside a machine. `before` is the player's view from
-- before the scene, or wherever it should be looking now.
function Sight.giveBack(before: CFrame)
	Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		Sight.hold(Sight.behind(root.CFrame, before.LookVector), root.Position + Vector3.new(0, 1.5, 0))
	end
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
