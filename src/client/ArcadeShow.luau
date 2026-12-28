-- How each Arcade looks: puts the stages its owner has bought (the room's attribute "Stages", shared/ArcadeStages)
-- on the parts that stand there and adds the pieces that belong to them (shared/ArcadeLooks). The server's own
-- parts never change, so all of this is only on this screen.
-- A room is repainted wherever it is; its pieces are only there while the camera is near. A step bought while this
-- screen is watching spreads as a square of light from where the buyer stands: parts turn as it reaches them, old
-- pieces shrink away and new ones pop in. Your own waits until the window it was bought in is closed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builds = require(Shared:WaitForChild("Builds"))
local Layout = require(Shared:WaitForChild("MapLayout"))
local Looks = require(Shared:WaitForChild("ArcadeLooks"))
local Motion = require(Shared:WaitForChild("ArcadeMotion"))
local Stages = require(Shared:WaitForChild("ArcadeStages"))
local Winter = require(Shared:WaitForChild("Winter"))
local WinterMesh = require(Shared:WaitForChild("WinterMesh"))

local Fx = require(script.Parent.Fx)
local NeonFlow = require(script.Parent.NeonFlow)
local Pace = require(script.Parent.Pace)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)
local Unbuilt = require(script.Parent.Unbuilt)
local WinterFx = require(script.Parent.WinterFx)

local ArcadeShow = {}

-- whether a window or the title covers the room, and how a finished look is announced; init.client sets both,
-- because the windows themselves show pictures from here
ArcadeShow.covered = function(): boolean
	return false
end
ArcadeShow.news = function(_: { [string]: any }) end

local NEAR, SLACK = 95, 18 -- studs from the camera to the middle of a room at which its pieces are there, and go again
local MOVES = 70 -- and at which they move
local PLACE_STEP, LIGHT_STEP = 1 / 30, 1 / 10 -- seconds between two moves, and two changes of light: those cost more
local MAKE = 140 -- pieces made in a frame while a room comes into view
local CHECK = 0.15 -- seconds between two looks at the rooms
local APART = 0.45 -- seconds between several steps that waited behind a window
local RING_WIDE = 0.45 -- the square of light on the floor
local SKIN = 0.012 -- how far a sheet lies over the slab it covers
local TICK = 0.07
local MELT_STEPS = 6
local CRYSTAL = 4 -- the stage of crystals
local BIG = 24 -- studs: a part this long fades over instead of flashing white
local WHITE = Color3.new(1, 1, 1)

-- the things (shared/Builds) whose coming changes what a part of the Arcade adds
local MINDS: { [string]: { string } } = {
	walls = { "trim", "art" }, signs = { "chute", "bench", "bags", "claw", "shelves" }, smash = { "pad" }, bench = { "bench", "bags", "buyer" }, sell = { "sell" },
	collection = { "shelves" }, workers = { "zone1", "zone2", "zone3", "zone4" }, decor = { "plants", "claw", "drop", "cannon", "shelves" }, table = { "blueprint" },
}
-- the machines that winter lays snow on, and the things they are
local MACHINES = { ClawMachine = "claw", DropMachine = "drop", CannonMachine = "cannon" }
local AREAS = { "table" }
for _, part in Stages.List do
	table.insert(AREAS, part.id)
end

type Entry = { part: BasePart, source: Looks.Source, index: number, clear: number, shine: number, stage: number }
type Placed = { piece: Looks.Piece, part: BasePart }
type Room = {
	plot: Instance, frame: CFrame, owner: any, furnished: any, arrived: boolean, -- its owner is in, and what they own is known
	word: string, -- "Stages" as last read
	stage: { [string]: number }, -- as shown now
	parts: { [string]: { Entry } }?, -- the room's own, by area; nil until something is repainted
	counts: { [string]: number }, byPart: { [BasePart]: Entry },
	watch: { RBXScriptConnection },
	due: { Instance }, -- arrived since the last frame
	near: boolean,
	keys: { [string]: string }, -- what the pieces of an area were made for
	placed: { [string]: { [string]: Placed } },
	making: { { area: string, id: string, piece: Looks.Piece } },
	busy: { [string]: boolean }, -- areas a show is changing
	waiting: { string }, -- areas whose show waits for a window to close
	folder: Folder?,
}
type Item = { at: number, go: (t: number) -> boolean } -- goes on until it returns true
type Show = {
	room: Room, area: string, stage: number, own: boolean, start: number, from: Vector3, far: number, items: { Item }, live: { { began: number, go: (t: number) -> boolean } },
	ring: { BasePart }, begun: boolean, done: boolean, ticked: number,
}

