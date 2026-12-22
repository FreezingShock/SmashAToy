-- Sun rays through the skylights, and the dappled light under the leaves (komorebi), on this
-- player's screen only. One unseen part, "SunAir", encloses the whole building and holds every ray.
-- Roblox lights cannot light the air, so the shaft under a skylight is drawn: columns of soft additive
-- Beams for the lit air, with thin bright rays from the gaps in the leaves. Each is cast into the world
-- a few at a time, and stops at the first thing it meets, so benches, trees and players cut the light.
-- The floor light is a picture of sun through leaves, laid twice and drifting against itself.
-- Both follow Lighting:GetSunDirection(), so they stay right when the time of day changes. Only the skylights near the camera are drawn.
--
-- To tune it in a running game, select Workspace.SunAir and change its attributes: Look (soft,
-- golden, bold) sets the rest. Copy numbers you like into Sunlight.Looks.
-- Follows "Arcade atmosphere" (off) and "Reduce flashing" (the light holds still).
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("MapLayout"))
local ParticleIds = require(Shared:WaitForChild("ParticleIds"))
local Sunlight = require(Shared:WaitForChild("Sunlight"))
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)

local GodRays = {}

local STEP = 1 / 15 -- often enough for slow leaves
local NEAR = 72 -- how far from a skylight's middle its light is drawn
local CLOSE = 46 -- past this, only every other ray is drawn
local CASTS = 40 -- rays checked each step for something standing in them
local AIR = 1.15 -- how strongly one column of lit air shows
local FADED = 0.012 -- a smaller change in a beam's strength is not sent on
local PIXELS = 24 -- per stud
local TURNED = math.cos(math.rad(1)) -- the sun moves this far before the light is laid out again
local NUMBERS = { "strength", "patches", "wide", "sway" }
local GLOW = if ParticleIds.glow.id ~= "" then ParticleIds.glow.id else ParticleIds.glow.fallback

-- the leaf light is laid twice: how strong, how it is turned, and which way it drifts
local LAYERS = { { alpha = 1, turn = 0, drift = 1 }, { alpha = 0.45, turn = 180, drift = -0.8 } }
local SPREAD = 1.25 -- a pool of light is this much wider than its share of the window, so pools run together

type Layer = { image: ImageLabel, alpha: number, drift: number, phase: number, x: number, y: number }
type Shaft = { beam: Beam, ray: Sunlight.Ray, finish: Attachment, full: number, reach: number, goal: number, alpha: number }
type Spot = { image: ImageLabel, patch: Sunlight.Patch, x: number, y: number }
type Unit = { opening: Sunlight.Opening, middle: Vector3, folder: Folder, shafts: { Shaft }, spots: { Spot }, layers: { Layer }, floor: Part, motes: any }

local air: Part
local look: Sunlight.Look
local units: { [string]: Unit } = {}
local direction, daylight = Vector3.new(0, -1, 0), 0 -- the way sunlight travels, and how strong
local measured = Vector3.zero -- toward the sun, when the light was last laid out
local waited, clock, looked = STEP, 0, -1 -- `looked` counts down to the next search for skylights
local filled = "" -- the Look the other attributes were last set from

local function drop(name: string)
	local unit = units[name]
	units[name] = nil
	if unit.motes then
		unit.motes:stop()
	end
	for _, one in unit.shafts do
		(one.beam.Attachment0 :: Attachment):Destroy();
		(one.beam.Attachment1 :: Attachment):Destroy()
	end
	unit.folder:Destroy()
end

local function clear()
	for name in units do
		drop(name)
	end
end

local function readLook(): Sunlight.Look
	local out: any = {}
	for _, name in NUMBERS do
		out[name] = tonumber(air:GetAttribute(name)) or (Sunlight.Looks[Sunlight.Default] :: any)[name]
	end
	return out
end

local function fill(name: string)
	filled = name
	for key, value in (Sunlight.Looks[name] or Sunlight.Looks[Sunlight.Default]) :: any do
		air:SetAttribute(key, value)
	end
end

-- picks up attributes changed by hand
local function tune()
	local name = tostring(air:GetAttribute("Look"))
	if name ~= filled then
		fill(name)
	end
	look = readLook()
	local toSun = Lighting:GetSunDirection()
	if measured:Dot(toSun) < TURNED then
		measured = toSun
		direction, daylight = Sunlight.direction(toSun)
		clear()
	end
