-- Roofs and ceiling lights for the rooms and the hall. Nothing here collides, so the camera
-- passes through; client/Roofs hides these parts from a camera above them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.MapLayout)
local Rooms = require(ReplicatedStorage.Shared.Rooms)
local Build = require(script.Parent.Build)
local Lights = require(script.Parent.Lights)

local Ceiling = {}

local THICK = Layout.wall.thickness
-- the opening over each smash pad, so the tallest toys fit under a raised skylight
local OPENING, LANTERN = 29, 34
local SLAB = Color3.fromRGB(34, 29, 66)
local BEAM = Color3.fromRGB(74, 55, 128)
local FRAME = Color3.fromRGB(24, 24, 38)
local WARM = Color3.fromRGB(255, 238, 214)
local COOL = Color3.fromRGB(214, 224, 255)
local CYAN = Color3.fromRGB(75, 225, 225)
local PINK = Color3.fromRGB(255, 100, 235)
local YELLOW = Color3.fromRGB(255, 232, 90)
local GLASS = Color3.fromRGB(130, 190, 255)

local function roof(parent: Instance, frame: CFrame, name: string, size: Vector3, offset: Vector3, color: Color3, extra: { [string]: any }?): Part
	local props: { [string]: any } = {
		Name = name,
		Size = size,
		CFrame = frame * CFrame.new(offset),
		Color = color,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	}
	for key, value in extra or {} do
		props[key] = value
	end
	local part = Build.part(parent, props)
	part:AddTag("Roof")
	return part
end

local function glow(parent: Instance, frame: CFrame, name: string, size: Vector3, offset: Vector3, color: Color3): Part
	return roof(parent, frame, name, size, offset, color, { Material = Enum.Material.Neon })
end

local function downlight(part: BasePart, range: number, brightness: number)
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 150
	light.Range = range
	light.Brightness = brightness * Lights.LAMPS
	light.Color = part.Color
	light.Shadows = false
	light.Parent = part
end

-- a soft pool of colour from a neon strip; the "mood" setting can switch these off
local function accentLight(part: BasePart, range: number, brightness: number)
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 120
	light.Range = range
	light.Brightness = brightness * Lights.LAMPS
	light.Color = part.Color
	light.Shadows = false
	light:AddTag("MoodLight")
	light.Parent = part
end

local function replace(parent: Instance): Folder
	local old = parent:FindFirstChild("Roof")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Roof"
	folder.Parent = parent
	return folder
end