local rooms: { [Instance]: Room } = {}
local shows: { Show } = {}
local nextCheck, nextPlace, nextLight = 0, 0, 0
local home: Folder? = nil

local function material(name: string): Enum.Material
	return (Enum.Material :: any)[name]
end

local function folderOf(room: Room): Folder
	if not home then
		local made = Instance.new("Folder")
		made.Name = "ArcadeLooks"
		made.Parent = Workspace
		home = made
	end
	local folder = room.folder
	if not folder then
		local made = Instance.new("Folder")
		made.Name = room.plot.Name
		made.Parent = home
		folder = made
		room.folder = made
	end
	return folder :: Folder
end

-- the room's own parts ------------------------------------------------------------------------------------

local function add(room: Room, object: Instance)
	if not object:IsA("BasePart") or room.byPart[object] then
		return
	end
	local area = Looks.areaOf(room.plot, object)
	if not area then
		return
	end
	local key = area .. "/" .. object.Name
	room.counts[key] = (room.counts[key] or 0) + 1
	local entry: Entry = {
		part = object, index = room.counts[key], clear = object.Transparency, shine = object.Reflectance, stage = if Winter.enabled then 0 else 1, -- in winter the first stage has a paint of its own
		source = { name = object.Name, at = room.frame:ToObjectSpace(object.CFrame), size = object.Size, color = NeonFlow.color(object) or WHITE, material = object.Material.Name },
	}
	room.byPart[object] = entry
	table.insert((room.parts :: any)[area], entry)
end

-- Gives a part the look of a stage. `mix` is how much of another color lies over it, on its way there.
local function paint(room: Room, entry: Entry, area: string, stage: number, mix: number?, over: Color3?)
	local part, source = entry.part, entry.source
	local look = Looks.paint(area, stage, source, entry.index)
	entry.stage = stage
	local color = look and look.color or source.color
	if mix and over then
		color = color:Lerp(over, mix)
	end
	part.Color = color
	NeonFlow.recolor(part, color)
	part.Material = material(look and look.material or source.material)
	part.Reflectance = look and look.shine or entry.shine
	part.Transparency = if look and look.hide then 1 else entry.clear
end

local function average(room: Room, of: { [string]: number }): number
	return Looks.table(function(id)
		return of[id] or 1
	end)
end

local function collect(room: Room): { [string]: { Entry } }
	if not room.parts then
		room.parts = {}
		for _, area in AREAS do
			(room.parts :: any)[area] = {}
		end
		for _, object in room.plot:GetDescendants() do
			add(room, object)
		end
		table.insert(room.watch, room.plot.DescendantAdded:Connect(function(object)
			table.insert(room.due, object)
		end))
		table.insert(room.watch, room.plot.DescendantRemoving:Connect(function(object)
			local entry = room.byPart[object :: BasePart]
			if entry then
				entry.index = -1
				room.byPart[object :: BasePart] = nil
			end
		end))
	end
	return room.parts :: any
end

local function live(list: { Entry }): { Entry }
	for i = #list, 1, -1 do
		if list[i].index < 0 then
			table.remove(list, i)
		end
	end
	return list
end

-- the pieces ------------------------------------------------------------------------------------------------

local function make(room: Room, piece: Looks.Piece, scale: number): BasePart
	local part: BasePart
	local mesh = if piece.mesh then WinterMesh.copy(piece.mesh) else nil
	if mesh then
		part = mesh
	elseif piece.shape == "Wedge" then
		part = Instance.new("WedgePart")
	elseif piece.shape == "CornerWedge" then
		part = Instance.new("CornerWedgePart")
	else
		local plain = Instance.new("Part")
		if piece.shape then
			plain.Shape = (Enum.PartType :: any)[piece.shape]
		end
		plain.TopSurface, plain.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part = plain
	end
	part.Name, part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = "Look", true, false, false, false, false
	part.Color, part.Material, part.Transparency, part.Reflectance = piece.color, material(piece.material), piece.clear or 0, piece.shine or 0
	part.Size, part.CFrame = piece.size * scale, room.frame * piece.at
	if piece.kind == "flake" then
		part:AddTag("WinterFlake") -- client/WinterFx fades it before a camera that passes close by
	end
	part.Parent = folderOf(room)
	return part
end