end

local function shaft(folder: Folder, ray: Sunlight.Ray): Shaft
	local function finish(name: string, at: Vector3): Attachment
		local attachment = Instance.new("Attachment")
		attachment.Name = name
		attachment.Position = at - air.Position
		attachment.Parent = air
		return attachment
	end
	local beam = Instance.new("Beam")
	beam.Name = if ray.haze then "Air" else "Ray"
	local finish1 = finish(beam.Name .. "End", ray.to)
	beam.Attachment0 = finish(beam.Name .. "Top", ray.from)
	beam.Attachment1 = finish1
	beam.Width0 = ray.width
	beam.Width1 = ray.width * (if ray.haze then 1.15 else 1.4)
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Brightness = 1.2
	beam.Color = ColorSequence.new(Sunlight.Color)
	-- the round glow picture from its middle outward: soft sides, fading as it falls
	beam.Texture = GLOW
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 0.34
	beam.TextureSpeed = 0
	beam:SetTextureOffset(0.5)
	beam.Enabled = false
	beam.Parent = folder
	local full = (ray.to - ray.from).Magnitude
	return { beam = beam, ray = ray, finish = finish1, full = full, reach = full, goal = full, alpha = 0 }
end

-- Strength is set through transparency: in Studio, Brightness alone barely changed how a ray looks.
local function glow(one: Shaft, alpha: number)
	local shown = alpha > FADED
	if one.beam.Enabled ~= shown then
		one.beam.Enabled = shown
	end
	if shown and math.abs(alpha - one.alpha) > FADED * math.min(1, alpha * 4) then
		one.alpha = alpha
		one.beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1 - alpha),
			NumberSequenceKeypoint.new(0.8, 1 - alpha * 0.8),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end

