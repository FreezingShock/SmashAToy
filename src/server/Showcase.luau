-- Light on the things worth walking to: machines, shops, the smash pad, room doors, counters and
-- the statue. SpotLights pick them out, PointLights make them glow, SurfaceLights wash doors and
-- boards, and Beams draw the shafts of light. The paths between stay dimmer (see Ceiling).
-- Tags: "MoodLight" follows the atmosphere setting, "ShadowLight" the shadows setting.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local DecorLayout = require(Shared.DecorLayout)
local Layout = require(Shared.MapLayout)
local ParticleIds = require(Shared.ParticleIds)
local Rarity = require(Shared.Rarity)
local Rooms = require(Shared.Rooms)
local Build = require(script.Parent.Build)
local Lights = require(script.Parent.Lights)

local Showcase = {}

local HEIGHT = Layout.wall.height
local CAN = HEIGHT - 1.4 -- where the spot cans hang
local WHITE = Color3.new(1, 1, 1)
local WARM = Color3.fromRGB(255, 214, 160)
local GOLD = Color3.fromRGB(255, 190, 60)
local AQUA = Color3.fromRGB(75, 225, 225)
local ACCENTS: { [string]: Color3 } = {
	red = Color3.fromRGB(255, 85, 85),
	blue = Color3.fromRGB(85, 140, 255),
	gold = GOLD,
	green = Color3.fromRGB(85, 230, 110),
	["light-purple"] = Color3.fromRGB(255, 100, 235),
	aqua = AQUA,
}

local function rarityColor(rarity: string): Color3
	local c = Rarity.Info[rarity].color
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- an unseen (or, with `extra`, seen) part that only carries light
local function holder(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3, extra: { [string]: any }?): Part
	local props: { [string]: any } = {
		Name = name,
		Size = size,
		CFrame = at,
		Color = color,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	}
	for key, value in extra or {} do
		props[key] = value
	end
	return Build.part(parent, props)
end

local function add(part: BasePart, class: string, color: Color3, range: number, brightness: number, tag: string?): any
	local light = Instance.new(class) :: any
	light.Color = color
	light.Range = range
	light.Brightness = brightness * Lights.LAMPS
	light.Shadows = false
	if tag then
		light:AddTag(tag)
	end
	light.Parent = part
	return light
end

-- a soft shaft of light from the part straight down, widening as it falls
local function shaft(part: BasePart, color: Color3, length: number, top: number, bottom: number)
	local from = Instance.new("Attachment")
	from.Name = "ShaftTop"
	from.Parent = part
	local to = Instance.new("Attachment")
	to.Name = "ShaftEnd"
	to.Position = Vector3.new(0, -length, 0)
	to.Parent = part
	local beam = Instance.new("Beam")
	beam.Name = "Shaft"
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Width0 = top
	beam.Width1 = bottom
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	-- the glow picture from its middle outward gives the cone soft sides, like the sun rays
	beam.Texture = if ParticleIds.glow.id ~= "" then ParticleIds.glow.id else ParticleIds.glow.fallback
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 0.34
	beam.TextureSpeed = 0
	beam:SetTextureOffset(0.5)
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.6, 0.82),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam:AddTag("MoodLight")
	beam.Parent = part
end

-- a lamp can on the ceiling throwing a cone, and its shaft, onto the floor below `at`
local function spot(parent: Instance, at: CFrame, height: number, color: Color3, angle: number, brightness: number, width: number): any
	local top = at + Vector3.new(0, height - at.Position.Y, 0)
	local dark = Color3.fromRGB(24, 24, 38)
	local can = holder(parent, "SpotCan", Vector3.new(1.6, 1.2, 1.6), top, dark, { Transparency = 0 })
	local lens = holder(parent, "SpotLens", Vector3.new(1.2, 0.15, 1.2), top * CFrame.new(0, -0.65, 0), color, {
		Transparency = 0,
		Material = Enum.Material.Neon,
	})
	-- the fittings hide with the ceiling for a camera above it
	can:AddTag("Roof")
	lens:AddTag("Roof")
	if height < HEIGHT then
		local stem = holder(parent, "SpotStem", Vector3.new(0.3, HEIGHT - height, 0.3), top * CFrame.new(0, (HEIGHT - height) / 2, 0), dark, { Transparency = 0 })
		stem:AddTag("Roof")
	end
	local light = add(can, "SpotLight", color, math.min(60, height + 8), brightness)
	light.Face = Enum.NormalId.Bottom
	light.Angle = angle
	shaft(can, color, height - 0.8, 2.4, width * 1.7)
	return light
end

local function glowPoint(parent: Instance, at: CFrame, color: Color3, range: number, brightness: number)
	add(holder(parent, "Glow", Vector3.new(0.4, 0.4, 0.4), at, color), "PointLight", color, range, brightness, "MoodLight")
end

