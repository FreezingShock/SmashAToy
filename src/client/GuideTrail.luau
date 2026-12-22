-- The goal trail in voxels: neon arrowheads that march along the floor to the goal, two cubes that
-- twist round each other between them, and over the goal a big arrow in a ring. Guide.luau says where to.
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
local FAR = CFrame.new(0, 3000, 0) -- where unused cubes wait
local WHITE = Color3.new(1, 1, 1)
local FEET = 3.2 -- studs left free in front of the player
local RING, RING_CUBES = 3.2, 12
local ARROW_Y = 7.5
local REROUTE = 1.5 -- studs walked before the way is worked out again

local GuideTrail = {}

type Voxel = { part: Part, size: number, shade: number }
type Group = { id: number, at: Vector3, yaw: number, cubes: { Voxel }, sparks: { Voxel } }

local folder: Folder? = nil
local groups: { Group } = {}
local ring: { Voxel } = {}
local arrow: { { voxel: Voxel, x: number, y: number, row: number } } = {}
local glow: Beam, lamp: PointLight, hub: Part
local length = T.length

local look: Looks.Look? = nil
local ramp: { Color3 } = {} -- SHADES colors, then the same ones lit up by the wave
local field: Walkways.Field? = nil
local route: Walkways.Route? = nil
local routedAt = Vector3.one * math.huge
local fade, grown, march = 0, 0, 0
local boost = 0 -- 1 while SHOW ME swells it

local parts: { BasePart } = {}
local frames: { CFrame } = {}

local function voxel(parent: Instance): Voxel
	local part = Instance.new("Part")
	part.Name = "TrailVoxel"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Material = Enum.Material.Neon
	part.Size = Vector3.one * CUBE
	part.CFrame = FAR
	part.Parent = parent
	return { part = part, size = CUBE, shade = -1 }
end

