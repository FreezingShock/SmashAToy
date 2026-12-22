-- Sun rays through the skylights, and the dappled light under the leaves (komorebi), on this
-- player's screen only. One unseen part, "SunAir", encloses the whole building and holds every ray.
-- Roblox lights cannot light the air, so each ray is a soft additive Beam from a gap in the leaves to the
-- floor, with a soft spot where it lands. Only the skylights near the camera are drawn.
--
-- To tune it in a running game, select Workspace.SunAir and change its attributes: Look (soft,
-- golden, bold) sets the rest. Copy numbers you like into Sunlight.Looks.
-- Follows "Arcade atmosphere" (off) and "Reduce flashing" (the light holds still).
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
local PIXELS = 10 -- per stud; the spots are soft, so few are needed
local NUMBERS = { "strength", "patches", "wide", "tilt", "heading", "sway" }
local GLOW = if ParticleIds.glow.id ~= "" then ParticleIds.glow.id else ParticleIds.glow.fallback

type Shaft = { beam: Beam, ray: Sunlight.Ray }
type Spot = { image: ImageLabel, patch: Sunlight.Patch, x: number, y: number }
type Unit = { opening: Sunlight.Opening, middle: Vector3, folder: Folder, shafts: { Shaft }, spots: { Spot }, floor: Part, motes: any }

local air: Part
local look: Sunlight.Look
local units: { [string]: Unit } = {}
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
	out.tilt = math.clamp(out.tilt, 0, 60)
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
	local was = look
	look = readLook()
	if look.tilt ~= was.tilt or look.heading ~= was.heading then
		clear() -- the rays land somewhere else now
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
	beam.Name = if ray.wide then "WideRay" else "Ray"
	beam.Attachment0 = finish(beam.Name .. "Top", ray.from)
	beam.Attachment1 = finish(beam.Name .. "End", ray.to)
	beam.Width0 = ray.width
	beam.Width1 = ray.width * 1.5
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(Sunlight.Color)
	-- the round glow picture from its middle outward: soft sides, fading as it falls
	beam.Texture = GLOW
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 0.34
	beam.TextureSpeed = 0
	beam:SetTextureOffset(0.5)
	local clear = if ray.wide then 0.84 else 0.55
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, clear),
		NumberSequenceKeypoint.new(0.85, clear),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = folder
	return { beam = beam, ray = ray }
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
	gui.Active = false
	gui.ClipsDescendants = true
	gui.Parent = part
	return part, gui
end

local function build(opening: Sunlight.Opening): Unit
	local folder = Instance.new("Folder")
	folder.Name = opening.name
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local rays, patches = Sunlight.light(opening, look, if phone then 6 else 11, if phone then 14 else 30)
	local unit: Unit = {
		opening = opening,
		middle = Vector3.new((opening.x0 + opening.x1) / 2, 0, (opening.z0 + opening.z1) / 2),
		folder = folder, shafts = {}, spots = {}, floor = nil :: any, motes = nil,
	}
	for _, ray in rays do
		table.insert(unit.shafts, shaft(folder, ray))
	end

	local across = Sunlight.direction(look) * opening.top
	local x0, x1 = opening.x0 + math.min(0, across.X) - 3, opening.x1 + math.max(0, across.X) + 3
	local z0, z1 = opening.z0 + math.min(0, across.Z) - 3, opening.z1 + math.max(0, across.Z) + 3
	local floorY, padY = 0.3, 0
	for _, patch in patches do
		if patch.pad then
			padY = patch.at.Y
		else
			floorY = patch.at.Y
		end
	end
	local floor, floorGui = sheet(folder, "FloorLight", x0, x1, z0, z1, floorY)
	unit.floor = floor
	local pad, padGui = opening.pad, nil :: SurfaceGui?
	if pad and padY > 0 then
		local _, gui = sheet(folder, "PadLight", pad.x - pad.half, pad.x + pad.half, pad.z - pad.half, pad.z + pad.half, padY)
		padGui = gui
	end
	for _, patch in patches do
		local onPad = patch.pad and pad and padGui
		local left, back = if onPad then pad.x - pad.half else x0, if onPad then pad.z - pad.half else z0
		local image = Instance.new("ImageLabel")
		image.Name = "Spot"
		image.BackgroundTransparency = 1
		image.Image = GLOW
		image.ImageColor3 = Sunlight.Color
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		-- light at a slant lands as an oval, stretched the way it travels
		local size = patch.radius * 2 * PIXELS
		image.Size = UDim2.fromOffset(size * 1.18, size)
		image.Rotation = look.heading
		image.Parent = if onPad then padGui else floorGui
		table.insert(unit.spots, { image = image, patch = patch, x = (patch.at.X - left) * PIXELS, y = (patch.at.Z - back) * PIXELS })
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
	local toSun = -Sunlight.direction(look).Unit
	local facing = 0.8 + 0.5 * math.max(0, camera.LookVector:Dot(toSun))
	for _, unit in units do
		if not unit.motes then
			unit.motes = Particles.attach("sunmotes", unit.floor, { color = Sunlight.Color })
		end
		for _, one in unit.shafts do
			local ray = one.ray
			local near = math.clamp((away(eye, ray) - ray.width * 0.4) / 5, 0.12, 1)
			local open = Sunlight.open(clock, ray.from.X, ray.phase, look.sway)
			one.beam.Brightness = look.strength * (if ray.wide then look.wide else 1) * open * near * facing
		end
		for _, spot in unit.spots do
			local patch = spot.patch
			local open = Sunlight.open(clock, patch.at.X, patch.phase, look.sway)
			local move = look.sway * 0.35 * PIXELS
			spot.image.ImageTransparency = 1 - math.clamp(look.patches * open, 0, 1)
			spot.image.Position = UDim2.fromOffset(
				spot.x + math.sin(clock * 0.8 + patch.phase) * move,
				spot.y + math.cos(clock * 0.6 + patch.phase * 1.7) * move
			)
		end
	end
end

return GodRays
