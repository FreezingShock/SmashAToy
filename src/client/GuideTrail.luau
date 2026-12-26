-- The goal trail in voxels: neon arrowheads that march along the floor to the goal, and a big arrow
-- over it (not over the smash pad). Every arrow moves, hops and turns as one solid piece. Guide.luau says where to.
--
-- Made to stay cheap: a fixed set of parts moved together, colors in steps, and a new route only
-- when the player has moved. Every arrowhead keeps its own number, so when the way changes it
-- glides to its new place instead of jumping.
-- "Reduce motion" holds it still; "Reduce flashing" takes the bright wave out.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Looks = require(Shared:WaitForChild("TrailLooks"))
local Walkways = require(Shared:WaitForChild("Walkways"))

local Anim = require(script.Parent.Anim)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)

local T = Looks.Trail
local CUBE, STEP = Looks.CUBE, Looks.STEP
local BOB = 0.7 -- studs the big arrow floats up and down
local FAR = CFrame.new(0, 3000, 0) -- where unused cubes wait, each in a place of its own
local WHITE = Color3.new(1, 1, 1)
local FEET = 3.2 -- studs left free in front of the player
local LAST = 1.3 -- studs before the end where one arrowhead stays put, so there is always one to walk up to
local BIG, BIG_STEP = CUBE * Looks.BIG, STEP * Looks.BIG
local HALF = BIG_STEP * #Looks.Arrow / 2 + 0.1 -- of the big arrow's height
local ARROW_Y = 6
local CLOSE, CLEAR = 14, 30 -- studs from the camera at which the light under an arrow over something is out, and full
local HIGHEST = 15 -- anything taller keeps its arrow in front of it, clear of the ceiling
local YIELD = 0.25 -- seconds the big arrow takes to shrink away for a sign
local UNDER = 9 -- studs to the side within which the big arrow and a sign mean the same thing
local SIZES = 10 -- the big arrow grows in steps of a tenth, so its cubes are seldom resized
local REROUTE = 2.5 -- studs walked before the way is worked out again

local GuideTrail = {}

type Voxel = { part: Part, size: number, shade: number, rest: CFrame }
type Group = { id: number, at: Vector3, yaw: number, cubes: { Voxel } }

local folder: Folder? = nil
local groups: { Group } = {}
local last: Group
local arrow: { { voxel: Voxel, x: number, y: number, row: number } } = {}
local hung: Vector3? = nil -- where the big arrow hangs, gliding when that changes
local hungSize = 0
local glow: Beam, lamp: PointLight, hub: Part
local length = T.length

local look: Looks.Look? = nil
local ramp: { Color3 } = {} -- SHADES colors, then the same ones lit up by the wave
local field: Walkways.Field? = nil
local route: Walkways.Route? = nil
local routedAt = Vector3.one * math.huge
local fade, grown, march = 0, 0, 0
local boost = 0 -- 1 while SHOW ME swells it
local signed = false -- a sign hangs over the goal and points at it already (Prompts)
local yielded = 0 -- 1 when the big arrow has shrunk away for it

local parts: { BasePart } = {}
local frames: { CFrame } = {}

local made = 0
local function voxel(parent: Instance): Voxel
	made += 1
	local rest = FAR * CFrame.new(made * 2, 0, 0)
	local part = Instance.new("Part")
	part.Name = "TrailVoxel"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Material = Enum.Material.Neon
	part.Size = Vector3.one * CUBE
	part.CFrame = rest
	part.Parent = parent
	return { part = part, size = CUBE, shade = -1, rest = rest }
end