-- what a piece is known by, so a part of the Arcade that changes a little keeps the rest of its pieces
local function idOf(piece: Looks.Piece, seen: { [string]: number }): string
	local p, s = piece.at.Position, piece.size
	local id = string.format("%.2f %.2f %.2f %.2f %.2f %.2f %s", p.X, p.Y, p.Z, s.X, s.Y, s.Z, piece.color:ToHex())
	seen[id] = (seen[id] or 0) + 1
	return id .. "#" .. seen[id]
end

local function piecesOf(room: Room, area: string, stage: number): { [string]: Looks.Piece }
	local out, seen = {}, {}
	local plot = room.plot
	local light = Pace.light()
	local function find(name: string): { Looks.Source }
		if area == "decor" then -- the toy machines and what runs over them (ArcadePieces/Winter)
			local id = MACHINES[name]
			return if id and not Unbuilt.stands(plot, id) then {} else Looks.whole(plot:FindFirstChild(name), room.frame:Inverse())
		end
		local found = {}
		for _, entry in live(collect(room)[area]) do
			if entry.source.name == name then
				local id = Builds.thingOf(plot, entry.part)
				if not id or Unbuilt.stands(plot, id) then
					table.insert(found, entry.source)
				end
			end
		end
		return found
	end
	local list
	if area == "table" then
		local top = find("TableTop")[1]
		list = if top then Looks.small(top, function(id)
			return room.stage[id] or 1
		end) else {}
	else
		list = Looks.pieces(area, stage, find, function(id, place)
			if id == "crystals" then
				return room.stage.beams == CRYSTAL -- in the corners, where winter's snow and firs would be
			end
			return if place then Unbuilt.taken(plot, id) else Unbuilt.stands(plot, id)
		end)
	end
	for _, piece in list do
		local id = idOf(piece, seen)
		if not (piece.fine and (light or piece.kind and UserInputService.TouchEnabled)) then
			out[id] = piece
		end
	end
	return out
end

local function keyOf(room: Room, area: string): string
	local key = tostring(room.stage[area] or 1)
	if area == "table" then
		for _, part in Stages.List do
			key ..= room.stage[part.id] or 1
		end
	end
	if area == "decor" and Winter.enabled then
		for name in MACHINES do -- another machine has another top
			local machine = room.plot:FindFirstChild(name)
			key ..= if machine then `{machine:GetAttribute("Look")}{#machine:GetChildren()}` else "?"
		end
	end
	if Winter.enabled and (area == "floor" or area == "walls" or area == "decor") and room.stage.beams == CRYSTAL then
		key ..= "*"
	end
	if Winter.enabled and (area == "floor" or area == "walls") then -- snow lies where nothing stands yet
		for _, thing in Builds.List do
			key ..= if Unbuilt.stands(room.plot, thing.id) then "+" elseif Unbuilt.taken(room.plot, thing.id) then "o" else "-"
		end
	end
	for _, id in MINDS[area] or {} do
		key ..= if Unbuilt.stands(room.plot, id) then "+" else "-"
	end
	return key
end

-- brings the pieces of one part of the Arcade up to date without a show
local function refresh(room: Room, area: string)
	local wanted = piecesOf(room, area, room.stage[area] or 1)
	local placed = room.placed[area] or {}
	room.placed[area] = placed
	for id, one in placed do
		if not wanted[id] then
			one.part:Destroy()
			placed[id] = nil
		end
	end
	for i = #room.making, 1, -1 do
		if room.making[i].area == area then
			table.remove(room.making, i)
		end
	end
	for id, piece in wanted do
		if not placed[id] then
			table.insert(room.making, { area = area, id = id, piece = piece })
		end
	end
end

local function leave(room: Room)
	room.near = false
	table.clear(room.keys)
	table.clear(room.placed)
	table.clear(room.making)
	if room.folder then
		room.folder:Destroy()
		room.folder = nil
	end
end

local function repaint(room: Room, area: string, stage: number)
	for _, entry in live(collect(room)[area]) do
		if entry.stage ~= stage then
			paint(room, entry, area, stage)
		end
	end
end

-- a new look ------------------------------------------------------------------------------------------------

local function glowOf(stage: number): Color3
	return Color3.fromHex(Stages.Glow[stage])
end

-- how far a part reaches along the room's own axes
local function extent(at: CFrame, size: Vector3): Vector3
	local x, y, z = at.XVector * size.X, at.YVector * size.Y, at.ZVector * size.Z
	return Vector3.new(math.abs(x.X) + math.abs(y.X) + math.abs(z.X), math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y), math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z))
