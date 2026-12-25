-- The main smash pad in a player's room: the deck the toy stands on, and the sign and lamps
-- that hang over it. Loose parts are not simulated, so nothing has to fence them in. Sizes come from MapLayout.smashBay.
-- The biggest toy (Colossal) is about 27 wide, 24.5 deep and 30 tall, so nothing here may
-- reach into that box above the deck.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.MapLayout)
local Build = require(script.Parent.Build)
local PixelSign = require(script.Parent.PixelSign)

local SmashPad = {}

local DARK = Color3.fromRGB(34, 36, 52)
local MAT = Color3.fromRGB(56, 58, 78)
local DECK = Color3.fromRGB(78, 82, 104)
local STEEL = Color3.fromRGB(154, 167, 184)
local YELLOW = Color3.fromRGB(255, 196, 61)
local BLACK = Color3.fromRGB(24, 24, 32)

local DECOR = { CanCollide = false, CanQuery = false, CastShadow = false }

function SmashPad.build(model: Model, origin: CFrame, accent: Color3): (CFrame, Vector3)
	local bay = Layout.smashBay
	local top, size = bay.padTop, bay.padSize
	local frame = origin * CFrame.new(bay.x, 0, bay.z)
	local pad = Instance.new("Model") -- a model, so it can move as one
	pad.Name = "Bay"
	pad.Parent = model

	local deck = Instance.new("Model") -- its big solid parts, which light up when the pad is the goal
	deck.Name = "Deck"
	deck.Parent = pad

	local function part(
		name: string,
		dims: Vector3,
		x: number,
		y: number,
		z: number,
		color: Color3,
		extra: { [string]: any }?
	): Part
		local props: { [string]: any } =
			{ Name = name, Size = dims, CFrame = frame * CFrame.new(x, y, z), Color = color }
		for key, value in extra or {} do
			props[key] = value
		end
		return Build.part(props.Parent or pad, props)
	end
	local function trim(
		name: string,
		dims: Vector3,
		x: number,
		y: number,
		z: number,
		color: Color3,
		material: Enum.Material?
	): Part
		local extra: { [string]: any } = table.clone(DECOR)
		extra.Material = material or Enum.Material.Neon
		return part(name, dims, x, y, z, color, extra)
	end
	-- a flat disc lying on the floor or the deck
	local function disc(
		diameter: number,
		x: number,
		y: number,
		z: number,
		color: Color3,
		material: Enum.Material?
	): Part
		local extra: { [string]: any } = table.clone(DECOR)
		extra.Shape = Enum.PartType.Cylinder
		extra.Material = material or Enum.Material.SmoothPlastic
		local p = part("Target", Vector3.new(0.04, diameter, diameter), x, y, z, color, extra)
		p.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
		return p
	end

	-- the bay: a dark mat so bright parts stand out, edged in the room's colour
	trim("Mat", Vector3.new(bay.fenceW - 1, 0.02, bay.fenceD - 1), 0, 0.05, 0, MAT, Enum.Material.Fabric)
	local edge = bay.size / 2
	for _, s in { -1, 1 } do
		-- one square frame: two sides run to the outer corners and the other two fit between
		trim("Line", Vector3.new(bay.size + 0.5, 0.06, 0.5), 0, 0.07, s * edge, accent)
		trim("Line", Vector3.new(0.5, 0.06, bay.size - 0.5), s * edge, 0.07, 0, accent)
	end

	-- the deck: a plinth, a glowing seam, a steel step and the plate the toy stands on
	part("PadBase", Vector3.new(size, 0.5, size), 0, 0.25, 0, DARK, { Parent = deck })
	part(
		"PadGlow",
		Vector3.new(size - 0.3, 0.15, size - 0.3),
		0,
		0.575,
		0,
		accent,
		{ Material = Enum.Material.Neon, CastShadow = false, Parent = deck }
	)
	local rim = 1.1
	local inner = size - 1.6 - rim * 2
	part(
		"PadDeck",
		Vector3.new(size - 0.8, top - 0.85, size - 0.8),
		0,
		0.65 + (top - 0.85) / 2,
		0,
		STEEL,
		{ Material = Enum.Material.Metal, Parent = deck }
	)
	part("PadTop", Vector3.new(inner, 0.2, inner), 0, top - 0.1, 0, DECK, { Material = Enum.Material.DiamondPlate })

	-- hazard stripes round the plate; the corners belong to the front and back rows
	local outer = inner + rim * 2
	local stripes = 20
	local long = outer / stripes
	for i = 0, stripes - 1 do
		local along = -outer / 2 + long * (i + 0.5)
		local color = if i % 2 == 0 then YELLOW else BLACK
		for _, s in { -1, 1 } do
			part("Hazard", Vector3.new(long, 0.2, rim), along, top - 0.1, s * (inner + rim) / 2, color)
		end
	end
	local side = inner / (stripes - 2)
	for i = 0, stripes - 3 do
		local along = -inner / 2 + side * (i + 0.5)
		local color = if i % 2 == 0 then BLACK else YELLOW
		for _, s in { -1, 1 } do
			part("Hazard", Vector3.new(rim, 0.2, side), s * (inner + rim) / 2, top - 0.1, along, color)
		end
	end

	-- a target painted on the plate, each ring a hair above the one below; it shows round a small toy
	local ring = inner * 0.78
	disc(ring, 0, top + 0.01, 0, accent, Enum.Material.Neon)
	disc(ring - 1.1, 0, top + 0.02, 0, DECK)
	disc(ring * 0.6, 0, top + 0.03, 0, YELLOW, Enum.Material.Neon)
	disc(ring * 0.6 - 0.9, 0, top + 0.04, 0, DECK)
	disc(ring * 0.2, 0, top + 0.05, 0, accent, Enum.Material.Neon)
	for _, s in { -1, 1 } do
		trim("Tick", Vector3.new(2.4, 0.04, 0.5), s * (ring / 2 + 0.8), top + 0.02, 0, accent)
		trim("Tick", Vector3.new(0.5, 0.04, 2.4), 0, top + 0.02, s * (ring / 2 + 0.8), accent)
	end

	-- a short bollard on each corner
	local corner = size / 2 - 0.45
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part("Bollard", Vector3.new(0.9, 2.4, 0.9), sx * corner, 1.2, sz * corner, DARK, { Parent = deck })
			part("BollardBand", Vector3.new(1, 0.3, 1), sx * corner, 2.1, sz * corner, YELLOW, { CastShadow = false })
			trim("BollardCap", Vector3.new(0.7, 0.35, 0.7), sx * corner, 2.55, sz * corner, accent)
		end
	end

	-- the sign hangs from the ceiling behind the pad, with a lamp at each end looking down at the middle
	local wide, y, z = 22, 20.2, -15.8
	PixelSign.new(pad, { name = "Banner", at = frame * CFrame.new(0, y, z), size = Vector3.new(wide, 3.2, 0.6), title = "SMASH ZONE", rim = accent, color = YELLOW,
		step = 0.25, back = "words" })
	for _, s in { -1, 1 } do
		part("BannerRod", Vector3.new(0.5, 2.4, 0.5), s * 8, y + 2.8, z, DARK, DECOR)
		part("LampArm", Vector3.new(1.2, 0.35, 0.35), s * (wide / 2 + 0.8), y, z, STEEL, DECOR)
		local head = frame:PointToWorldSpace(Vector3.new(s * (wide / 2 + 1.9), y, z + 0.4))
		local aim = CFrame.lookAt(head, frame:PointToWorldSpace(Vector3.new(0, 6, 0)))
		local lampHead = part("LampHead", Vector3.new(1.6, 1, 0.8), 0, 0, 0, STEEL, DECOR)
		lampHead.CFrame = aim
		local lens = trim("LampLens", Vector3.new(1.2, 0.7, 0.1), 0, 0, 0, Color3.fromRGB(255, 244, 220))
		lens.CFrame = aim * CFrame.new(0, 0, -0.45)
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Angle = 70
		spot.Range = 36
		spot.Brightness = 2
		spot.Color = lens.Color
		spot.Shadows = false
		spot.Parent = lens
	end
	for i = 0, 8 do
		local bulb = trim("BannerBulb", Vector3.one * 0.5, (i - 4) * wide / 9.5, y + 1.86, z, if i % 2 == 0 then YELLOW else Color3.fromRGB(255, 241, 196))
		bulb.Shape = Enum.PartType.Ball
	end

	-- toys face -Z in their data, so the pad is turned to face the door
	return frame * CFrame.new(0, top, 0) * CFrame.Angles(0, math.pi, 0), (frame * CFrame.new(0, top, 0)).Position
end

return SmashPad