-- Looks a few rays at a time for whatever stands in the light, and pulls their ends to it.
local blockers = RaycastParams.new()
local casting: { Shaft }, cast = {}, 0
local function cut()
	for _ = 1, math.min(CASTS, #casting) do
		cast = cast % #casting + 1
		local one = casting[cast]
		local along = one.ray.to - one.ray.from
		-- starts clear of the glass and its frame
		local from = one.ray.from + along.Unit * 1.5
		local hit = Workspace:Raycast(from, one.ray.to - from, blockers)
		one.goal = if hit then (hit.Position - one.ray.from).Magnitude else one.full
	end
end

-- an unseen sheet over the floor (or the pad) that the spots are drawn on
local function sheet(folder: Folder, name: string, x0: number, x1: number, z0: number, z1: number, y: number): (Part, SurfaceGui)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(x1 - x0, z1 - z0, 0.05)
	-- its Back face turned up: the picture's right is +X and its bottom is +Z
	part.CFrame = CFrame.new((x0 + x1) / 2, y - 0.025, (z0 + z1) / 2) * CFrame.Angles(-math.pi / 2, 0, 0)
	part.Parent = folder
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS
	gui.LightInfluence = 0
	gui.Brightness = 1.5
	gui.Active = false
	gui.ClipsDescendants = true
	gui.Parent = part
	return part, gui
end

local function build(opening: Sunlight.Opening): Unit
	local folder = Instance.new("Folder")
	folder.Name = opening.name
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local leafy = ParticleIds.dapple.id ~= ""
	local rays, patches = Sunlight.light(opening, direction, if phone then 6 else 14, if leafy then 0 elseif phone then 14 else 30)
	local unit: Unit = {
		opening = opening,
		middle = Vector3.new((opening.x0 + opening.x1) / 2, 0, (opening.z0 + opening.z1) / 2),
		folder = folder, shafts = {}, spots = {}, layers = {}, floor = nil :: any, motes = nil,
	}
	for _, ray in Sunlight.haze(opening, direction, if phone then 7 else 4.6) do
		table.insert(unit.shafts, shaft(folder, ray))
	end
	for _, ray in rays do
		table.insert(unit.shafts, shaft(folder, ray))
	end

	-- the light on the floor, and on the pad standing in it
	local function lit(name: string, y: number, limit: Sunlight.Window?, onPad: boolean)
		local window = Sunlight.window(opening, direction, y)
		if not window then
			return
		end
		local x0, x1, z0, z1 = window.x0 - 2, window.x1 + 2, window.z0 - 2, window.z1 + 2
		if limit then
			x0, x1 = math.max(x0, limit.x0), math.min(x1, limit.x1)
			z0, z1 = math.max(z0, limit.z0), math.min(z1, limit.z1)
		end
		if x1 - x0 < 1 or z1 - z0 < 1 then
			return
		end
		local part, gui = sheet(folder, name, x0, x1, z0, z1, y)
		unit.floor = unit.floor or part
		if leafy then
			local long, wide = window.x1 - window.x0, window.z1 - window.z0
			local pools = math.max(1, math.floor(long / wide + 0.5))
			for n = 1, pools do
				for _, layer in LAYERS do
					local image = Instance.new("ImageLabel")
					image.Name = "Leaves"
					image.BackgroundTransparency = 1
					image.Image = ParticleIds.dapple.id
					image.ImageColor3 = Sunlight.Color
					image.AnchorPoint = Vector2.new(0.5, 0.5)
					image.Size = UDim2.fromOffset(long / pools * SPREAD * PIXELS, wide * SPREAD * PIXELS)
					image.Rotation = layer.turn + (n % 2) * 180 -- no two neighbours alike
					image.Parent = gui
					table.insert(unit.layers, {
						image = image, alpha = layer.alpha, drift = layer.drift, phase = opening.seed + n * 1.3,
						x = (window.x0 + (n - 0.5) * long / pools - x0) * PIXELS, y = ((window.z0 + window.z1) / 2 - z0) * PIXELS,
					})
				end
			end
		end
		for _, patch in patches do
			if patch.pad == onPad then
				local image = Instance.new("ImageLabel")
				image.Name = "Spot"
				image.BackgroundTransparency = 1
				image.Image = GLOW
				image.ImageColor3 = Sunlight.Color
				image.AnchorPoint = Vector2.new(0.5, 0.5)
				-- light at a slant lands as an oval, stretched the way it travels
				local size = patch.radius * 2 * PIXELS
				image.Size = UDim2.fromOffset(size * math.sqrt(1 + direction.X ^ 2 + direction.Z ^ 2), size)
				image.Rotation = math.deg(math.atan2(direction.Z, direction.X))
				image.Parent = gui
				table.insert(unit.spots, { image = image, patch = patch, x = (patch.at.X - x0) * PIXELS, y = (patch.at.Z - z0) * PIXELS })
			end
		end
	end
	lit("FloorLight", Sunlight.Floor, nil, false)
	local pad = opening.pad
	if pad then
		lit("PadLight", pad.top, { x0 = pad.x - pad.half, x1 = pad.x + pad.half, z0 = pad.z - pad.half, z1 = pad.z + pad.half }, true)
	end
	folder.Parent = air
	return unit
end

-- a room's size, which moves its pad and the skylight over it
local function level(index: number): number
	local root = Workspace:FindFirstChild("Factories")
	local plot = root and root:FindFirstChild("Plot" .. index)
	return plot and tonumber(plot:GetAttribute("Expansion")) or 0
end

local function middleOf(opening: Sunlight.Opening): (number, number)
	return (opening.x0 + opening.x1) / 2, (opening.z0 + opening.z1) / 2
end

-- builds the skylights the camera has come near and drops those it has left
local function refresh(eye: Vector3)
	if daylight <= 0 then
		return -- night: nothing shines in
	end
	local wanted = Sunlight.hall()
	for i in Layout.rooms do
		table.insert(wanted, Sunlight.room(i, level(i)))
	end
	for _, opening in wanted do
		local x, z = middleOf(opening)
		local far = math.sqrt((eye.X - x) ^ 2 + (eye.Z - z) ^ 2)
		local unit = units[opening.name]
		if unit and (far > NEAR + 8 or unit.opening.z0 ~= opening.z0) then
			drop(opening.name)
		elseif not unit and far < NEAR then
			units[opening.name] = build(opening)
		end
	end
	casting = {}
	for _, unit in units do
		table.move(unit.shafts, 1, #unit.shafts, #casting + 1, casting)
	end
end

function GodRays.init()
	local hall = Layout.hall
	local depth = math.abs(Layout.rooms[1].z) + Layout.roomSize / 2
	air = Instance.new("Part")
	air.Name = "SunAir"
	air.Anchored, air.CanCollide, air.CanQuery, air.CanTouch, air.CastShadow = true, false, false, false, false
	air.Transparency = 1
	air.Size = Vector3.new(hall.maxX - hall.minX, 36, depth * 2)
	air.Position = Vector3.new((hall.maxX + hall.minX) / 2, 18, 0)
	air:SetAttribute("Look", Sunlight.Default)
	fill(Sunlight.Default)
	look = readLook()
	air.Parent = Workspace
	blockers.FilterType = Enum.RaycastFilterType.Exclude
	blockers.FilterDescendantsInstances = { air }
end

-- how far the camera is from a ray, so one it stands in does not fill the screen
local function away(eye: Vector3, ray: Sunlight.Ray): number
	local along = ray.to - ray.from
	local t = math.clamp((eye - ray.from):Dot(along) / along:Dot(along), 0, 1)
	return (eye - (ray.from + along * t)).Magnitude
end

function GodRays.update(dt: number)
	waited += dt
	if waited < STEP then
		return
	end
	local step = waited
	waited = 0
	if not Settings.on("mood") then
		clear()
		looked = -1
		return
	end
	if not Settings.on("calm") then
		clock += step
	end
	local camera = Workspace.CurrentCamera.CFrame
	local eye = camera.Position
	looked -= step
	if looked < 0 then
		looked = 0.4
		tune()
		refresh(eye)
	end

	-- real haze glows most when you look toward the sun
	local facing = 0.8 + 0.5 * math.max(0, camera.LookVector:Dot(-direction.Unit))
	cut()
	for _, unit in units do
		if not unit.motes and unit.floor then
			unit.motes = Particles.attach("sunmotes", unit.floor, { color = Sunlight.Color })
		end
		local across = unit.middle - Vector3.new(eye.X, 0, eye.Z)
		local far = across.Magnitude > CLOSE
		-- Seen end on, a long shaft stacks column behind column and turns white. So the air dims by how
		-- much of it you look through, and with distance, where the shafts of the whole hall line up.
		local opening, way = unit.opening, if across.Magnitude > 1 then across.Unit else Vector3.zAxis
		local through = math.abs(way.X) * (opening.x1 - opening.x0) + math.abs(way.Z) * (opening.z1 - opening.z0)
		local thin = (if opening.room then 1.3 else 1) * math.min(1, 16 / through) * math.clamp(1.15 - across.Magnitude / NEAR, 0.08, 1)
		for i, one in unit.shafts do
			local ray = one.ray
			local open = Sunlight.open(clock, ray.from.X, ray.phase, look.sway)
			local distance = away(eye, ray) - ray.width * 0.3
			if ray.haze then
				-- the air clears round you, so you see through the light you stand in
				local near = math.clamp((distance - 1) / 16, 0, 1)
				glow(one, math.min(1, AIR * thin * ray.haze * look.wide * open * near * facing * daylight))
			else
				local near = if far and i % 2 == 0 then 0 else math.clamp(distance / 6, 0, 1)
				glow(one, math.min(1, 0.75 * look.strength * open * near * facing * daylight))
			end
			if math.abs(one.goal - one.reach) > 0.05 then
				one.reach += (one.goal - one.reach) * 0.5
				one.finish.Position = ray.from + (ray.to - ray.from).Unit * one.reach - air.Position
			end
		end
		for _, layer in unit.layers do
			local open = Sunlight.open(clock, unit.middle.X, layer.phase, look.sway)
			local move = look.sway * 0.7 * layer.drift * PIXELS
			layer.image.ImageTransparency = 1 - math.clamp(look.patches * layer.alpha * (0.6 + 0.4 * open) * daylight, 0, 1)
			layer.image.Position = UDim2.fromOffset(
				layer.x + math.sin(clock * 0.7 + layer.phase) * move,
				layer.y + math.cos(clock * 0.53 + layer.phase * 1.7) * move
			)
		end
		for _, spot in unit.spots do
			local patch = spot.patch
			local open = Sunlight.open(clock, patch.at.X, patch.phase, look.sway)
			local move = look.sway * 0.35 * PIXELS
			spot.image.ImageTransparency = 1 - math.clamp(look.patches * open * daylight, 0, 1)
			spot.image.Position = UDim2.fromOffset(
				spot.x + math.sin(clock * 0.8 + patch.phase) * move,
				spot.y + math.cos(clock * 0.6 + patch.phase * 1.7) * move
			)
		end
	end
end

return GodRays