end
-- a big flat part of the floor, the walls or the roof: the new look slides over it with the light
local SLABS = { floor = true, walls = true, roof = true, smash = true }
local function slab(area: string, entry: Entry): boolean
	if not SLABS[area] then
		return false
	end
	local s = extent(entry.source.at, entry.source.size)
	local list = { s.X, s.Y, s.Z }
	table.sort(list)
	return list[2] > 6 and list[3] > BIG / 2 and entry.clear < 0.5
end

local function smoothSize(part: BasePart, size: Vector3, share: number)
	part.Size = size * share
end

local function begin(show: Show)
	local room, area, stage = show.room, show.area, show.stage
	show.begun = true
	local was = room.stage[area] or 1
	room.stage[area] = stage
	room.busy[area] = true
	-- whatever of it was still being made is there at once
	for i = #room.making, 1, -1 do
		local one = room.making[i]
		if one.area == area then
			room.placed[area][one.id] = { piece = one.piece, part = make(room, one.piece, 1) }
			table.remove(room.making, i)
		end
	end
	local own = Players.LocalPlayer.Character
	local body = if show.own and own then own:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local entries = live(collect(room)[area])
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	local wanted = piecesOf(room, area, stage)
	for _, entry in entries do
		low, high = low:Min(entry.source.at.Position), high:Max(entry.source.at.Position)
	end
	for _, piece in wanted do
		low, high = low:Min(piece.at.Position), high:Max(piece.at.Position)
	end
	if low.X > high.X then
		low, high = Vector3.zero, Vector3.zero
	end
	-- from the player's feet, or the nearest place of what changes; without a player from its middle
	local at = if body then room.frame:PointToObjectSpace(body.Position) else (low + high) / 2
	show.from = Vector3.new(math.clamp(at.X, low.X, high.X), 0.4, math.clamp(at.Z, low.Z, high.Z))
	local from, far = show.from, 6
	for _, entry in entries do
		far = math.max(far, Motion.reach(from, entry.source.at.Position, extent(entry.source.at, entry.source.size)))
	end
	for _, piece in wanted do
		far = math.max(far, Motion.reach(from, piece.at.Position, Vector3.zero))
	end
	show.far = far
	local glow, calm, light = glowOf(stage), Settings.on("calm"), Pace.light()
	local S = Motion.Spread
	local function when(pos: Vector3, size: Vector3): number
		return Motion.when(Motion.reach(from, pos, size), far)
	end
	for _, entry in entries do
		local size = extent(entry.source.at, entry.source.size)
		if slab(area, entry) and room.near and Looks.paint(area, stage, entry.source, entry.index) then
			-- a sheet in the new look grows over it with the light, and then it turns itself
			local a, b = entry.source.at.Position - size / 2 - Vector3.one * SKIN, entry.source.at.Position + size / 2 + Vector3.one * SKIN
			local cover: BasePart? = nil
			local start = when(entry.source.at.Position, size)
			for _, one in Looks.sheet(area, stage, entry.source, entry.index) do
				table.insert(show.items, { at = start, go = function(t)
					local front = Motion.front(start + t, far)
					if start + t >= S.charge + S.across or entry.index < 0 then
						if cover then
							cover:Destroy()
						end
						paint(room, entry, area, stage)
						return true
					end
					local from_, to = Motion.covered(from, front, a, b)
					if from_ and to then
						one.at, one.size = CFrame.new((from_ + to) / 2), to - from_
						if cover then
							cover.Size, cover.CFrame = one.size, room.frame * one.at
						else
							cover = make(room, one, 1)
						end
					end
					return false
				end })
			end
			continue
		end
		local big = math.max(entry.source.size.X, entry.source.size.Y, entry.source.size.Z) > BIG
		local step = -1
		table.insert(show.items, { at = when(entry.source.at.Position, size), go = function(t)
			if entry.index < 0 then
				return true
			end
			-- in four steps: a color costs more than a place
			local now = math.min(4, math.floor(t / S.flash * 4))
			if now ~= step then
				step = now
				paint(room, entry, area, stage, (1 - now / 4) * (if big or calm then 0.45 else 1), if big or calm then glow else WHITE:Lerp(glow, now / 4))
			end
			return now >= 4
		end })
	end
	local placed = room.placed[area] or {}
	room.placed[area] = {}
	for id, one in placed do
		if wanted[id] then
			room.placed[area][id] = one
			wanted[id] = nil
			continue
		end
		local step = 0
		if one.piece.kind and not light then
			local piece, part = one.piece, one.part
			table.insert(show.items, { at = when(piece.at.Position, piece.size), go = function(t)
				local now = math.floor(t / Motion.Melt * MELT_STEPS)
				if now >= MELT_STEPS then
					part:Destroy()
					return true
				elseif now ~= step then
					step = now
					local size, at_, color, clear = Motion.melt(piece, now / MELT_STEPS)
					part.Size, part.CFrame, part.Color, part.Transparency = size, room.frame * at_, color, clear
				end
				return false
			end })
			continue
		end
		table.insert(show.items, { at = when(one.piece.at.Position, one.piece.size), go = function(t)
			local now = if light then 5 else math.floor(t / 0.18 * 5)
			if now >= 5 then
				one.part:Destroy()
				return true
			elseif now ~= step then
				step = now
				smoothSize(one.part, one.piece.size, 1 - now / 5)
			end
			return false
		end })
	end
	if room.near then
		for id, piece in wanted do
			local part: BasePart? = nil
			local step = -1
			table.insert(show.items, { at = when(piece.at.Position, piece.size) + 0.1, go = function(t)
				local now = if light then 8 else math.min(8, math.floor(t / S.grow * 8))
				if now ~= step then
					step = now
					local made = part
					if not made then
						made = make(room, piece, 0.05)
						part = made
						room.placed[area][id] = { piece = piece, part = made :: BasePart }
					end
					smoothSize(made :: BasePart, piece.size, if now >= 8 then 1 else Motion.grow(now / 8))
				end
				return now >= 8
			end })
		end
	end
	table.sort(show.items, function(a, b)
		return a.at > b.at -- taken from the end
	end)
	room.keys[area] = keyOf(room, area)

	if room.near and not light then
		for i = 1, 4 do
			show.ring[i] = make(room, { at = CFrame.new(from), size = Vector3.one * 0.2, color = glow, material = "Neon", clear = 0.15 }, 1)
		end
	end
	local spot = room.frame * from
	Particles.play("rung", spot + Vector3.new(0, 1.5, 0), { color = glow, scale = 1.4 })
	if show.own then
		Fx.play("up_crumble", 1 + 0.08 * (stage - 2))
		if was < stage then
			task.delay(S.charge, Fx.play, "up_swirl", 1.1)
		end
	end