-- A room `width` by `depth` whose door wall stays at local z = +roomSize/2. Call it again
-- after the room changes size.
function Ceiling.room(parent: Instance, origin: CFrame, width: number, depth: number, height: number, accent: Color3)
	local folder = replace(parent)
	local front = Layout.roomSize / 2
	local back = front - depth
	local middle = (front + back) / 2

	local bay, half = Layout.smashBay, OPENING / 2
	local bayZ = Rooms.padZ(depth)
	local west, east, north, south = bay.x - half, bay.x + half, bayZ - half, bayZ + half

	-- a flat piece spanning x0..x1 and z0..z1, `thick` studs, centred at height y
	local function flat(name: string, x0: number, x1: number, z0: number, z1: number, y: number, thick: number, color: Color3, extra: { [string]: any }?): Part
		return roof(folder, origin, name, Vector3.new(x1 - x0, thick, z1 - z0), Vector3.new((x0 + x1) / 2, y, (z0 + z1) / 2), color, extra)
	end

	-- the slab, in four pieces around the opening
	local outerW, outerE = -width / 2 - THICK, width / 2 + THICK
	flat("Slab", outerW, outerE, back - THICK, north, height + 0.5, 1, SLAB)
	flat("Slab", outerW, outerE, south, front + THICK, height + 0.5, 1, SLAB)
	flat("Slab", outerW, west, north, south, height + 0.5, 1, SLAB)
	flat("Slab", east, outerE, north, south, height + 0.5, 1, SLAB)

	-- the raised skylight: four walls up to it, glass on top, neon round the lip
	local rise = LANTERN - height
	for _, x in { west - 0.5, east + 0.5 } do
		flat("LanternWall", x - 0.5, x + 0.5, north - 1, south + 1, height + 1 + (rise - 1) / 2, rise - 1, BEAM)
	end
	for _, z in { north - 0.5, south + 0.5 } do
		flat("LanternWall", west, east, z - 0.5, z + 0.5, height + 1 + (rise - 1) / 2, rise - 1, BEAM)
	end
	flat("Skylight", west, east, north, south, LANTERN + 0.2, 0.4, GLASS, { Material = Enum.Material.Glass, Transparency = 0.7 })
	for i = 1, 3 do
		local x = west + i * OPENING / 4
		flat("Mullion", x - 0.25, x + 0.25, north, south, LANTERN + 0.7, 0.6, BEAM)
	end
	for _, level in { height + 0.2, LANTERN - 0.3 } do
		for _, x in { west + 0.2, east - 0.2 } do
			flat("Lip", x - 0.2, x + 0.2, north, south, level, 0.4, accent, { Material = Enum.Material.Neon })
		end
		for _, z in { north + 0.2, south - 0.2 } do
			flat("Lip", west + 0.4, east - 0.4, z - 0.2, z + 0.2, level, 0.4, accent, { Material = Enum.Material.Neon })
		end
	end
	-- a pool of light on the pad
	for _, x in { west + 0.6, east - 0.6 } do
		local lamp = flat("Lamp", x - 0.6, x + 0.6, bayZ - 4, bayZ + 4, LANTERN - 1, 0.4, WARM, { Material = Enum.Material.Neon })
		downlight(lamp, 55, 0.7)
	end

	-- beams split the ceiling into bays of about 40 studs, one light panel in each. A beam
	-- stops at the opening rather than crossing it.
	local columns = math.max(2, math.floor(width / 40 + 0.5))
	local rows = math.max(2, math.floor(depth / 40 + 0.5))
	for i = 1, columns - 1 do
		local x = -width / 2 + i * width / columns
		local runs = if x > west - 1.6 and x < east + 1.6 then { { back, north - 1 }, { south + 1, front } } else { { back, front } }
		for _, run in runs do
			flat("Beam", x - 0.6, x + 0.6, run[1], run[2], height - 0.6, 1.2, BEAM)
		end
	end
	for j = 1, rows - 1 do
		local z = back + j * depth / rows
		local runs = if z > north - 1.6 and z < south + 1.6 then { { -width / 2, west - 1 }, { east + 1, width / 2 } } else { { -width / 2, width / 2 } }
		for _, run in runs do
			flat("Beam", run[1], run[2], z - 0.6, z + 0.6, height - 0.5, 1, BEAM)
		end
	end
	-- a cove of the room's colour round the edge
	for _, s in { -1, 1 } do
		accentLight(glow(folder, origin, "Cove", Vector3.new(0.6, 0.4, depth - 2), Vector3.new(s * (width / 2 - 0.8), height - 0.2, middle), accent), 34, 1.1)
		accentLight(glow(folder, origin, "Cove", Vector3.new(width - 2, 0.4, 0.6), Vector3.new(0, height - 0.2, middle + s * (depth / 2 - 0.8)), accent), 34, 1.1)
	end
	for i = 1, columns do
		for j = 1, rows do
			local x = -width / 2 + (i - 0.5) * width / columns
			local z = back + (j - 0.5) * depth / rows
			if x + 5.5 < west - 1 or x - 5.5 > east + 1 or z + 5.5 < north - 1 or z - 5.5 > south + 1 then
				roof(folder, origin, "PanelFrame", Vector3.new(11, 0.3, 11), Vector3.new(x, height - 0.15, z), FRAME)
				downlight(glow(folder, origin, "Lamp", Vector3.new(9, 0.2, 9), Vector3.new(x, height - 0.35, z), WARM), 48, 0.6)
			end
		end
	end
end

