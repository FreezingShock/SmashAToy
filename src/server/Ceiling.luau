-- Roofs and ceiling lights for the rooms and the hall, and the other low things overhead. Nothing here
-- collides, so the camera passes through; client/Roofs hides ceilings from a camera above them and
-- makes a low roof see-through when it is in the way.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.MapLayout)
local Rooms = require(ReplicatedStorage.Shared.Rooms)
local Build = require(script.Parent.Build)
local DaySky = require(ReplicatedStorage.Shared.DaySky)
local LightLooks = require(ReplicatedStorage.Shared.LightLooks)
local Lights = require(script.Parent.Lights)
local Surfaces = require(script.Parent.Surfaces)
local ArcadeColors = require(ReplicatedStorage.Shared.ArcadeColors)

local Ceiling = {}

local THICK = Layout.wall.thickness
-- the opening over each smash pad, so the tallest toys fit under a raised skylight
local OPENING, LANTERN = 29, 34
-- the paint of the rest of the year: `roof` swaps in the season's (shared/LightLooks)
local Paint = LightLooks.Paint
local SLAB, BEAM, FRAME = Paint.slab, Paint.beam, Paint.frame
local WARM, COOL = Paint.lampWarm, Paint.lampCool
local CYAN = Color3.fromRGB(75, 225, 225)
local PINK = Color3.fromRGB(255, 100, 235)
local YELLOW = Color3.fromRGB(255, 232, 90)
local GLASS = Color3.fromRGB(130, 190, 255)
-- Roblox's Glass material hides every see-through thing behind it, the day and night sky's pictures too
local PANE = if DaySky.enabled then { Material = Enum.Material.SmoothPlastic, Transparency = 0.88 } else { Material = Enum.Material.Glass, Transparency = 0.7 }
local PLASTER = { Material = Enum.Material.Plaster }
local METAL = { Material = Enum.Material.Metal }

