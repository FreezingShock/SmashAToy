-- The main smash pad in a player's room: the deck the toy stands on, the masts that light it
-- and the invisible fence that keeps loose parts close. Sizes come from MapLayout.smashBay.
-- The biggest toy (Colossal) is about 27 wide, 24.5 deep and 30 tall, so nothing here may
-- reach into that box above the deck.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.MapLayout)
local Build = require(script.Parent.Build)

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
		return Build.part(pad, props)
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
		trim("Line", Vector3.new(bay.size, 0.06, 0.5), 0, 0.07, s * edge, accent)
		trim("Line", Vector3.new(0.5, 0.06, bay.size), s * edge, 0.07, 0, accent)
	end

	-- the deck: a plinth, a glowing seam, a steel step and the plate the toy stands on
	part("PadBase", Vector3.new(size, 0.5, size), 0, 0.25, 0, DARK)
	part(
		"PadGlow",
		Vector3.new(size - 0.3, 0.15, size - 0.3),
		0,
		0.575,
		0,
		accent,
		{ Material = Enum.Material.Neon, CastShadow = false }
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
		{ Material = Enum.Material.Metal }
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

	-- short bollards at the front, tall light masts at the back where they hide nothing
	local corner = size / 2 - 0.45
	for _, sx in { -1, 1 } do
		part("Bollard", Vector3.new(0.9, 2.4, 0.9), sx * corner, 1.2, corner, DARK)
		part("BollardBand", Vector3.new(1, 0.3, 1), sx * corner, 2.1, corner, YELLOW, { CastShadow = false })
		trim("BollardCap", Vector3.new(0.7, 0.35, 0.7), sx * corner, 2.55, corner, accent)

		part("Mast", Vector3.new(0.8, 19.6, 0.8), sx * corner, 9.8, -corner, DARK)
		part(
			"MastFoot",
			Vector3.new(0.9, 2.2, 0.9),
			sx * corner,
			1.1,
			-corner,
			STEEL,
			{ Material = Enum.Material.Metal }
		)
		for y = 5, 17, 4 do
			trim("MastLight", Vector3.new(0.2, 1.6, 0.1), sx * corner, y, -corner + 0.45, accent)
		end
		-- the lamp sits on the mast itself and looks down at the middle of the pad
		local head = frame:PointToWorldSpace(Vector3.new(sx * (corner - 0.2), 20, -corner + 0.55))
		local aim = CFrame.lookAt(head, frame:PointToWorldSpace(Vector3.new(0, 6, 0)))
		local lampHead = part("LampHead", Vector3.new(1.6, 1, 0.8), 0, 0, 0, STEEL, DECOR)
		lampHead.CFrame = aim
		local lens = trim("LampLens", Vector3.new(1.2, 0.7, 0.1), 0, 0, 0, Color3.fromRGB(255, 244, 220))
		lens.CFrame = aim * CFrame.new(0, 0, -0.45)
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Angle = 70
		spot.Range = 34
		spot.Brightness = 2
		spot.Color = lens.Color
		spot.Shadows = false
		spot.Parent = lens
	end

	-- the banner hangs between the masts, above the tallest toy
	local banner = part("Banner", Vector3.new(corner * 2 - 0.8, 2, 0.3), 0, 20.4, -corner, DARK, DECOR)
	Build.label(banner, "SMASH ZONE", YELLOW)
	trim("BannerGlow", Vector3.new(corner * 2 + 0.8, 0.2, 0.4), 0, 21.5, -corner, accent)
	trim("BannerGlow", Vector3.new(corner * 2 - 0.8, 0.2, 0.4), 0, 19.3, -corner, accent)

	-- invisible: keeps loose parts near the pad, players walk through (collision groups)
	for _, spec in
		{
			{ bay.fenceW, 1, 0, -bay.fenceD / 2 },
			{ bay.fenceW, 1, 0, bay.fenceD / 2 },
			{ 1, bay.fenceD, -bay.fenceW / 2, 0 },
			{ 1, bay.fenceD, bay.fenceW / 2, 0 },
		}
	do
		part("DebrisFence", Vector3.new(spec[1], bay.fenceH, spec[2]), spec[3], bay.fenceH / 2, spec[4], accent, {
			Transparency = 1,
			CanQuery = false,
			CollisionGroup = "Fence",
		})
	end

	-- toys face -Z in their data, so the pad is turned to face the door
	return frame * CFrame.new(0, top, 0) * CFrame.Angles(0, math.pi, 0), (frame * CFrame.new(0, top, 0)).Position
end

return SmashPad