-- The hall between the two rows of rooms: a glass skylight down the middle, trusses, hanging
-- lamps and neon. The rooms start at |z| = half - THICK; past `roomEdge` the hall has its own walls.
function Ceiling.hall(parent: Instance, maxX: number, roomEdge: number, half: number, height: number)
	local folder = replace(parent)
	local at = CFrame.identity
	local length = 2 * (maxX + THICK)
	local edge = half - THICK
	local sky = 10 -- half the skylight's width

	for _, s in { -1, 1 } do
		roof(folder, at, "Slab", Vector3.new(length, 1, edge - sky), Vector3.new(0, height + 0.5, s * (sky + edge) / 2), SLAB)
		for _, sx in { -1, 1 } do
			local past = maxX + THICK - roomEdge
			roof(folder, at, "Slab", Vector3.new(past, 1, 2 * THICK), Vector3.new(sx * (roomEdge + past / 2), height + 0.5, s * half), SLAB)
		end
		roof(folder, at, "SkyFrame", Vector3.new(length, 1.4, 1), Vector3.new(0, height + 0.3, s * sky), BEAM)
		glow(folder, at, "SkyGlow", Vector3.new(length - 2, 0.2, 0.4), Vector3.new(0, height - 0.5, s * sky), COOL)
		-- a yellow line over each run of the conveyor
		local belt = math.abs(Layout.beltLoop.z0)
		glow(folder, at, "BeltLine", Vector3.new(Layout.beltLoop.x1 - Layout.beltLoop.x0, 0.2, 0.6), Vector3.new(0, height - 0.1, s * belt), YELLOW)
	end
	roof(folder, at, "Skylight", Vector3.new(length, 0.4, 2 * sky), Vector3.new(0, height + 0.5, 0), GLASS, {
		Material = Enum.Material.Glass,
		Transparency = 0.7,
	})
	for x = -maxX + 8, maxX - 8, 12 do
		roof(folder, at, "Mullion", Vector3.new(0.5, 0.6, 2 * sky), Vector3.new(x, height + 0.3, 0), BEAM)
	end

	local bays = math.floor((2 * maxX - 8) / 36)
	local step = (2 * maxX - 8) / bays
	for i = 0, bays do
		local x = -maxX + 4 + i * step
		roof(folder, at, "Truss", Vector3.new(1.2, 0.8, 2 * edge), Vector3.new(x, height - 1.6, 0), BEAM)
		for _, z in { -edge + 1, -30, -sky, sky, 30, edge - 1 } do
			roof(folder, at, "Strut", Vector3.new(0.8, 1.2, 0.8), Vector3.new(x, height - 0.6, z), BEAM)
		end
	end
	for i = 0, bays - 1 do
		local x = -maxX + 4 + (i + 0.5) * step
		for _, s in { -1, 1 } do
			-- neon along the eaves, changing colour bay by bay
			local eave = glow(folder, at, "Eave", Vector3.new(step - 2, 0.4, 0.4), Vector3.new(x, height - 0.3, s * (edge - 0.6)), if i % 2 == 0 then CYAN else PINK)
			accentLight(eave, 30, 1.2)
			-- recessed panels near the middle, where the shops stand underneath
			roof(folder, at, "PanelFrame", Vector3.new(8, 0.3, 8), Vector3.new(x, height - 0.15, s * 19), FRAME)
			downlight(glow(folder, at, "Lamp", Vector3.new(6.5, 0.2, 6.5), Vector3.new(x, height - 0.35, s * 19), COOL), 44, 0.45)
			-- hanging lamps on the walkways outside the belts
			roof(folder, at, "Stem", Vector3.new(0.3, 2.4, 0.3), Vector3.new(x, height - 1.2, s * 41), FRAME)
			roof(folder, at, "Shade", Vector3.new(6, 0.8, 6), Vector3.new(x, height - 2.6, s * 41), FRAME)
			downlight(glow(folder, at, "Lamp", Vector3.new(4.8, 0.3, 4.8), Vector3.new(x, height - 3.1, s * 41), WARM), 48, 0.65)
		end
	end
end

return Ceiling