local function build()
	local made = Instance.new("Folder")
	made.Name = "GoalTrail"
	folder = made
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		length = T.phoneLength
	end
	local function arrowhead(): Group
		local group: Group = { id = -1, at = Vector3.zero, yaw = 0, cubes = {} }
		for k = 1, #Looks.Chevron do
			group.cubes[k] = voxel(made)
		end
		return group
	end
	for i = 1, math.ceil(length / T.gap) + 1 do
		groups[i] = arrowhead()
	end
	last = arrowhead()
	local model = Instance.new("Model")
	model.Name = "GoalArrow"
	model.Parent = made
	for row, line in Looks.Arrow do
		for column = 1, #line do
			if string.sub(line, column, column) == "#" then
				table.insert(arrow, { voxel = voxel(model), x = (column - (#line + 1) / 2) * BIG_STEP, y = ((#Looks.Arrow + 1) / 2 - row) * BIG_STEP, row = row })
			end
		end
	end

	-- a soft column of light under the arrow
	hub = Instance.new("Part")
	hub.Name = "GoalGlow"
	hub.Size, hub.Transparency = Vector3.one, 1
	hub.Anchored, hub.CanCollide, hub.CanTouch, hub.CanQuery, hub.CastShadow = true, false, false, false, false
	hub.CFrame = FAR
	hub.Parent = made
	local low, high = Instance.new("Attachment"), Instance.new("Attachment")
	low.Position, high.Position = Vector3.new(0, 0.1, 0), Vector3.new(0, 16, 0)
	low.Parent, high.Parent = hub, hub
	glow = Instance.new("Beam")
	glow.Attachment0, glow.Attachment1 = low, high
	glow.FaceCamera, glow.Segments = true, 1
	glow.LightEmission, glow.LightInfluence = 1, 0
	glow.Transparency = NumberSequence.new(0.65, 1)
	glow.Parent = hub
	lamp = Instance.new("PointLight")
	lamp.Range, lamp.Shadows = 12, false
	lamp.Parent = hub
end

local function put(v: Voxel, frame: CFrame, size: number)
	if size < 0.05 then
		frame = v.rest
	elseif math.abs(size - v.size) > 0.02 then
		v.size = size
		v.part.Size = Vector3.one * size
	end
	table.insert(parts, v.part)
	table.insert(frames, frame)
end

local function paint(v: Voxel, shade: number)
	if v.shade ~= shade then
		v.shade = shade
		v.part.Color = ramp[shade]
	end
end

local function dress(new: Looks.Look)
	look = new
	ramp = Looks.ramp(new.colors)
	for i = 1, Looks.SHADES do
		ramp[Looks.SHADES + i] = ramp[i]:Lerp(WHITE, 0.3)
	end
	for _, group in groups do
		for _, v in group.cubes do
			v.shade = -1
		end
	end
	for _, v in last.cubes do
		v.shade = -1
	end
	for _, piece in arrow do
		piece.voxel.shade = -1
	end
	glow.Color = ColorSequence.new(new.main)
	lamp.Color = new.main
end

local function putAway()
	hung, yielded = nil, 0
	if last then
		last.id = -1
	end
	for _, group in groups do
		group.id = -1
	end
	if folder then
		folder.Parent = nil
	end
end

-- a small overshoot, so things pop into place
local function pop(t: number): number
	t = math.clamp(t, 0, 1)
	return 1 + 2.4 * (t - 1) ^ 3 + 1.4 * (t - 1) ^ 2
end

function GuideTrail.swell(on: boolean)
	boost = if on then 1 else 0
end

local function stepTrail(way: Walkways.Route, dt: number, now: number, still: boolean, scale: number)
	local calm = still or Settings.on("calm")
	local glide = 1 - math.exp(-14 * dt)
	local first = math.max(2.2, way.length - length)
	local id = math.ceil((first + march) / T.gap)
	local hint: number? = nil
	for n = 0, #groups do
		-- the planted one first, since places are looked up from the goal outward
		local planted = n == 0
		local group = if planted then last else groups[id % #groups + 1]
		local left = if planted then LAST else id * T.gap - march
		local number = if planted then 0 else id
		local walked = way.length - left -- from the player's feet
		local place, dir, seg = Walkways.at(way, math.max(0, left), hint)
		hint = seg
		-- small at the feet and at both ends of what is shown, and only as far as it has grown.
		-- The marching ones shrink away behind the planted one.
		local size = if planted then math.min(walked, (length - walked) / 14, 1)
			else math.min((walked - FEET) / 3, (left - 4) / 2, (length - walked) / 14, 1)
		size = if size <= 0 then 0 else size * pop((grown - walked) / 12) * scale
		local yaw = math.atan2(dir.X, dir.Z)
		place += Vector3.new(0, Walkways.floor(place.X, place.Z), 0)
		if group.id ~= number then
			group.id, group.at, group.yaw = number, place, yaw
		else
			group.at = group.at:Lerp(place, glide)
			group.yaw += ((yaw - group.yaw + math.pi) % (2 * math.pi) - math.pi) * glide
		end
		-- the wave: a hop and a flash of light that outruns the arrowheads
		local wave = 0
		if not still then
			local behind = (now * T.pulseSpeed - walked) % (T.pulse * T.pulseSpeed)
			wave = if behind < 16 then math.sin(behind / 16 * math.pi) else 0
		end
		local base = CFrame.new(group.at) * CFrame.Angles(0, group.yaw, 0)
		local shade = math.floor((left / T.stripe - (if still then 0 else now * 0.1)) * Looks.SHADES)
		local lit = if wave > 0.35 and not calm then Looks.SHADES else 0
		local side = CUBE * size
		-- one frame for the whole arrow: it hops with the wave, nose up, and its cubes never part
		local whole = base * CFrame.new(0, 0.45 + side / 2 + wave * 0.25, 0) * CFrame.Angles(-0.06 - wave * 0.05, 0, 0)
		for k, spot in Looks.Chevron do
			local v = group.cubes[k]
			put(v, whole * CFrame.new(spot[1] * STEP * size, 0, spot[2] * STEP * size), side)
			-- the gradient runs from its tail to its nose
			paint(v, (shade - spot[2] * 2) % Looks.SHADES + 1 + lit)
		end
		if not planted then
			id += 1
		end
	end
end

-- `over`: the top of what is lit up, when the arrow can hang above it
local function stepGoal(way: Walkways.Route, dt: number, now: number, still: boolean, scale: number, over: Vector3?, room: number?)
	-- read from the look, so a trail that is leaving keeps what it had
	if look and look.bare then
		hung = nil
		for _, piece in arrow do
			put(piece.voxel, piece.voxel.rest, 0)
		end
		glow.Width0, glow.Width1, lamp.Brightness = 0, 0, 0
		return
	end
	local size = pop((grown - math.min(way.length, length)) / 25) * scale
	local spot = way.points[#way.points]
	local floor = spot + Vector3.new(0, Walkways.floor(spot.X, spot.Z), 0)
	local eye = Workspace.CurrentCamera.CFrame.Position
	-- drops quickly and floats back up, like something pointing
	local bob = if still then 0 else math.abs(math.sin(now * 2)) * BOB
	-- far away it grows, so it can still be made out
	local big = math.round(size * math.clamp((eye - spot).Magnitude / 60, 1, 2.2) * SIZES) / SIZES
	local aim = floor + Vector3.new(0, ARROW_Y, 0)
	if over and over.Y < HIGHEST then
		aim = over + Vector3.new(0, 1.4 + HALF * big, 0)
	end
	if room and size > 0 then
		local least = if over and over.Y < HIGHEST then over.Y else floor.Y + 1
		local y = Walkways.offSign(room, eye, aim, HALF * big, BOB, least)
		if y then
			aim = Vector3.new(aim.X, y, aim.Z)
		else
			big = 0 -- the light on the goal still says where
		end
	end
	yielded = if still then (if signed then 1 else 0) else math.clamp(yielded + (if signed then dt else -dt) / YIELD, 0, 1)
	big = math.round(big * (1 - yielded) * SIZES) / SIZES
	local hang = if hung and not still then hung:Lerp(aim, 1 - math.exp(-10 * dt)) else aim
	hung, hungSize = hang, big
	local facing = CFrame.new(hang + Vector3.new(0, bob, 0)) * CFrame.Angles(0, math.atan2(eye.X - hang.X, eye.Z - hang.Z), 0)
	for _, piece in arrow do
		put(piece.voxel, facing * CFrame.new(piece.x * big, piece.y * big, 0), BIG * big)
		-- the colors run down it, toward the point
		paint(piece.voxel, math.floor((-piece.row / 14 + (if still then 0 else now * 0.2)) * Looks.SHADES) % Looks.SHADES + 1)
	end
	hub.CFrame = CFrame.new(floor)
	-- up close it would stand in front of what the arrow points at
	local beam = size * (if over then math.clamp(((eye - floor).Magnitude - CLOSE) / (CLEAR - CLOSE), 0, 1) else 1)
	glow.Width0, glow.Width1 = 2.2 * beam, 1.2 * beam
	lamp.Brightness = 0.8 * math.clamp(size, 0, 1)
end

-- `room` is the one whose smash pad sign the big arrow keeps off. `to` nil hides it. `from` is where the player stands. A new field or look: the old trail leaves,
-- then the new one shoots out from the player's feet.
function GuideTrail.update(dt: number, from: Vector3?, to: Walkways.Field?, dressed: Looks.Look?, over: Vector3?, room: number?)
	if to and not folder then
		build()
	end
	local still = Anim.reduced()
	if fade > 0 and (to ~= field or dressed ~= look or not from) then
		fade = if still then 0 else math.max(0, fade - dt / T.fade)
		if fade == 0 then
			putAway()
			field = nil
			return
		end
	elseif to and from and dressed then
		if fade == 0 then
			if to ~= field then
				field, route, routedAt = to, nil, Vector3.one * math.huge
			end
			if dressed ~= look then
				dress(dressed)
			end
			grown, march = if still then math.huge else 0, 0
		end
		if not ((from - routedAt).Magnitude <= REROUTE) then
			route, routedAt = Walkways.route(to, from), from
		end
		if not route then
			putAway()
			fade = 0
			return
		end
		Walkways.follow(route, from);
		(folder :: Folder).Parent = Workspace
		fade = 1
		grown += T.grow * dt
	else
		return
	end
	if not route then
		return
	end
	local now = os.clock()
	if not still then
		march += T.speed * (1 + boost * 1.6) * dt
	end
	local scale = fade * (1 + boost * (if still then 0.3 else 0.3 + 0.12 * math.sin(now * 10)))
	stepTrail(route, dt, now, still, scale)
	-- the arrow swells but does not throb
	stepGoal(route, dt, now, still, fade * (1 + boost * 0.3), over, room)
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(parts)
	table.clear(frames)
end

-- whether the big arrow stands between the camera and a point. It counts the whole height it bobs
-- over, so what hides behind it does not flicker.
function GuideTrail.covers(point: Vector3): boolean
	if not hung or fade == 0 or hungSize == 0 then
		return false
	end
	local eye = Workspace.CurrentCamera.CFrame.Position
	local far, near = (point - eye) * Vector3.new(1, 0, 1), (hung - eye) * Vector3.new(1, 0, 1)
	if near.Magnitude >= far.Magnitude or far:Dot(near) <= 0 then
		return false
	end
	local reach = HALF * hungSize + 0.8
	local passes = eye + (point - eye) * (near.Magnitude / far.Magnitude)
	local off = passes - hung
	return (off * Vector3.new(1, 0, 1)).Magnitude < reach and off.Y > -reach and off.Y < reach + BOB
end

-- whether the big arrow hangs over this very point
function GuideTrail.over(point: Vector3): boolean
	return hung ~= nil and fade > 0 and ((point - hung) * Vector3.new(1, 0, 1)).Magnitude < UNDER
end

-- A sign over the goal says more than the big arrow, and nothing keeps one from covering the other: the arrow makes
-- way while the sign is there. The arrowheads on the floor and the light on the goal stay.
function GuideTrail.makeWay(on: boolean)
	signed = on
end

-- the player got there
function GuideTrail.arrived()
	if route and look and fade > 0 then
		Particles.play("collect", route.points[#route.points] + Vector3.new(0, 3, 0), { color = look.main, scale = 1.6 })
	end
end

return GuideTrail