-- a strip of light washing whatever is under it
local function wash(parent: Instance, at: CFrame, width: number, color: Color3, range: number, brightness: number)
	local strip = holder(parent, "Wash", Vector3.new(width, 0.2, 0.6), at, color, {
		Transparency = 0,
		Material = Enum.Material.Neon,
	})
	local light = add(strip, "SurfaceLight", color, range, brightness)
	light.Face = Enum.NormalId.Bottom
	light.Angle = 110
end

local function frameAt(origin: CFrame, x: number, z: number, yaw: number): CFrame
	return origin * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
end

local function folder(parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = "Showcase"
	f.Parent = parent
	return f
end

-- Call after the room is built or has grown: the lamps stand where the machines are at `level`.
-- The claw machine lights itself.
function Showcase.room(parent: Instance, origin: CFrame, level: number, accent: Color3)
	local lit = folder(parent)
	for _, spec in Layout.items do
		local x, z = Rooms.position(spec, level)
		local at = frameAt(origin, x, z, spec.yaw)
		local rarity = if spec.kind == "machine" then string.upper(string.sub(spec.id, 1, 1)) .. string.sub(spec.id, 2) else nil
		if rarity and Rarity.Info[rarity] then
			local color = rarityColor(rarity):Lerp(WHITE, 0.2)
			spot(lit, at * CFrame.new(0, 0, spec.d / 2 + 2.5), CAN, color, 55, 2.4, 8)
			glowPoint(lit, at * CFrame.new(0, 1.4, spec.d / 2 + 1), color, 11, 1.2)
		elseif spec.kind == "counter" then
			spot(lit, at * CFrame.new(0, 0, spec.d / 2), CAN, Color3.fromRGB(120, 230, 140), 60, 2, 10)
		elseif spec.kind == "board" then
			spot(lit, at * CFrame.new(0, 0, 3), CAN, accent, 60, 2, 9)
		elseif spec.kind == "gear" then
			-- wide enough for everything on it
			spot(lit, at * CFrame.new(0, 0, spec.d / 2 + 1), CAN, accent:Lerp(WHITE, 0.6), if spec.w > 10 then 75 else 45, 1.8, 8)
		elseif spec.kind == "shelves" then
			wash(lit, at * CFrame.new(0, spec.h + 1.4, spec.d / 2 + 1), Rooms.shelfWidth(spec, level) - 2, GOLD, 16, 1.4)
		end
	end

	-- the pad, lit from the raised skylight above it
	local bayX, bayZ = Rooms.padPosition(level)
	for _, side in { -1, 1 } do
		local light = spot(lit, origin * CFrame.new(bayX + side * 9, 0, bayZ), HEIGHT + 9, accent:Lerp(WHITE, 0.65), 60, 2.2, 14)
		light.Shadows = true
		light:AddTag("ShadowLight")
	end
end

-- The hall's attractions, found by kind so they follow the layout.
function Showcase.hall(parent: Instance)
	local lit = folder(parent)
	local n = 0
	for _, spec: any in DecorLayout.hallItems() do
		local at = frameAt(CFrame.identity, spec.x, spec.z, spec.yaw)
		if spec.kind == "machine" then
			n += 1
			local color = rarityColor(Rarity.Order[(n - 1) % #Rarity.Order + 1]):Lerp(WHITE, 0.2)
			spot(lit, at * CFrame.new(0, 0, spec.d / 2 + 2.5), CAN, color, 55, 2.2, 8)
			glowPoint(lit, at * CFrame.new(0, 1.4, spec.d / 2 + 1), color, 12, 1.3)
		elseif spec.kind == "shop" or (spec.kind == "display" and spec.show ~= "gumball") then
			local color = ACCENTS[spec.color] or WARM
			for _, side in { -1, 1 } do
				spot(lit, at * CFrame.new(side * spec.w / 4, 0, spec.d / 2 + 2.5), CAN, color, 65, 2.4, 11)
			end
			glowPoint(lit, at * CFrame.new(0, 6, spec.d / 2 + 1), color:Lerp(WARM, 0.5), 18, 1)
		elseif spec.show == "gumball" or spec.kind == "statue" then
			local light = spot(lit, at, CAN, GOLD, 70, 2.6, 13)
			if spec.kind == "statue" then
				light.Shadows = true
				light:AddTag("ShadowLight")
			end
			glowPoint(lit, at * CFrame.new(0, 2, -spec.d / 2 - 1), GOLD, 14, 1.2)
		end
	end

	-- the leaderboard at the east end and the entrance at the west
	local maxX = Layout.hall.maxX
	local turn = CFrame.Angles(0, math.pi / 2, 0)
	wash(lit, CFrame.new(maxX - 2, 22.6, 0) * turn, 40, GOLD, 24, 1.8)
	wash(lit, CFrame.new(-maxX + 4, 17.8, 0) * turn, 28, AQUA, 26, 2.2)

	-- the belt's four turns glow
	local loop = Layout.beltLoop
	for _, x in { loop.x0, loop.x1 } do
		for _, z in { loop.z0, loop.z1 } do
			glowPoint(lit, CFrame.new(x, 2.5, z), Color3.fromRGB(255, 232, 90), 18, 1.2)
		end
	end
end

return Showcase
