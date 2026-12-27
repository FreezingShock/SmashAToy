-- Lets the camera see through what is overhead. Ceilings (tagged "Roof" by server/Ceiling and the winter
-- dressing) hide from a camera above them, so zooming out looks into the building; indoors they are
-- solid. Low roofs (tagged "LowRoof" by Ceiling.low: the shops', the Arcade doorways') go see-through
-- while the camera is high enough to meet them and they are over, or in the way of, what it looks at,
-- or it is looking into a shop from just outside.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MapLayout"))

local Roofs = {}

local CUT = Layout.wall.height - 2 -- just under the lowest beams
local AWAY = 3000 -- studs from the middle of the map: past this the camera is in another place, like the space room
local GHOST = 0.7 -- how see-through a low roof turns: still there, and the player shows under it
local FADE = 0.15 -- seconds to turn
local UNDER = 0.5 -- the camera this close below a low roof is already in it
local EAVES = 3 -- looking in from outside, a camera this far below still has the eaves in the way
local above = false

type Low = {
	low: Vector3, high: Vector3, -- the corners of its box
	near: number, -- how far outside its box a player still has it turn, to see in
	parts: { [BasePart]: true },
	signs: { [BasePart]: true }, -- those of the parts with words on them
	count: number,
	ghost: boolean,
	amount: number, -- 0 solid, GHOST see-through
}
local lows: { [string]: Low } = {}

local function apply(part: Instance)
	if part:IsA("BasePart") then
		part.LocalTransparencyModifier = if above then 1 else 0
	end
end

local function key(part: Instance): string
	return tostring(part:GetAttribute("RoofAt")) .. tostring(part:GetAttribute("RoofSize"))
end

local function add(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local name = key(part)
	local group = lows[name]
	if not group then
		local at, half = part:GetAttribute("RoofAt") :: Vector3, (part:GetAttribute("RoofSize") :: Vector3) / 2
		group = { low = at - half, high = at + half, near = (part:GetAttribute("RoofNear") :: number?) or 0, parts = {}, signs = {}, count = 0, ghost = false, amount = 0 }
		lows[name] = group
	end
	group.parts[part] = true
	group.count += 1
	part.LocalTransparencyModifier = group.amount
	if part:FindFirstChildWhichIsA("SurfaceGui") then
		group.signs[part] = true
	end
end

local function remove(part: Instance)
	local name = key(part)
	local group = lows[name]
	if group and group.parts[part :: any] then
		group.parts[part :: any] = nil
		group.signs[part :: any] = nil
		group.count -= 1
		if group.count == 0 then
			lows[name] = nil
		end
	end
end

-- whether the line from `a` to `b` passes through the box from `low` to `high`
local function crosses(a: Vector3, b: Vector3, low: Vector3, high: Vector3): boolean
	local from, to = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local start, step = (a :: any)[axis], (b :: any)[axis] - (a :: any)[axis]
		local least, most = (low :: any)[axis], (high :: any)[axis]
		if math.abs(step) < 1e-6 then
			if start < least or start > most then
				return false
			end
		else
			local t0, t1 = (least - start) / step, (most - start) / step
			from, to = math.max(from, math.min(t0, t1)), math.min(to, math.max(t0, t1))
		end
	end
	return from <= to
end

-- A sign's words do not fade with its board. They go only while the board itself is in the way, so a
-- shop's name stays up otherwise.
local function words(part: BasePart, eye: Vector3, seen: Vector3, ghost: boolean)
	local frame, half = part.CFrame, part.Size / 2
	local shown = not (ghost and crosses(frame:PointToObjectSpace(eye), frame:PointToObjectSpace(seen), -half, half))
	for _, child in part:GetChildren() do
		if child:IsA("SurfaceGui") and child.Enabled ~= shown then
			child.Enabled = shown
		end
	end
end

function Roofs.init()
	-- ceilings arrive later too: streaming, and rooms that grow
	CollectionService:GetInstanceAddedSignal("Roof"):Connect(apply)
	CollectionService:GetInstanceAddedSignal("LowRoof"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("LowRoof"):Connect(remove)
	for _, part in CollectionService:GetTagged("Roof") do
		apply(part)
	end
	for _, part in CollectionService:GetTagged("LowRoof") do
		add(part)
	end
end

function Roofs.update(dt: number)
	local camera = Workspace.CurrentCamera
	local eye = camera.CFrame.Position
	if eye.Magnitude > AWAY then
		return -- no ceiling is in view, and changing all of them costs the frame the camera comes back in
	end
	local now = eye.Y > CUT
	if now ~= above then
		above = now
		for _, part in CollectionService:GetTagged("Roof") do
			apply(part)
		end
	end

	local seen = camera.Focus.Position -- the player's head, or whatever a scene is looking at
	for _, group in lows do
		local low, high = group.low, group.high
		-- how far `seen` is from the box on the ground, 0 under it
		local out = Vector2.new(math.max(low.X - seen.X, seen.X - high.X, 0), math.max(low.Z - seen.Z, seen.Z - high.Z, 0)).Magnitude
		local ghost = seen.Y < high.Y
			and ((eye.Y > low.Y - UNDER and (out == 0 or crosses(eye, seen, low, high)))
				or (group.near > 0 and out <= group.near and eye.Y > low.Y - EAVES))
		if ghost or group.ghost then
			for part in group.signs do
				words(part, eye, seen, ghost)
			end
		end
		group.ghost = ghost
		local goal = if ghost then GHOST else 0
		if group.amount ~= goal then
			local step = GHOST * dt / FADE
			group.amount = if goal > group.amount then math.min(goal, group.amount + step) else math.max(goal, group.amount - step)
			for part in group.parts do
				part.LocalTransparencyModifier = group.amount
			end
		end
	end
end

return Roofs