end

local ringParts: { BasePart } = {}
local ringFrames: { CFrame } = {}
local function stepRing(show: Show, t: number)
	local S = Motion.Spread
	local front = Motion.front(t, show.far)
	if t > S.charge + S.across then
		for _, part in show.ring do
			part:Destroy()
		end
		table.clear(show.ring)
		return
	end
	table.clear(ringParts)
	table.clear(ringFrames)
	-- the four sides of the square, inside the room
	local from, wall = show.from, 47.4
	local x0, x1 = math.max(from.X - front, -wall), math.min(from.X + front, wall)
	local z0, z1 = math.max(from.Z - front, -wall), math.min(from.Z + front, wall)
	for i, part in show.ring do
		local across = i <= 2
		local x, z = if i == 1 then from.X - front elseif i == 2 then from.X + front else (x0 + x1) / 2, if i == 3 then from.Z - front elseif i == 4 then from.Z + front else (z0 + z1) / 2
		part.Transparency = if math.abs(x) < wall and math.abs(z) < wall then 0.1 else 1
		part.Size = if across then Vector3.new(RING_WIDE, 0.14, math.max(0.1, z1 - z0)) else Vector3.new(math.max(0.1, x1 - x0), 0.14, RING_WIDE)
		table.insert(ringParts, part)
		table.insert(ringFrames, show.room.frame * CFrame.new(x, 0.24, z))
	end
	Workspace:BulkMoveTo(ringParts, ringFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function finale(show: Show)
	show.done = true
	local glow = glowOf(show.stage)
	local spot = show.room.frame * (show.from + Vector3.new(0, 5, 0))
	Particles.play("confetti", spot, { color = glow, accent = WHITE, scale = 1 + 0.2 * show.stage })
	if show.own then
		Fx.play("up_built", 0.9 + 0.06 * show.stage)
		if show.stage >= 3 then
			task.delay(0.3, Fx.play, "up_cheer")
		end
		if not Settings.on("calm") then
			Fx.shake(0.2 + 0.07 * show.stage)
		end
		local part = Stages.get(show.area) :: Stages.Part
		ArcadeShow.news({ kind = "arcade", text = `{Stages.name(show.stage)} {string.upper(part.name)}`,
			sub = `{Stages.count({ arcade = show.room.stage }, show.stage)} of {#Stages.List} parts are {Stages.name(show.stage)}`, icon = part.icon })
	end
end

local function step(show: Show, now: number): boolean
	local t = now - show.start
	if t < 0 then
		return true
	elseif not show.begun then
		begin(show)
	end
	while #show.items > 0 and show.items[#show.items].at <= t do
		local item = table.remove(show.items) :: Item
		table.insert(show.live, { began = item.at, go = item.go })
		if show.own and t - show.ticked > TICK then
			show.ticked = t
			Fx.play("up_cubes", 0.9 + 0.6 * math.clamp((t - Motion.Spread.charge) / Motion.Spread.across, 0, 1), nil, 0.5)
		end
	end
	for i = #show.live, 1, -1 do
		local one = show.live[i]
		if one.go(t - one.began) then
			table.remove(show.live, i)
		end
	end
	if #show.ring > 0 then
		stepRing(show, t)
	end
	if not show.done and t >= Motion.Spread.charge + Motion.Spread.across + 0.1 then
		finale(show)
	end
	if #show.items == 0 and #show.live == 0 and show.done then
		show.room.busy[show.area] = nil
		return false
	end
	return true
end

local function play(room: Room, area: string, stage: number, own: boolean, wait: number)
	room.busy[area] = true
	table.insert(shows, { room = room, area = area, stage = stage, own = own, start = os.clock() + wait, from = Vector3.zero, far = 1, items = {}, live = {}, ring = {},
		begun = false, done = false, ticked = 0 })
end

-- lets a show that is still going end now
local function cut(room: Room)
	for i = #shows, 1, -1 do
		local show = shows[i]
		if show.room == room then
			if not show.begun then
				begin(show)
			end
			for _, one in show.live do
				one.go(1e3)
			end
			for _, item in show.items do
				item.go(1e3)
			end
			for _, part in show.ring do
				part:Destroy()
			end
			room.busy[show.area] = nil
			table.remove(shows, i)
		end
	end
end

-- reading the rooms --------------------------------------------------------------------------------------------

local function mine(room: Room): boolean
	return room.owner == Players.LocalPlayer.UserId
end

local function paintTable(room: Room)
	if room.parts then
		repaint(room, "table", average(room, room.stage))
	end
end

local function read(plot: Instance)
	local spec = Layout.rooms[tonumber(string.match(plot.Name, "%d+")) or 0]
	local word, owner = (plot:GetAttribute("Stages") or "") :: string, plot:GetAttribute("Owner")
	local room = rooms[plot]
	if not room then
		local made: Room = {
			plot = plot, frame = CFrame.new(spec.x, 0, spec.z) * CFrame.Angles(0, math.rad(spec.yaw), 0), owner = owner, furnished = plot:GetAttribute("Furnished"), arrived = false, word = "", stage = {}, parts = nil, counts = {}, byPart = {},
			watch = {}, due = {}, near = false, keys = {}, placed = {}, making = {}, busy = {}, waiting = {}, folder = nil,
		}
		rooms[plot] = made
		room = made
		if Winter.enabled then
			WinterMesh.ready()
			for _, area in { "floor", "walls", "roof" } do -- the ones winter paints (shared/ArcadePieces/Winter)
				repaint(made, area, 1)
			end
		end
	end
	local mineNow = room :: Room
	-- the machines and stands went in or out: what was placed round them is placed again
	local furnished = plot:GetAttribute("Furnished")
	if furnished ~= mineNow.furnished then
		mineNow.furnished = furnished
		cut(mineNow)
	elseif mineNow.word == word and mineNow.owner == owner then
		return
	end
	-- somebody came or left: no show for what they had already
	local fresh = mineNow.owner ~= owner or not mineNow.arrived
	mineNow.word, mineNow.owner = word, owner
	mineNow.arrived = plot:GetAttribute("Built") ~= nil
	local wanted = Stages.read(word)
	if fresh then
		cut(mineNow)
		table.clear(mineNow.waiting)
	end
	for _, part in Stages.List do
		local id, stage = part.id, wanted[part.id] or 1
		if stage == (mineNow.stage[id] or 1) then
			continue
		elseif not fresh and mineNow.near and stage > (mineNow.stage[id] or 1) then
			if not table.find(mineNow.waiting, id) then
				table.insert(mineNow.waiting, id)
			end
		else
			cut(mineNow)
			mineNow.stage[id] = stage
			repaint(mineNow, id, stage)
		end
	end
	paintTable(mineNow)
end

-- starts what has waited, once its buyer can see it
local function release(room: Room)
	if #room.waiting == 0 or (mine(room) and ArcadeShow.covered()) then
		return
	end
	local wanted, wait = Stages.read(room.word), 0
	for i = #room.waiting, 1, -1 do
		local id = room.waiting[i]
		if not room.busy[id] then
			table.remove(room.waiting, i)
			local stage = wanted[id] or 1
			if stage ~= (room.stage[id] or 1) then
				play(room, id, stage, mine(room), wait)
				wait += APART
			end
		end
	end
end

-- A claw machine's roof is hidden while you play it from above, and a whole machine while it turns into its next one;
-- the snow on it goes with it.
local function hideTops(room: Room)
	local gone: { [string]: boolean } = {}
	for name in MACHINES do
		local machine = room.plot:FindFirstChild(name)
		local top = machine and (machine:FindFirstChild("Top") or machine)
		for _, part in if top then top:GetChildren() else {} do
			if part:IsA("BasePart") and part.Name ~= "PromptPoint" then
				gone[name] = part.LocalTransparencyModifier > 0.5
				break
			end
		end
	end
	for _, placed in room.placed.decor or {} do
		local on = placed.piece.on
		if on then
			placed.part.LocalTransparencyModifier = if gone[on] then 1 else 0
		end
	end
end

-- a light snowfall in your own Arcade, until its roof has been upgraded
local snowing: Room? = nil
local function snowfall()
	local home_: Room? = nil
	if Winter.enabled and not UserInputService.TouchEnabled and not Pace.light() and not Settings.on("calm") then
		for _, room in rooms do
			if room.near and mine(room) and (room.stage.roof or 1) == 1 then
				home_ = room
			end
		end
	end
	if home_ ~= snowing then
		snowing = home_
		WinterFx.roomSnow(if home_ then { cframe = home_.frame * CFrame.new(0, Layout.wall.height - 1, 0), size = Vector3.one } else nil)
	end
end

local function check()
	local eye = Workspace.CurrentCamera.CFrame.Position
	local factories = Workspace:FindFirstChild("Factories")
	for _, plot in if factories then factories:GetChildren() else {} do
		if string.match(plot.Name, "^Plot%d+$") and Unbuilt.known(plot) then
			read(plot)
		end
	end
	-- at most two rooms are ever that near; a phone or a slow device gets the pieces of the nearest one only
	local nearest: Room? = nil
	if UserInputService.TouchEnabled or Pace.light() then
		local least = math.huge
		for _, room in rooms do
			local away = (room.frame.Position - eye).Magnitude - (if room.near then SLACK else 0)
			if away < least then
				least, nearest = away, room
			end
		end
	end
	for plot, room in rooms do
		if not plot:IsDescendantOf(Workspace) then
			cut(room)
			leave(room)
			for _, connection in room.watch do
				connection:Disconnect()
			end
			rooms[plot] = nil
			continue
		end
		local away = (room.frame.Position - eye).Magnitude
		if room.near and (away > NEAR + SLACK or nearest and room ~= nearest) then
			cut(room)
			leave(room)
		elseif away < NEAR and (not nearest or room == nearest) then
			room.near = true
		end
		release(room)
		if room.near then
			if Winter.enabled then
				hideTops(room)
			end
			for _, area in AREAS do
				local key = keyOf(room, area)
				if not room.busy[area] and room.keys[area] ~= key then
					room.keys[area] = key
					refresh(room, area)
					if area == "table" then
						paintTable(room)
					end
				end
			end
		end
	end
	snowfall()
end

-- moving --------------------------------------------------------------------------------------------------------

local moved: { BasePart } = {}
local frames: { CFrame } = {}
local turn = 0
local function animate(now: number)
	if Settings.on("calm") or not Settings.on("mood") then
		return
	end
	local places, lights = now >= nextPlace, now >= nextLight and not Pace.light()
	if not places and not lights then
		return
	end
	nextPlace = if places then now + PLACE_STEP else nextPlace
	if lights then
		nextLight = now + LIGHT_STEP / 2
		turn = 1 - turn -- half of them at a time
	end
	table.clear(moved)
	table.clear(frames)
	local eye = Workspace.CurrentCamera.CFrame.Position
	for _, room in rooms do
		if not room.near or (room.frame.Position - eye).Magnitude > MOVES then
			continue
		end
		for _, placed in room.placed do
			local i = 0
			for _, one in placed do
				local move = one.piece.move
				if not move then
					continue
				end
				i += 1
				if Motion.Places[move] then
					if places then
						table.insert(moved, one.part)
						table.insert(frames, room.frame * Motion.place(one.piece, now))
					end
				elseif lights and i % 2 == turn then
					local color, clear = Motion.light(one.piece, now)
					if one.part.Color ~= color then
						one.part.Color = color
					end
					if one.part.Transparency ~= clear then
						one.part.Transparency = clear
					end
				end
			end
		end
	end
	if #moved > 0 then
		Workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function ArcadeShow.update()
	local now = os.clock()
	for _, room in rooms do
		if #room.due > 0 then
			local due = room.due
			room.due = {}
			for _, object in due do
				if object:IsDescendantOf(room.plot) and object:IsA("BasePart") then
					add(room, object)
					local entry = room.byPart[object]
					local area = entry and Looks.areaOf(room.plot, object)
					local stage = if area == "table" then average(room, room.stage) elseif area then room.stage[area] or 1 else 1
					if entry and area and (stage > 1 or Winter.enabled) then
						paint(room, entry, area, stage)
					end
				end
			end
		end
		for _ = 1, math.min(MAKE, #room.making) do
			local one = table.remove(room.making) :: any
			room.placed[one.area][one.id] = { piece = one.piece, part = make(room, one.piece, 1) }
		end
	end
	if now >= nextCheck then
		nextCheck = now + CHECK
		check()
	end
	for i = #shows, 1, -1 do
		if not step(shows[i], now) then
			table.remove(shows, i)
		end
	end
	animate(now)
end

-- pictures of a part of the Arcade --------------------------------------------------------------------------------

-- one of the rooms this screen knows, the player's own if it can be
local function anyRoom(): Room?
	local found: Room? = nil
	for _, room in rooms do
		if mine(room) then
			return room
		end
		found = found or room
	end
	return found
end

export type Bit = { at: CFrame, size: Vector3, color: Color3, material: string, shape: string?, clear: number, shine: number }

-- The player's own Arcade between two corners, in the room's space, for a picture of it (client/ArcadeView):
-- one part of it at a stage, or, without one, as it is bought.
function ArcadeShow.bits(area: string, stage: number?, low: Vector3, high: Vector3): { Bit }
	local out: { Bit } = {}
	local room = anyRoom()
	if not room then
		return out
	end
	local at: number = stage or Stages.read(room.word)[area] or 1
	local function put(cf: CFrame, size: Vector3, color: Color3, name: string, shape: string?, clear: number, shine: number)
		if clear > 0.9 then
			return
		end
		local pos = cf.Position
		if not shape and math.abs(cf.LookVector.Z) > 0.999 and math.abs(cf.UpVector.Y) > 0.999 then -- cut off at the edge
			local a, b = low:Max(pos - size / 2), high:Min(pos + size / 2)
			if b.X <= a.X or b.Y <= a.Y or b.Z <= a.Z then
				return
			end
			cf, size = CFrame.new((a + b) / 2), b - a
		elseif pos:Max(low) ~= pos or pos:Min(high) ~= pos then
			return
		end
		table.insert(out, { at = cf, size = size, color = color, material = name, shape = shape, clear = clear, shine = shine })
	end
	local entries = live(collect(room)[area])
	for _, entry in entries do
		local look, source, part = Looks.paint(area, at, entry.source, entry.index), entry.source, entry.part
		if not (look and look.hide) then
			local shape = if part:IsA("WedgePart") then "Wedge" elseif part:IsA("Part") and part.Shape ~= Enum.PartType.Block then part.Shape.Name else nil
			put(source.at, source.size, look and look.color or source.color, look and look.material or source.material, shape, entry.clear, look and look.shine or entry.shine)
		end
	end
	local function find(name: string): { Looks.Source }
		local found = {}
		for _, entry in entries do
			if entry.source.name == name then
				table.insert(found, entry.source)
			end
		end
		return found
	end
	for _, piece in Looks.pieces(area, at, find, function()
		return true
	end) do
		if not piece.mesh then -- it would be drawn as a plain block
			put(piece.at, piece.size, piece.color, piece.material, piece.shape, piece.clear or 0, piece.shine or 0)
		end
	end
	return out
end

return ArcadeShow