local function roof(parent: Instance, frame: CFrame, name: string, size: Vector3, offset: Vector3, color: Color3, extra: { [string]: any }?): Part
	local props: { [string]: any } = {
		Name = name,
		Size = size,
		CFrame = frame * CFrame.new(offset),
		Color = LightLooks.paint(color),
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

-- Makes a roof low enough to meet the camera (a shop's, an Arcade's doorway) let it through: every part
-- of `container` at or above the bottom of the box `size` round `at` stops colliding and is tagged
-- "LowRoof", with the box for client/Roofs. The box's yaw is 0 or 180 degrees. `near` studs round the box,
-- for a room to look into from outside, turn it see-through for a player that close too.
function Ceiling.low(container: Instance, at: CFrame, size: Vector3, near: number?)
	local bottom = at.Position.Y - size.Y / 2
	for _, part in container:GetDescendants() do
		-- what reaches the ground is a wall, however high its middle: the door wall is as tall as the lintel's box
		if part:IsA("BasePart") and part.Position.Y >= bottom and part.Position.Y - part.Size.Y / 2 > 1 then
			part.CanCollide, part.CanQuery = false, false
			part:SetAttribute("RoofAt", at.Position)
			part:SetAttribute("RoofSize", size)
			part:SetAttribute("RoofNear", near)
			part:AddTag("LowRoof")
		end
	end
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
	flat("Slab", outerW, outerE, back - THICK, north, height + 0.5, 1, SLAB, PLASTER)
	flat("Slab", outerW, outerE, south, front + THICK, height + 0.5, 1, SLAB, PLASTER)
	flat("Slab", outerW, west, north, south, height + 0.5, 1, SLAB, PLASTER)
	flat("Slab", east, outerE, north, south, height + 0.5, 1, SLAB, PLASTER)

	-- the raised skylight: four walls up to it, glass on top, neon round the lip
	local rise = LANTERN - height
	for _, x in { west - 0.5, east + 0.5 } do
		flat("LanternWall", x - 0.5, x + 0.5, north - 1, south + 1, height + 1 + (rise - 1) / 2, rise - 1, BEAM)
	end
	for _, z in { north - 0.5, south + 0.5 } do
		flat("LanternWall", west, east, z - 0.5, z + 0.5, height + 1 + (rise - 1) / 2, rise - 1, BEAM)
	end
	flat("Skylight", west, east, north, south, LANTERN + 0.2, 0.4, GLASS, PANE)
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
	local crossings = {}
	for i = 1, columns - 1 do
		local x = -width / 2 + i * width / columns
		table.insert(crossings, x)
		local runs = if x > west - 1.6 and x < east + 1.6 then { { back, north - 1 }, { south + 1, front } } else { { back, front } }
		for _, run in runs do
			flat("Beam", x - 0.6, x + 0.6, run[1], run[2], height - 0.6, 1.2, BEAM, METAL)
		end
	end
	-- the beams the other way are the same depth and stop at the sides of those, so each
	-- crossing is one flat joint
	for j = 1, rows - 1 do
		local z = back + j * depth / rows
		local runs = if z > north - 1.6 and z < south + 1.6 then { { -width / 2, west - 1 }, { east + 1, width / 2 } } else { { -width / 2, width / 2 } }
		for _, run in runs do
			local from = run[1]
			for _, x in crossings do
				if x > run[1] and x < run[2] then
					flat("Beam", from, x - 0.6, z - 0.6, z + 0.6, height - 0.6, 1.2, BEAM, METAL)
					from = x + 0.6
				end
			end
			flat("Beam", from, run[2], z - 0.6, z + 0.6, height - 0.6, 1.2, BEAM, METAL)
		end
	end
	-- a cove of the room's colour round the edge
	for _, s in { -1, 1 } do
		-- the side runs reach the outer corners, and the end runs fit between them
		accentLight(glow(folder, origin, "Cove", Vector3.new(0.6, 0.4, depth - 1), Vector3.new(s * (width / 2 - 0.8), height - 0.2, middle), accent), 34, 1.1)
		accentLight(glow(folder, origin, "Cove", Vector3.new(width - 2.2, 0.4, 0.6), Vector3.new(0, height - 0.2, middle + s * (depth / 2 - 0.8)), accent), 34, 1.1)
	end
	for i = 1, columns do
		for j = 1, rows do
			local x = -width / 2 + (i - 0.5) * width / columns
			local z = back + (j - 0.5) * depth / rows
			if x + 5.5 < west - 1 or x - 5.5 > east + 1 or z + 5.5 < north - 1 or z - 5.5 > south + 1 then
				roof(folder, origin, "PanelRing", Vector3.new(12, 0.2, 12), Vector3.new(x, height - 0.1, z), accent, { Material = Enum.Material.Neon })
				roof(folder, origin, "PanelFrame", Vector3.new(11, 0.3, 11), Vector3.new(x, height - 0.15, z), FRAME, METAL)
				downlight(glow(folder, origin, "Lamp", Vector3.new(9, 0.2, 9), Vector3.new(x, height - 0.35, z), WARM), 48, 0.6)
				-- a coffer of beams round the panel, pinned at each corner with the room's colour
				if x + 8.5 < west - 1 or x - 8.5 > east + 1 or z + 8.5 < north - 1 or z - 8.5 > south + 1 then
					for _, t in { -1, 1 } do
						roof(folder, origin, "Coffer", Vector3.new(17, 0.7, 1), Vector3.new(x, height - 0.35, z + t * 8), BEAM, METAL)
						roof(folder, origin, "Coffer", Vector3.new(1, 0.7, 15), Vector3.new(x + t * 8, height - 0.35, z), BEAM, METAL)
						for _, u in { -1, 1 } do
							glow(folder, origin, "Pip", Vector3.new(1.2, 0.2, 1.2), Vector3.new(x + t * 8, height - 0.8, z + u * 8), accent)
						end
					end
				end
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
		roof(folder, at, "Slab", Vector3.new(length, 1, edge - sky), Vector3.new(0, height + 0.5, s * (sky + edge) / 2), SLAB, PLASTER)
		for _, sx in { -1, 1 } do
			local past = maxX + THICK - roomEdge
			roof(folder, at, "Slab", Vector3.new(past, 1, 2 * THICK), Vector3.new(sx * (roomEdge + past / 2), height + 0.5, s * half), SLAB)
		end
		-- a pair of girders framing the line over the conveyor
		for _, off in { -2, 2 } do
			roof(folder, at, "Girder", Vector3.new(length - 2, 0.8, 0.8), Vector3.new(0, height - 0.4, s * (math.abs(Layout.beltLoop.z0) + off)), BEAM, METAL)
		end
		roof(folder, at, "SkyFrame", Vector3.new(length, 1.4, 1), Vector3.new(0, height + 0.3, s * sky), BEAM)
		glow(folder, at, "SkyGlow", Vector3.new(length - 2, 0.2, 0.4), Vector3.new(0, height - 0.5, s * sky), COOL)
		-- a yellow line over each run of the conveyor
		local belt = math.abs(Layout.beltLoop.z0)
		glow(folder, at, "BeltLine", Vector3.new(Layout.beltLoop.x1 - Layout.beltLoop.x0, 0.2, 0.6), Vector3.new(0, height - 0.1, s * belt), YELLOW)
	end
	roof(folder, at, "Skylight", Vector3.new(length, 0.4, 2 * sky), Vector3.new(0, height + 0.5, 0), GLASS, PANE)
	for x = -maxX + 8, maxX - 8, 12 do
		roof(folder, at, "Mullion", Vector3.new(0.5, 0.6, 2 * sky), Vector3.new(x, height + 0.3, 0), BEAM)
	end

	-- trusses keep clear of the Arcade logos over the doors, which reach almost to the ceiling
	local trusses = { -198, -154, -110, -66, -22, 22, 66, 110, 154, 198 }
	for i, x in trusses do
		roof(folder, at, "Truss", Vector3.new(1.2, 0.8, 2 * edge), Vector3.new(x, height - 1.6, 0), BEAM, { Material = Enum.Material.Metal })
		for _, z in { -edge + 1, -30, -sky, sky, 30, edge - 1 } do
			roof(folder, at, "Strut", Vector3.new(0.8, 1.2, 0.8), Vector3.new(x, height - 0.6, z), BEAM, { Material = Enum.Material.Metal })
		end
		for _, s in { -1, 1 } do
			local tube = glow(folder, at, "TrussGlow", Vector3.new(0.3, 0.2, edge - sky - 3), Vector3.new(x, height - 2.1, s * (sky + edge) / 2), if i % 2 == 0 then CYAN else PINK)
			Surfaces.chase(tube, i)
		end
	end
	for i = 1, #trusses - 1 do
		local x, step = (trusses[i] + trusses[i + 1]) / 2, trusses[i + 1] - trusses[i]
		for _, s in { -1, 1 } do
			-- neon along the eaves: the colour of the Arcade below, or alternating between doors
			local color = if i % 2 == 0 then CYAN else PINK
			for n, room in Layout.rooms do
				if math.abs(room.x - x) < 1 and (room.z < 0) == (s < 0) then
					color = ArcadeColors.of(n)
				end
			end
			local eave = glow(folder, at, "Eave", Vector3.new(step - 2, 0.3, 0.4), Vector3.new(x, height - 0.2, s * (edge - 1.2)), color)
			accentLight(eave, 30, 1.2)
			-- recessed panels near the middle, where the shops stand underneath
			roof(folder, at, "PanelRing", Vector3.new(9, 0.2, 9), Vector3.new(x, height - 0.1, s * 19), color, { Material = Enum.Material.Neon })
			roof(folder, at, "PanelFrame", Vector3.new(8, 0.3, 8), Vector3.new(x, height - 0.15, s * 19), FRAME, { Material = Enum.Material.Metal })
			downlight(glow(folder, at, "Lamp", Vector3.new(6.5, 0.2, 6.5), Vector3.new(x, height - 0.35, s * 19), COOL), 44, 0.45)
			-- hanging lamps on the walkways outside the belts, never in front of a door
			local door = false
			for _, room in Layout.rooms do
				door = door or math.abs(room.x - x) < 8
			end
			if not door then
				roof(folder, at, "Stem", Vector3.new(0.3, 2.4, 0.3), Vector3.new(x, height - 1.2, s * 41), FRAME)
				roof(folder, at, "Shade", Vector3.new(6, 0.8, 6), Vector3.new(x, height - 2.6, s * 41), FRAME, { Material = Enum.Material.Metal })
				downlight(glow(folder, at, "Lamp", Vector3.new(4.8, 0.3, 4.8), Vector3.new(x, height - 3.1, s * 41), WARM), 48, 0.65)
			end
		end
	end
end

return Ceiling
