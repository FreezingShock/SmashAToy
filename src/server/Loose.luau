-- Loose pieces knocked off toys. The server only keeps the list: what each piece holds, where it
-- lies and when it lands. Nothing here is a part and nothing is simulated; every player close
-- enough is told about new pieces once and draws them (client/Voxels.luau).
-- Nothing is ever thrown away: past a player's budget, voxels and value go into a piece already there.
--
-- Messages, all with `who`, the UserId the pieces belong to:
--   loose  add = pieces (see `pack`), grow = { id, voxels, value }, at = the hit, blast = its size or 0
--   taken  list = { id, voxels, value, voxels left, value left }, to = who took them, if not the owner
--   merge  list = { id, voxels, value, count, position, size, from = { id } }, old pieces joining up
--   toss   list = { id, path }          shift  by = Vector3          clear
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local FrameCost = require(ReplicatedStorage.Shared.FrameCost)
local VoxelBounce = require(ReplicatedStorage.Shared.VoxelBounce)
local VoxelFlight = require(ReplicatedStorage.Shared.VoxelFlight)

local D = Config.Debris

local Loose = {}

export type Piece = {
	id: number,
	voxels: number,
	value: number,
	core: boolean,
	rarity: string?, -- of the toy it came out of
	charm: boolean?, -- a Core that may hold a charm (server/CharmFinds.luau)
	position: Vector3, -- where it lies, or will once it lands
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	reflectance: number,
	lands: number, -- os.clock() when it touches the ground
	count: number, -- pieces in it: more than 1 once old ones have joined up
	perched: boolean?, -- it rests on the toy, so it falls when that part of the toy goes
	area: VoxelFlight.Area, -- the pad it lies round: a helper has pieces in other players' Arcades too
}
export type Spec = {
	cframe: CFrame, size: Vector3, color: Color3, material: Enum.Material, reflectance: number?,
	voxels: number, value: number, core: boolean?, rarity: string?, charm: boolean?,
	from: Vector3, -- the hit it flies away from
	fling: number, -- how hard
	falls: boolean?, -- it lost its support, so it drops instead of flying
	toward: Vector3?, -- tossed to this spot instead
	blast: number?, -- the hit was an explosion this big
	area: VoxelFlight.Area,
}
type Pile = {
	list: { Piece },
	area: VoxelFlight.Area?, -- where the newest pieces fell
	viewers: { [Player]: boolean },
	box: { add: { any }, grow: { any }, at: Vector3, blast: number }?, -- waiting to be sent
	looked: number,
	grouped: number,
	joining: boolean, -- there may be more piles to make
	waiting: { () -> () }, -- pieces of a big break not yet given a place to land
	placed: number, -- since the last frame
	pumping: boolean,
}

local piles: { [Player]: Pile } = {}
local rng = Random.new()
local nextId = 0
local send: (Player, string, any) -> () = function() end

function Loose.init(sender: (Player, string, any) -> ())
	send = sender
end

local function pileOf(player: Player): Pile
	local pile = piles[player]
	if not pile then
		pile = { list = {}, viewers = { [player] = true }, looked = 0, grouped = 0, joining = false, waiting = {}, placed = 0, pumping = false } :: Pile
		piles[player] = pile
	end
	return pile
end

local function tell(player: Player, pile: Pile, kind: string, payload: { [string]: any })
	payload.who = player.UserId
	for viewer in pile.viewers do
		if viewer.Parent then
			send(viewer, kind, payload)
		else
			pile.viewers[viewer] = nil
		end
	end
end

-- a piece as it is sent, in the order client/Voxels.luau reads it
local function pack(piece: Piece, path: VoxelFlight.Path?): { any }
	return { piece.id, piece.position, piece.size, piece.color, piece.material, piece.reflectance,
		piece.voxels, piece.value, piece.core, piece.count, piece.rarity or "", path }
end

-- sends everything one hit broke off in one message
local function flush(player: Player)
	local pile = piles[player]
	local box = pile and pile.box
	if pile and box then
		pile.box = nil
		tell(player, pile, "loose", box)
	end
end

local function boxOf(player: Player, pile: Pile, at: Vector3): any
	if not pile.box then
		pile.box = { add = {}, grow = {}, at = at, blast = 0 }
		task.defer(flush, player)
	end
	return pile.box
end