local function build()
	local made = Instance.new("Folder")
	made.Name = "GoalTrail"
	folder = made
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		length = T.phoneLength
	end
	for i = 1, math.ceil(length / T.gap) + 1 do
		local group: Group = { id = -1, at = Vector3.zero, yaw = 0, cubes = {}, sparks = {} }
		for k = 1, #Looks.Chevron do
			group.cubes[k] = voxel(made)
		end
		for k = 1, 2 do
			group.sparks[k] = voxel(made)
		end
		groups[i] = group
	end
	for i = 1, RING_CUBES do
		ring[i] = voxel(made)
	end
	-- the arrow is a model, so one outline keeps it in sight behind walls
	local model = Instance.new("Model")
	model.Name = "GoalArrow"
	model.Parent = made
	for row, line in Looks.Arrow do
		for column = 1, #line do
			if string.sub(line, column, column) == "#" then
				table.insert(arrow, { voxel = voxel(model), x = (column - (#line + 1) / 2) * STEP, y = ((#Looks.Arrow + 1) / 2 - row) * STEP, row = row })
			end
		end
	end
	local outline = Instance.new("Highlight")
	outline.Adornee = model
	outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	outline.FillTransparency, outline.OutlineColor, outline.OutlineTransparency = 1, WHITE, 0.1
	outline.Parent = model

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
	glow.Transparency = NumberSequence.new(0.45, 1)
	glow.Parent = hub
	lamp = Instance.new("PointLight")
	lamp.Range, lamp.Shadows = 18, false
	lamp.Parent = hub
end

local function put(v: Voxel, frame: CFrame, size: number)
	if size < 0.05 then
		frame = FAR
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
		ramp[Looks.SHADES + i] = ramp[i]:Lerp(WHITE, 0.55)
	end
	for _, group in groups do
		for _, v in group.cubes do
			v.shade = -1
		end
		for _, v in group.sparks do
			v.part.Color = new.spark
		end
	end
	for _, v in ring do
		v.shade = -1
	end
	for _, piece in arrow do
		piece.voxel.shade = -1
	end
	glow.Color = ColorSequence.new(new.main)
	lamp.Color = new.main
end

local function putAway()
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
	for _ = 1, #groups do
		local group = groups[id % #groups + 1]
		local left = id * T.gap - march
		local walked = way.length - left -- from the player's feet
		local place, dir, seg = Walkways.at(way, math.max(0, left), hint)
		hint = seg
		-- small at the feet and at both ends of what is shown, and only as far as it has grown
		local size = math.min((walked - FEET) / 3, (left - 1.5) / 3, (length - walked) / 14, 1)
		size = if size <= 0 then 0 else size * pop((grown - walked) / 12) * scale
		local yaw = math.atan2(dir.X, dir.Z)
		place += Vector3.new(0, Walkways.floor(place.X, place.Z), 0)
		if group.id ~= id then
			group.id, group.at, group.yaw = id, place, yaw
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
		local shade = math.floor((left / T.stripe - (if still then 0 else now * 0.25)) * Looks.SHADES)
		local lit = if wave > 0.35 and not calm then Looks.SHADES else 0
		local side = CUBE * size
		for k, spot in Looks.Chevron do
			local v = group.cubes[k]
			-- the point of the arrow rides highest, so it reads from low down too
			local lift = 0.3 + side / 2 + (spot[2] + 1) * 0.16 + wave * (0.7 + spot[2] * 0.25)
			put(v, base * CFrame.new(spot[1] * STEP * size, lift, spot[2] * STEP * size), side)
			paint(v, (shade + math.abs(spot[1]) * 3) % Looks.SHADES + 1 + lit)
		end
		local turn = if still then 0 else now * 4 + left * 0.35
		for k, v in group.sparks do
			local angle = turn + k * math.pi
			put(v, base * CFrame.new(math.cos(angle) * 1.7 * size, 1.25 + math.sin(angle) * 0.75, -T.gap / 2) * CFrame.Angles(angle, 0, angle), 0.42 * size)
		end
		id += 1
	end
end

local function stepGoal(way: Walkways.Route, now: number, still: boolean, scale: number)
	local size = pop((grown - math.min(way.length, length)) / 25) * scale
	local spot = way.points[#way.points]
	local floor = spot + Vector3.new(0, Walkways.floor(spot.X, spot.Z), 0)
	local eye = Workspace.CurrentCamera.CFrame.Position
	local bob, sway = 0, 0
	if not still then
		-- drops quickly and floats back up, like something pointing
		bob, sway = math.abs(math.sin(now * 2.6)) * 1.5, math.sin(now * 1.7) * 0.45
	end
	local facing = CFrame.new(floor + Vector3.new(0, ARROW_Y + bob, 0)) * CFrame.Angles(0, math.atan2(eye.X - spot.X, eye.Z - spot.Z) + sway, 0)
	-- far away it grows, so it can still be made out
	local big = size * math.clamp((eye - spot).Magnitude / 60, 1, 2.2)
	for _, piece in arrow do
		put(piece.voxel, facing * CFrame.new(piece.x * big, piece.y * big, 0), CUBE * big)
		-- the colors run down it, toward the point
		paint(piece.voxel, math.floor((-piece.row / 14 + (if still then 0 else now * 0.45)) * Looks.SHADES) % Looks.SHADES + 1)
	end
	for i, v in ring do
		local angle = i / RING_CUBES * 2 * math.pi + (if still then 0 else now * 0.9)
		local hop = if still then 0 else math.max(0, math.sin(now * 3 + i / RING_CUBES * 4 * math.pi)) * 0.7
		put(v, CFrame.new(floor) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0.65 + hop, RING * size), 0.7 * size)
		paint(v, math.floor(i / RING_CUBES * Looks.SHADES + (if still then 0 else now * 10)) % Looks.SHADES + 1)
	end
	hub.CFrame = CFrame.new(floor)
	glow.Width0, glow.Width1 = 5 * size, 3 * size
	lamp.Brightness = 1.6 * math.clamp(size, 0, 1)
end

-- `to` nil hides it. `from` is where the player stands. A new field or look: the old trail leaves,
-- then the new one shoots out from the player's feet.
function GuideTrail.update(dt: number, from: Vector3?, to: Walkways.Field?, dressed: Looks.Look?)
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
	stepGoal(route, now, still, scale)
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(parts)
	table.clear(frames)
end

-- the player got there
function GuideTrail.arrived()
	if route and look and fade > 0 then
		Particles.play("collect", route.points[#route.points] + Vector3.new(0, 3, 0), { color = look.main, scale = 1.6 })
	end
end

return GuideTrail
