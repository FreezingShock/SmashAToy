-- What the arcade's walls and floors are made of: brick, panels, skirting, neon rails and
-- pilasters on the walls; carpet, tiles and inlays underfoot. Everything is a thin layer laid on
-- top of a plain wall or floor, built from Roblox's own materials, and none of it collides.
--
-- Wall art goes between pilasters, from y 3.5 to y 12, at least 0.5 proud of the wall.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ArcadeColors = require(Shared.ArcadeColors)
local Layout = require(Shared.MapLayout)
local LightLooks = require(Shared.LightLooks)
local Rooms = require(Shared.Rooms)
local Build = require(script.Parent.Build)

local Surfaces = {}

local HEIGHT = Layout.wall.height
local THICK = Layout.wall.thickness
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
-- the paint of the rest of the year: `lay` swaps in the season's (shared/LightLooks)
local Paint = LightLooks.Paint
local BRICK, PANEL, METAL, CAP, FIELD = Paint.brick, Paint.panel, Paint.metal, Paint.cap, Paint.field
local BRASS = Color3.fromRGB(190, 156, 96)
local CARPET, TILES, ROOM_TILES = Paint.carpet, Paint.tiles, Paint.roomTiles
local CYAN = Color3.fromRGB(75, 225, 225)
local PINK = Color3.fromRGB(255, 100, 235)
local VIOLET = Color3.fromRGB(150, 100, 255)
-- the runner at a door: the same width outside and in, its lit edges clear of the door's jambs
local RUNNER, EDGE = 15, 7.6
local INLAYS = { Color3.fromRGB(40, 130, 140), Color3.fromRGB(160, 56, 136), Color3.fromRGB(170, 130, 50) }

Surfaces.HallColor = VIOLET