-- whether two pads are the same one: pads of different rooms are far apart, and a pad moves a little
-- when its room grows
local SAME = 30
local function round(piece: Piece, middle: Vector3): boolean
	return (piece.area.middle - middle).Magnitude < SAME
end

-- A player's pieces, for the Sweeper to choose from; only those round one pad if `middle` is given.
-- Do not change the list.
function Loose.list(player: Player, middle: Vector3?): { Piece }
	local all = if piles[player] then piles[player].list else {}
	if not middle then
		return all
	end
	local here = {}
	for _, piece in all do
		if round(piece, middle) then
			table.insert(here, piece)
		end
	end
	return here
end

function Loose.count(player: Player, middle: Vector3?): number
	return #Loose.list(player, middle)
end

-- what a player has on the floor: its voxels, and whether a Core is among it
function Loose.left(player: Player, middle: Vector3?): (number, boolean)
	local voxels, core = 0, false
	for _, piece in Loose.list(player, middle) do
		voxels += piece.voxels
		core = core or piece.core
	end
	return voxels, core
end

local function places(pile: Pile, except: Piece?): { Vector3 }
	local taken = {}
	for _, piece in pile.list do
		if piece ~= except and piece.lands < math.huge then
			table.insert(taken, piece.position)
		end
	end
	return taken
end

local function gapFor(size: Vector3): number
	return math.max(math.max(size.X, size.Z) + D.Gap, D.TagRoom)
end