local function lay(parent: Instance, frame: CFrame, name: string, size: Vector3, offset: Vector3, color: Color3, material: Enum.Material, turn: number?): Part
	local at = frame * CFrame.new(offset)
	if turn then
		at *= CFrame.Angles(0, math.rad(turn), 0)
	end
	return Build.part(parent, {
		Name = name,
		Size = size,
		CFrame = at,
		Color = LightLooks.paint(color),
		Material = material,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
end

-- a neon part that the client runs a slow wave of light along (client/NeonFlow)
function Surfaces.chase(part: BasePart, phase: number)
	part:SetAttribute("Phase", phase)
	part:AddTag("NeonChase")
end

-- a soft pool of the neon's colour, so the wall's texture catches the light
local function graze(part: BasePart, color: Color3)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 14
	light.Brightness = 0.45
	light.Shadows = false
	light:AddTag("MoodLight")
	light.Parent = part
end

local function pilaster(parent: Instance, face: CFrame, x: number, accent: Color3, phase: number, lit: boolean)
	lay(parent, face, "Pilaster", Vector3.new(1.6, HEIGHT - 2, 0.7), Vector3.new(x, (HEIGHT - 2) / 2, 0.35), METAL, Enum.Material.Metal)
	lay(parent, face, "PilasterFoot", Vector3.new(2.4, 3.3, 0.9), Vector3.new(x, 1.65, 0.45), METAL, Enum.Material.DiamondPlate)
	lay(parent, face, "PilasterCap", Vector3.new(2.4, 0.6, 0.9), Vector3.new(x, 19.8, 0.45), CAP, Enum.Material.Metal)
	local tube = lay(parent, face, "PilasterTube", Vector3.new(0.35, 15.6, 0.2), Vector3.new(x, 11.5, 0.8), accent, Enum.Material.Neon)
	Surfaces.chase(tube, phase)
	if lit then
		graze(tube, accent)
	end
end

-- Dresses a run of wall `width` studs long. `face` sits on the floor in the middle of the run, on
-- A layer `depth` deep on a run `width` long. Where the run meets another wall at a corner, say so
-- for that end (`left` is local -X): the layer stops at the face of the other wall's same layer,
-- so the two make one clean corner and never share a block of space.
local function strip(parent: Instance, face: CFrame, name: string, width: number, tall: number, depth: number, y: number,
	color: Color3, material: Enum.Material, left: boolean?, right: boolean?): Part
	local cut, other = if left then depth else 0, if right then depth else 0
	return lay(parent, face, name, Vector3.new(width - cut - other, tall, depth), Vector3.new((cut - other) / 2, y, depth / 2), color, material)
end

-- the wall's surface, with +Z pointing out into the room. `posts` are pilaster positions along it.
-- `left` and `right` are true for an end that runs into a wall which carries on past the corner.
function Surfaces.wall(parent: Instance, face: CFrame, width: number, accent: Color3, posts: { number }, left: boolean?, right: boolean?)
	local function band(name: string, height: number, depth: number, y: number, color: Color3, material: Enum.Material)
		return strip(parent, face, name, width, height, depth, y, color, material, left, right)
	end
	band("Brickwork", 9.4, 0.12, 7.9, BRICK, Enum.Material.Brick)
	band("Skirting", 3.2, 0.25, 1.6, METAL, Enum.Material.DiamondPlate)
	band("SkirtingCap", 0.25, 0.32, 3.32, CAP, Enum.Material.Metal)
	band("ToeGlow", 0.2, 0.32, 0.45, accent, Enum.Material.Neon)
	band("RailBack", 1.6, 0.25, 13.3, METAL, Enum.Material.Metal)
	band("Rail", 0.35, 0.4, 13.55, accent, Enum.Material.Neon)
	band("RailThin", 0.12, 0.4, 12.9, accent:Lerp(WHITE, 0.45), Enum.Material.Neon)
	band("UpperField", 7.9, 0.12, 18.05, FIELD, Enum.Material.Plaster)
	band("TopRail", 0.3, 0.35, 21.3, accent, Enum.Material.Neon)
	band("Cornice", 2, 0.8, HEIGHT - 1, METAL, Enum.Material.Metal)

	-- a padded panel in each bay between pilasters
	local edges = { -width / 2 }
	for _, x in posts do
		table.insert(edges, x)
	end
	table.insert(edges, width / 2)
	table.sort(edges)
	for i = 1, #edges - 1 do
		local bay = edges[i + 1] - edges[i]
		if bay >= 8 then
			local x = (edges[i] + edges[i + 1]) / 2
			lay(parent, face, "Panel", Vector3.new(bay - 4, 5, 0.3), Vector3.new(x, 17.5, 0.15), PANEL, Enum.Material.Fabric)
		end
	end
	for i, x in posts do
		pilaster(parent, face, x, accent, i + (face.Position.X + face.Position.Z) / 24, i % 2 == 1)
	end
end

local function face(x: number, z: number, yaw: number): CFrame
	return CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
end

-- floors ---------------------------------------------------------------------

-- `lift` raises it onto a runner, and `heart` is then the runner's cloth
local function inlay(parent: Instance, frame: CFrame, x: number, z: number, size: number, color: Color3, lift: number?, heart: Color3?)
	lay(parent, frame, "Inlay", Vector3.new(size, 0.04, size), Vector3.new(x, 0.03 + (lift or 0), z), color, Enum.Material.Fabric, 45)
	lay(parent, frame, "InlayHeart", Vector3.new(size * 0.45, 0.04, size * 0.45), Vector3.new(x, 0.05 + (lift or 0), z), heart or CARPET, Enum.Material.Carpet, 45)
end

-- an Arcade's carpet from `from` to `to` along z, a lit line down each edge
local function runner(parent: Instance, frame: CFrame, x: number, from: number, to: number, color: Color3)
	lay(parent, frame, "Runner", Vector3.new(RUNNER, 0.04, to - from), Vector3.new(x, 0.03, (from + to) / 2), color:Lerp(BLACK, 0.45), Enum.Material.Fabric)
	for _, side in { -1, 1 } do
		lay(parent, frame, "RunnerEdge", Vector3.new(0.5, 0.04, to - from), Vector3.new(x + side * EDGE, 0.045, (from + to) / 2), color, Enum.Material.Neon)
	end
end

-- the hall: a tiled concourse between the belts, carpet outside them, a runner at every door
function Surfaces.hallFloor(parent: Instance, maxX: number, half: number)
	local at = CFrame.identity
	local length = maxX * 2
	lay(parent, at, "Concourse", Vector3.new(length, 0.05, 50), Vector3.new(0, 0.005, 0), TILES, Enum.Material.CeramicTiles)
	for _, s in { -1, 1 } do
		lay(parent, at, "BrassLine", Vector3.new(length, 0.04, 0.6), Vector3.new(0, 0.04, s * 25.3), BRASS, Enum.Material.Metal)
		lay(parent, at, "FloorNeon", Vector3.new(length, 0.04, 0.25), Vector3.new(0, 0.045, s * 24.4), CYAN, Enum.Material.Neon)
		-- the line along the Arcade fronts stops against each door's runner, not across it
		local doors = {}
		for _, room in Layout.rooms do
			if (room.z < 0) == (s < 0) then
				table.insert(doors, room.x)
			end
		end
		table.sort(doors)
		table.insert(doors, maxX + EDGE + 0.25)
		local from = -maxX
		for _, x in doors do
			local to = x - EDGE - 0.25
			lay(parent, at, "FloorNeon", Vector3.new(to - from, 0.04, 0.25), Vector3.new((from + to) / 2, 0.045, s * (half - 2.4)), VIOLET, Enum.Material.Neon)
			from = x + EDGE + 0.25
		end
		local n = 0
		for x = -198, 198, 22 do
			n += 1
			local door = false
			for _, room in Layout.rooms do
				door = door or math.abs(x - room.x) < 15
			end
			if not door and math.abs(x) <= maxX - 6 then
				inlay(parent, at, x, s * 42.5, 6, INLAYS[n % #INLAYS + 1])
			end
		end
	end
	-- each Arcade's colour runs from its door to the belt
	for i, room in Layout.rooms do
		local s = if room.z < 0 then -1 else 1
		local from, to = 35.5, half - 0.5
		runner(parent, at, room.x, math.min(s * from, s * to), math.max(s * from, s * to), ArcadeColors.of(i))
	end
end

-- A room's floor over the area `width` by `depth` centred on `frame`, its door toward +Z.
function Surfaces.roomFloor(parent: Instance, frame: CFrame, width: number, depth: number, accent: Color3)
	local rim = 11
	for _, s in { -1, 1 } do
		lay(parent, frame, "Border", Vector3.new(rim, 0.05, depth), Vector3.new(s * (width - rim) / 2, 0.005, 0), CARPET, Enum.Material.Carpet)
		lay(parent, frame, "Border", Vector3.new(width - 2 * rim, 0.05, rim), Vector3.new(0, 0.005, s * (depth - rim) / 2), CARPET, Enum.Material.Carpet)
		lay(parent, frame, "FloorNeon", Vector3.new(0.35, 0.04, depth - 2 * rim - 0.35), Vector3.new(s * (width / 2 - rim), 0.045, 0), accent, Enum.Material.Neon)
		lay(parent, frame, "FloorNeon", Vector3.new(width - 2 * rim + 0.35, 0.04, 0.35), Vector3.new(0, 0.045, s * (depth / 2 - rim)), accent, Enum.Material.Neon)
		for _, t in { -1, 0, 1 } do
			inlay(parent, frame, s * (width - rim) / 2, t * (depth - rim) / 2, 5, accent:Lerp(BLACK, 0.3))
		end
	end
	inlay(parent, frame, 0, -(depth - rim) / 2, 5, accent:Lerp(BLACK, 0.3))
	-- the hall's runner carries on through the door to the lit line, and stops against it. The diamond on it is
	-- as far from that line as from the runner's edges.
	local line = depth / 2 - rim + 0.175
	runner(parent, frame, 0, line, depth / 2 + 0.5, accent)
	inlay(parent, frame, 0, line + EDGE - 0.25, 4.6, accent, 0.01, accent:Lerp(BLACK, 0.45))
end

function Surfaces.roomTiles(): (Color3, Enum.Material)
	return LightLooks.paint(ROOM_TILES), Enum.Material.CeramicTiles
end

-- smaller walls ---------------------------------------------------------------

-- The same layers for a wall `height` high, such as a walk-in shop's. `color` tints the brick.
-- A wall under 8 high gets only brick, skirting and one rail.
function Surfaces.lining(parent: Instance, face: CFrame, width: number, height: number, color: Color3, accent: Color3, posts: { number },
	left: boolean?, right: boolean?)
	local function band(name: string, tall: number, depth: number, y: number, paint: Color3, material: Enum.Material)
		strip(parent, face, name, width, tall, depth, y, paint, material, left, right)
	end
	local low = height < 8
	local rail = if low then height - 0.5 else height * 0.62
	band("Brickwork", rail - 1.4, 0.12, (rail + 1.4) / 2, color, Enum.Material.Brick)
	band("Skirting", 1.4, 0.25, 0.7, METAL, Enum.Material.DiamondPlate)
	band("ToeGlow", 0.15, 0.32, 0.35, accent, Enum.Material.Neon)
	band("RailBack", 0.7, 0.25, rail, METAL, Enum.Material.Metal)
	band("RailThin", 0.14, 0.34, rail, accent:Lerp(WHITE, 0.45), Enum.Material.Neon)
	if not low then
		band("UpperField", height - rail - 0.8, 0.12, (height + rail) / 2, color:Lerp(BLACK, 0.3), Enum.Material.Fabric)
		band("Cornice", 0.8, 0.5, height - 0.4, METAL, Enum.Material.Metal)
	end
	for i, x in posts do
		lay(parent, face, "Pilaster", Vector3.new(1, height, 0.5), Vector3.new(x, height / 2, 0.25), METAL, Enum.Material.Metal)
		local tube = lay(parent, face, "PilasterTube", Vector3.new(0.22, height * 0.6, 0.15), Vector3.new(x, height * 0.45, 0.55), accent, Enum.Material.Neon)
		Surfaces.chase(tube, i)
	end
end

-- a column filling a corner: `at` is the corner on the floor, `sx` and `sz` point into the room
local function column(parent: Instance, at: CFrame, sx: number, sz: number, accent: Color3, phase: number)
	local function part(name: string, size: Vector3, x: number, y: number, z: number, paint: Color3, material: Enum.Material): Part
		return lay(parent, at, name, size, Vector3.new(sx * x, y, sz * z), paint, material)
	end
	local top = HEIGHT - 2
	part("Column", Vector3.new(2.4, top, 2.4), 1.2, top / 2, 1.2, METAL, Enum.Material.Metal)
	part("ColumnFoot", Vector3.new(3.2, 3.3, 3.2), 1.6, 1.65, 1.6, METAL, Enum.Material.DiamondPlate)
	for _, y in { 13.3, 20.4 } do
		part("ColumnBand", Vector3.new(2.8, 0.7, 2.8), 1.4, y, 1.4, CAP, Enum.Material.Metal)
	end
	part("ColumnCrown", Vector3.new(3.6, 0.6, 3.6), 1.8, top - 0.3, 1.8, accent, Enum.Material.Neon)
	Surfaces.chase(part("ColumnTube", Vector3.new(0.2, 16, 0.35), 2.45, 11.8, 1.2, accent, Enum.Material.Neon), phase)
	Surfaces.chase(part("ColumnTube", Vector3.new(0.35, 16, 0.2), 1.2, 11.8, 2.45, accent, Enum.Material.Neon), phase + 1)
end

-- walls ----------------------------------------------------------------------

-- back, side and door walls of a room, seen from inside
function Surfaces.room(parent: Instance, origin: CFrame, width: number, depth: number, accent: Color3, level: number)
	local front = Layout.roomSize / 2
	local back = front - depth
	local middle = (front + back) / 2
	-- a pilaster every 24, but none where it would cut through something standing on the wall
	local function every(length: number, taken: ((number) -> boolean)?): { number }
		local posts = {}
		for x = -length / 2 + 24, length / 2 - 12, 24 do
			if not (taken and taken(x)) then
				table.insert(posts, x)
			end
		end
		return posts
	end
	local stations = 0
	for _, station in Layout.stations do
		stations = math.max(stations, math.abs(station.x) + 7)
	end
	-- the trophy shelves and their sign, on the right wall
	local shelfZ, shelfHalf = 0, 0
	for _, spec in Layout.items do
		if spec.kind == "shelves" then
			local _, z = Rooms.position(spec, level)
			shelfZ, shelfHalf = z, Rooms.shelfWidth(spec, level) / 2
		end
	end
	Surfaces.wall(parent, origin * face(0, back, 0), width, accent, every(width, function(x)
		return math.abs(x) < stations
	end))
	-- the claw machine and its sign, on the left wall (that face's local +X runs toward -Z)
	Surfaces.wall(parent, origin * face(-width / 2, middle, 90), depth, accent, every(depth, function(x)
		for _, spec in Layout.items do
			if spec.wall == "left" then
				local _, z = Rooms.position(spec, level)
				if math.abs(middle - x - z) < spec.w / 2 + 1.5 then
					return true
				end
			end
		end
		return false
	end), true, true)
	Surfaces.wall(parent, origin * face(width / 2, middle, -90), depth, accent, every(depth, function(x)
		return math.abs(middle + x - shelfZ) < shelfHalf + 1.5
	end), true, true)
	-- either side of the door
	local run = width / 2 - Layout.door.width / 2 - 1
	for _, s in { -1, 1 } do
		local x = s * (width / 2 - run / 2)
		local posts = { 0 }
		for _, spec in Layout.items do
			-- the UPGRADES board and the gear stand on this wall, where the pilaster would be
			if spec.yaw == 180 and math.abs(spec.x - x) < spec.w / 2 + 1.5 then
				posts = {}
			end
		end
		Surfaces.wall(parent, origin * face(x, front, 180), run, accent, posts)
	end
	-- the same upper layers carry on over the door
	local over, gap = origin * face(0, front, 180), Layout.door.width + 2
	for _, band in {
		{ "RailBack", 1.6, 0.25, 13.3, METAL, Enum.Material.Metal },
		{ "Rail", 0.35, 0.4, 13.55, accent, Enum.Material.Neon },
		{ "RailThin", 0.12, 0.4, 12.9, accent:Lerp(WHITE, 0.45), Enum.Material.Neon },
		{ "UpperField", 7.9, 0.12, 18.05, FIELD, Enum.Material.Plaster },
		{ "TopRail", 0.3, 0.35, 21.3, accent, Enum.Material.Neon },
		{ "Cornice", 2, 0.8, HEIGHT - 1, METAL, Enum.Material.Metal },
	} do
		lay(parent, over, band[1], Vector3.new(gap, band[2], band[3]), Vector3.new(0, band[4], band[3] / 2), band[5], band[6])
	end
	for i, sx in { -1, 1 } do
		column(parent, origin * face(sx * width / 2, back, 0), -sx, 1, accent, i)
		column(parent, origin * face(sx * width / 2, front, 0), -sx, -1, accent, i + 2)
	end
end

-- The hall's walls. The middle 22 studs either side of each door belong to the Arcade's entrance.
function Surfaces.hall(parent: Instance, maxX: number, roomEdge: number, half: number)
	-- the long walls' face, the same as the Arcade fronts' (Entrance), all the way to both ends
	local long = half - THICK
	local tube = 20.9 -- the outer side of an entrance's edge tube, which the rails run into
	for _, s in { -1, 1 } do
		local yaw = if s > 0 then 180 else 0
		for n, room in Layout.rooms do
			if (room.z < 0) == (s < 0) then
				for _, side in { -1, 1 } do
					-- to halfway to the next door, so the rails run on unbroken; the end rooms
					-- meet the wall past them
					local to = if math.abs(room.x + side * 66) > roomEdge then roomEdge - math.abs(room.x) else 66
					local x = room.x + side * (tube + to) / 2
					-- pilasters stand 23, 44 and 64 studs from the door, whichever way the face turns
					local turn = if s > 0 then -1 else 1
					local posts = {}
					for _, from in { 23, 44, 64 } do
						table.insert(posts, turn * (room.x + side * from - x))
					end
					Surfaces.wall(parent, face(x, s * long, yaw), to - tube, ArcadeColors.of(n), posts)
				end
			end
		end
		-- past the end rooms
		for _, sx in { -1, 1 } do
			local len = maxX - roomEdge
			Surfaces.wall(parent, face(sx * (roomEdge + len / 2), s * long, yaw), len, VIOLET, {})
		end
	end
	-- the two ends, broken around the entry doors (west) and the leaderboard (east)
	for _, sx in { -1, 1 } do
		local inner = if sx < 0 then 19 else 22
		local run = long - inner
		for _, sz in { -1, 1 } do
			local z = sz * (inner + run / 2)
			local turn = sx -- local +X runs toward +Z on the east wall and -Z on the west
			local posts = {}
			for _, at in { 27, 45 } do
				table.insert(posts, turn * (sz * at - z))
			end
			local corner = if sx * sz > 0 then "right" else "left"
			Surfaces.wall(parent, face(sx * maxX, z, -sx * 90), run, if sx < 0 then CYAN else PINK, posts, corner == "left", corner == "right")
			column(parent, face(sx * maxX, sz * long, 0), -sx, -sz, if sx < 0 then CYAN else PINK, sz)
		end
	end
end

return Surfaces