-- bends a flight round the standing toy, if it runs into it
local function collide(pile: Pile, piece: Piece, path: VoxelFlight.Path, want: Vector3)
	local area = piece.area
	local start = path.from.Position
	local air = VoxelFlight.air(path)
	local velocity = Vector3.new((want.X - start.X) / air, path.up, (want.Z - start.Z) / air)
	local result = VoxelBounce.run(area, start, velocity, piece.size.Y / 2)
	local points = result.points
	if not points then
		return -- a clear flight
	end
	local last = points[#points]
	local rest = last.at
	if not result.settled then
		-- still rattling about: one last hop to the spot first chosen
		rest = piece.position
		table.insert(points, { at = rest, t = last.t + 0.35, roll = false })
	elseif not result.perched then
		local crowded = false
		for _, other in places(pile, piece) do
			if (other - rest).Magnitude < piece.size.X * 0.9 then
				crowded = true
				break
			end
		end
		if crowded then
			rest = VoxelFlight.spot(area, rest, piece.size, places(pile, piece), piece.size.X + 0.1, 24)
			table.insert(points, { at = rest, t = last.t + 0.2, roll = true })
		end
	end
	for _, point in points do
		point.at -= rest
	end
	piece.position, piece.perched = rest, result.perched
	path.to, path.via = rest, points
end

-- picks where a piece lands and how it gets there
local function throw(pile: Pile, piece: Piece, from: CFrame, want: Vector3, up: number, delay: number, turns: number): VoxelFlight.Path
	local gap = if #pile.list < D.Crowded then gapFor(piece.size) else math.max(piece.size.X, piece.size.Z) + 0.1
	piece.position = VoxelFlight.spot(piece.area, want, piece.size, places(pile, piece), gap,
		if #pile.list < D.Crowded then 64 else 24)
	local way = (piece.position - from.Position) * Vector3.new(1, 0, 1)
	local path: VoxelFlight.Path = {
		from = from, to = piece.position,
		up = VoxelFlight.lift(from.Position, piece.position, up), delay = delay, turns = turns,
		-- tumbles the way it flies
		axis = if way.Magnitude > 0.1 then Vector3.yAxis:Cross(way.Unit) else Vector3.xAxis,
		yaw = rng:NextNumber(-0.7, 0.7),
	}
	piece.perched = false
	if piece.area.solid and not piece.core then
		collide(pile, piece, path, want) -- thrown the way it was aimed: the spot kept clear of the toy
	end
	piece.lands = os.clock() + (VoxelFlight.times(path))
	return path
end

-- A piece counts from the moment it is added, but finding it a place to lie is the costly part, so a
-- big break is spread over a few frames. Until then it cannot be picked up.
local placeWaiting = FrameCost.wrap("loosePlace", function(pile: Pile)
	while #pile.waiting > 0 and pile.placed < D.PerFrame do
		pile.placed += 1
		table.remove(pile.waiting, 1)()
	end
end)

local function pump(player: Player, pile: Pile)
	pile.pumping, pile.placed = false, 0
	if piles[player] ~= pile then
		return -- gone, and what was waiting went with the rest
	end
	placeWaiting(pile)
	if pile.placed > 0 then
		pile.pumping = true
		task.delay(0, pump, player, pile)
	end
end

local function queue(player: Player, pile: Pile, place: () -> (), now: boolean)
	if now or (#pile.waiting == 0 and pile.placed < D.PerFrame) then
		pile.placed += 1
		place()
	else
		table.insert(pile.waiting, place)
	end
	if not pile.pumping then
		pile.pumping = true
		task.delay(0, pump, player, pile)
	end
end

function Loose.add(player: Player, spec: Spec)
	local pile = pileOf(player)
	pile.area = spec.area
	if #pile.list >= D.MaxPerPlayer and not spec.core then
		-- the smallest one grows, so no piece ends up holding everything
		local least: Piece? = nil
		for _, piece in pile.list do
			if not piece.core and (not least or piece.voxels < least.voxels) then
				least = piece
			end
		end
		if least then
			least.voxels += spec.voxels
			least.value += spec.value
			table.insert(boxOf(player, pile, spec.from).grow, { least.id, least.voxels, least.value })
			return
		end
	end
	nextId += 1
	local piece: Piece = {
		id = nextId, voxels = spec.voxels, value = spec.value, core = spec.core == true, rarity = spec.rarity, charm = spec.charm,
		position = spec.cframe.Position, size = spec.size, color = spec.color, material = spec.material,
		reflectance = spec.reflectance or 0, lands = math.huge, count = 1, area = spec.area,
	}
	local at = spec.cframe.Position
	local away = (at - spec.from) * Vector3.new(1, 0, 1)
	-- a crack runs outward from the hit, faster in an explosion
	local delay = math.min((at - spec.from).Magnitude * (if spec.blast then 0.008 else 0.014), 0.22)
	local want, up, turns
	if spec.toward then
		want, up, turns = spec.toward, rng:NextNumber(30, 38), rng:NextInteger(1, 2)
	elseif spec.falls then
		-- the bottom goes first and the rest comes down after it
		delay = 0.05 + math.max(0, at.Y - spec.area.middle.Y) * 0.018
		want, up, turns = at + rng:NextUnitVector() * 1.5, rng:NextNumber(2, 7), 1
	else
		local heading = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
		heading = CFrame.Angles(0, rng:NextNumber(-0.6, 0.6), 0) * heading
		want = at + heading * rng:NextNumber(2, 5.5) * spec.fling
		up, turns = rng:NextNumber(17, 32) * math.sqrt(spec.fling), rng:NextInteger(1, 2)
	end
	if not spec.toward then
		local middle, edge = spec.area.middle, spec.area.floor
		local out = math.max(math.abs(want.X - middle.X), math.abs(want.Z - middle.Z))
		if #pile.list >= D.Crowded then
			-- a big break covers the whole floor instead of heaping up in one place
			want = middle + Vector3.new(rng:NextNumber(-edge, edge), 0, rng:NextNumber(-edge, edge))
		elseif out > edge then
			-- flung past the edge: somewhere short of it, or they all line up along the wall
			want = middle + (want - middle) * (edge / out * rng:NextNumber(0.45, 1))
		end
	end
	if spec.core then
		up, delay, turns = 46, 0.1, 2
	end
	table.insert(pile.list, piece)
	queue(player, pile, function()
		local box = boxOf(player, pile, spec.from)
		box.blast = math.max(box.blast, spec.blast or 0)
		table.insert(box.add, pack(piece, throw(pile, piece, spec.cframe, want, up, delay, turns)))
	end, spec.core == true)
end

-- Pieces resting on the toy drop when what held them has gone: everyone's, because helpers have their
-- own round the same toy. `area` is the toy as it is now; without one the toy has left the pad at `middle`.
function Loose.settle(middle: Vector3, area: VoxelFlight.Area?)
	for player, pile in piles do
		local bare: VoxelFlight.Area? = area
		local moved = {}
		for _, piece in pile.list do
			if not round(piece, middle) then
				continue
			end
			if not bare then
				local copy = table.clone(piece.area)
				copy.solid = nil
				bare = copy
			end
			piece.area = bare :: VoxelFlight.Area
			local solid = piece.area.solid
			if piece.perched and not (solid and solid(piece.position - Vector3.new(0, piece.size.Y / 2 + 0.15, 0))) then
				local path = throw(pile, piece, CFrame.new(piece.position), piece.position, 4, rng:NextNumber(0, 0.1), 1)
				table.insert(moved, { piece.id, path })
			end
		end
		if #moved > 0 then
			flush(player) -- what is still waiting to be sent has to arrive first
			tell(player, pile, "toss", { list = moved })
		end
	end
end

-- tosses every ordinary piece round a pad to one spot beside it
function Loose.gather(player: Player, to: Vector3)
	local pile = piles[player]
	if not pile or not pile.area then
		return
	end
	local moved = {}
	for _, piece in pile.list do
		if not piece.core and piece.lands <= os.clock() and round(piece, to) then
			local path = throw(pile, piece, CFrame.new(piece.position), to, rng:NextNumber(26, 34), rng:NextNumber(0, 0.15), 1)
			table.insert(moved, { piece.id, path })
		end
	end
	if #moved > 0 then
		tell(player, pile, "toss", { list = moved })
	end
end

-- who can see a player's pieces: anyone who comes close is sent the lot, once
local function look(player: Player, pile: Pile)
	local area = pile.area
	if not area then
		return
	end
	local middles = { area.middle }
	for _, piece in pile.list do
		local known = false
		for _, middle in middles do
			known = known or round(piece, middle)
		end
		if not known then
			table.insert(middles, piece.area.middle)
		end
	end
	for _, other in Players:GetPlayers() do
		local root = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		local far = math.huge
		for _, middle in if root then middles else {} do
			far = math.min(far, ((root :: BasePart).Position - middle).Magnitude)
		end
		if other == player then
			continue
		elseif not pile.viewers[other] and far < D.See then
			pile.viewers[other] = true
			local all = {}
			for _, piece in pile.list do
				if piece.lands < math.huge then -- the rest are still to be sent to everyone
					table.insert(all, pack(piece))
				end
			end
			send(other, "loose", { who = player.UserId, add = all, grow = {}, at = area.middle, blast = 0 })
		elseif pile.viewers[other] and far > D.See * 1.3 then
			pile.viewers[other] = nil
			send(other, "clear", { who = player.UserId })
		end
	end
end

local function remove(pile: Pile, piece: Piece)
	local index = table.find(pile.list, piece)
	if index then
		table.remove(pile.list, index)
	end
end

-- the piece is passed along so a Core can be told from the rest
type Take = (number, number, Piece?) -> (number, number)

-- moves what `take` accepts out of a piece; returns the line to send, or nil if it took nothing
local function takeFrom(pile: Pile, piece: Piece, take: Take): { any }?
	local voxels, value = take(piece.voxels, piece.value, piece)
	if voxels <= 0 then
		return nil
	end
	piece.voxels -= voxels
	piece.value -= value
	if piece.voxels <= 1e-6 then
		piece.voxels, piece.value = 0, 0
		remove(pile, piece)
	end
	return { piece.id, voxels, value, piece.voxels, piece.value }
end

-- Pieces left lying join their neighbours into piles, so the floor stays easy to read and to
-- collect. A pile holds exactly what went into it. Cores are never touched.
local function group(player: Player, pile: Pile, now: number)
	local old = {}
	for _, piece in pile.list do
		if not piece.core and not piece.perched and now - piece.lands >= D.GroupAfter then
			table.insert(old, piece)
		end
	end
	if #old < 2 then
		pile.joining = false
		return
	end
	-- the biggest draw the others in, so a pile already there takes the newcomers
	table.sort(old, function(a, b)
		if a.voxels == b.voxels then
			return a.id < b.id
		end
		return a.voxels > b.voxels
	end)
	local gone: { [Piece]: boolean } = {}
	local merged = {}
	for _, seed in old do
		if #merged >= D.PilesAtOnce then
			break
		end
		if gone[seed] then
			continue
		end
		local near = {}
		for _, other in old do
			if other ~= seed and not gone[other] and (other.position - seed.position).Magnitude <= D.GroupRadius then
				table.insert(near, other)
			end
		end
		if #near == 0 or (seed.count == 1 and #near + 1 < D.GroupLeast) then
			continue
		end
		gone[seed] = true
		local from = {}
		local single = math.max(seed.size.X, seed.size.Y, seed.size.Z) / seed.count ^ (1 / 3)
		for _, other in near do
			gone[other] = true
			seed.voxels += other.voxels
			seed.value += other.value
			seed.count += other.count
			table.insert(from, other.id)
		end
		-- one bigger block, still standing on the same floor
		local bottom = seed.position.Y - seed.size.Y / 2
		local edge = math.min(D.GroupEdge, single * seed.count ^ (1 / 3))
		seed.size = Vector3.one * edge
		seed.position = Vector3.new(seed.position.X, bottom + edge / 2, seed.position.Z)
		table.insert(merged, { seed.id, seed.voxels, seed.value, seed.count, seed.position, seed.size, from })
	end
	pile.joining = #merged >= D.PilesAtOnce
	if #merged == 0 then
		return
	end
	local kept = {}
	local absorbed: { [number]: boolean } = {}
	for _, line in merged do
		for _, id in line[7] do
			absorbed[id] = true
		end
	end
	for _, piece in pile.list do
		if not absorbed[piece.id] then
			table.insert(kept, piece)
		end
	end
	pile.list = kept
	flush(player) -- anything still waiting to be sent has to arrive first
	tell(player, pile, "merge", { list = merged })
end

-- Offers landed pieces near the character to `take`, which returns how many voxels and how much
-- value the bag accepted. Returns how many pieces gave something.
-- `old`: pieces that have lain this many seconds come from anywhere in the room
local ROOM = 80
function Loose.step(player: Player, position: Vector3?, take: Take, reach: number?, old: number?): number
	local pile = piles[player]
	if not pile then
		return 0
	end
	local now = os.clock()
	if now - pile.looked > 0.5 then
		pile.looked = now
		look(player, pile)
	end
	if now - pile.grouped > (if pile.joining then D.PilePace else 1) then
		pile.grouped = now
		group(player, pile, now)
	end
	if not position then
		return 0
	end
	local near = {}
	local far = reach or D.CollectRadius
	for _, piece in pile.list do
		local distance = (piece.position - position).Magnitude
		if (distance < far or old and distance < ROOM and now > piece.lands + old) and now >= piece.lands then
			table.insert(near, { piece = piece, distance = distance })
		end
	end
	if #near == 0 then
		return 0
	end
	-- nearest first, so they stream in and the last of the bag's space goes to what is at your feet
	table.sort(near, function(a, b)
		return a.distance < b.distance
	end)
	local taken = {}
	for _, one in near do
		local line = takeFrom(pile, one.piece, take)
		if line then
			table.insert(taken, line)
		end
	end
	if #taken > 0 then
		tell(player, pile, "taken", { list = taken })
	end
	return #taken
end

-- moves a player's pieces along with their smash pad
function Loose.shift(player: Player, delta: Vector3)
	local pile = piles[player]
	if not pile then
		return
	end
	for _, place in pile.waiting do
		place() -- thrown at the old place, like the rest
	end
	table.clear(pile.waiting)
	for _, piece in pile.list do
		piece.position += delta
	end
	if pile.area then
		pile.area = table.clone(pile.area)
		pile.area.middle += delta
	end
	for _, piece in pile.list do
		piece.area = table.clone(piece.area)
		piece.area.middle += delta
	end
	flush(player) -- what is still waiting was thrown at the old place
	tell(player, pile, "shift", { by = delta })
end

-- Offers one piece to `take`. It flies to `to`, a worker, if given. Returns true if any was taken.
function Loose.take(player: Player, piece: Piece, take: Take, to: Vector3?): boolean
	local pile = piles[player]
	if not pile or not table.find(pile.list, piece) then
		return false
	end
	local line = takeFrom(pile, piece, take)
	if line then
		tell(player, pile, "taken", { list = { line }, to = to })
	end
	return line ~= nil
end

-- Removes all of a player's pieces and returns their total voxels and value, and the Cores among them.
function Loose.drain(player: Player): (number, number, { Piece })
	local voxels, value = 0, 0
	local cores: { Piece } = {}
	local pile = piles[player]
	if pile then
		for _, piece in pile.list do
			voxels += piece.voxels
			value += piece.value
			if piece.core and piece.rarity then
				table.insert(cores, piece)
			end
		end
		pile.box = nil
		tell(player, pile, "clear", {})
	end
	piles[player] = nil
	for _, other in piles do
		other.viewers[player] = nil
	end
	return voxels, value, cores
end

return Loose
