-- Every loose voxel on this screen, from the crack in the toy to the bag. The server says what broke
-- off, where it will lie and who took it (server/Loose.luau); the flight is shared/VoxelFlight.
--
-- Built to stay cheap however much breaks: one loop, parts moved together with BulkMoveTo and used
-- again, a piece costs nothing once it lies still, and price tags only on the nearest ones. The glow
-- round the pieces is PileGlow's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local Config = require(Shared:WaitForChild("Config"))
local Stages = require(Shared:WaitForChild("Stages"))
local VoxelFlight = require(Shared:WaitForChild("VoxelFlight"))

local Anim = require(script.Parent.Anim)
local CombatCam = require(script.Parent.CombatCam)
local Fx = require(script.Parent.Fx)
local Tickets = require(script.Parent.Tickets)
local Gains = require(script.Parent.Gains)
local Particles = require(script.Parent.Particles)
local PileGlow = require(script.Parent.PileGlow)
local PriceTag = require(script.Parent.PriceTag)
local SlowMo = require(script.Parent.SlowMo)
local SaleShow = require(script.Parent.SaleShow)
local Settings = require(script.Parent.Settings)

local D = Config.Debris
local HOT = Color3.fromRGB(255, 246, 214)
local EMBER = Color3.fromRGB(255, 122, 32)
local EMBERS = 24 -- pieces out of a blast that glow at once: a floor full of neon is only a white blur
-- while the fight camera is out, parts this many studs from it are gone, and whole again further off;
-- a price tag that near would fill the screen
local GONE, WHOLE, TAG_NEAR = 6, 11, 12
-- a tag is sized in studs: on a phone one this near the camera would fill a corner of the screen, so it
-- is not worn
local PHONE_CLOSE = 11
local FAR = CFrame.new(0, 3000, 0) -- where spare parts wait; Roblox deletes what goes too far down

local Voxels = {}

type Piece = {
	id: number, part: Part, own: boolean, core: boolean, rarity: string?,
	size: Vector3, color: Color3, material: Enum.Material,
	voxels: number, value: number, count: number,
	path: any, began: number, touch: number, rests: number, -- while it flies
	touched: boolean, hot: boolean, ember: boolean, neon: boolean?,
	at: Vector3, -- where it lies
	tag: PriceTag.Tag?,
	light: PointLight?,
	ribbon: any,
	bump: number, -- when it last grew
	sleeping: boolean,
	thin: number?, -- how see-through it is, being near the fight camera
}
type Pull = {
	part: Part, size: Vector3, from: CFrame, began: number, length: number, side: number, spin: Vector3,
	target: () -> Vector3?, last: Vector3, own: boolean, voxels: number, value: number, core: boolean, id: number, color: Color3, ribbon: any,
	rarity: string?, glows: boolean, -- lit in that rarity's colors
	thin: number?,
}
type Crumb = { part: Part, position: Vector3, velocity: Vector3, spin: Vector3, age: number, life: number, size: number, floor: number }

local piles: { [number]: { [number]: Piece } } = {} -- by owner, then id
local moving: { Piece } = {}
local pulls: { Pull } = {}
local crumbs: { Crumb } = {}
local folder: Folder? = nil
local spareParts: { Part } = {}
local spareRibbons: { any } = {}
local ribbons = 0
local lastClick, streak, lastPickup, sparked = 0, 0, -10, 0
local climbed = 0 -- pickup notes heard in this streak
local sorted = 0 -- when the price tags were last handed out
local firstRound = false -- a first smash breaks into a wall of prices, so only a few show
local embers = 0
local wave: { part: Part, began: number, size: number }? = nil

local function phone(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function home(): Folder
	if not folder or not folder.Parent then
		local made = Instance.new("Folder")
		made.Name = "LooseVoxels"
		made.Parent = Workspace
		folder = made
	end
	return folder :: Folder
end

-- parts and ribbons, used again and again -------------------------------------------------

local function takePart(parent: Instance): Part
	local part = table.remove(spareParts)
	if not part then
		part = Instance.new("Part")
		part.Name = "Voxel"
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	end
	local made = part :: Part
	made.Transparency, made.LocalTransparencyModifier = 0, 0
	if made.Parent ~= parent then
		made.Parent = parent
	end
	return made
end

local function giveBack(part: Part)
	part.CFrame = FAR
	if #spareParts < D.MaxPerPlayer + D.Crumbs then
		part.Parent = home()
		table.insert(spareParts, part)
	else
		part:Destroy()
	end
end

-- a fading streak behind a part; nil when enough of them are flying
local function ribbonOn(part: Part, color: Color3, width: number, life: number): any
	if ribbons >= D.Trails or Anim.reduced() or Settings.get("particles") <= 0 then
		return nil
	end
	ribbons += 1
	local ribbon = table.remove(spareRibbons)
	if not ribbon then
		ribbon = { a = Instance.new("Attachment"), b = Instance.new("Attachment"), trail = Instance.new("Trail") }
		ribbon.trail.Attachment0, ribbon.trail.Attachment1 = ribbon.a, ribbon.b
		ribbon.trail.LightEmission = 0.7
		ribbon.trail.FaceCamera = true
		ribbon.trail.MinLength = 0.05
		ribbon.trail.Transparency = NumberSequence.new(0.25, 1)
		ribbon.trail.WidthScale = NumberSequence.new(1, 0)
	end
	ribbon.a.Position, ribbon.b.Position = Vector3.new(0, width / 2, 0), Vector3.new(0, -width / 2, 0)
	ribbon.trail.Color, ribbon.trail.Lifetime = ColorSequence.new(color), life
	ribbon.a.Parent, ribbon.b.Parent, ribbon.trail.Parent = part, part, part
	ribbon.trail:Clear()
	ribbon.trail.Enabled = true
	return ribbon
end

local function dropRibbon(ribbon: any)
	if ribbon then
		ribbons -= 1
		ribbon.trail.Enabled = false
		ribbon.a.Parent, ribbon.b.Parent, ribbon.trail.Parent = nil, nil, nil
		table.insert(spareRibbons, ribbon)
	end
end

-- pieces --------------------------------------------------------------------------------------

local function wake(piece: Piece)
	if piece.sleeping then
		piece.sleeping = false
		table.insert(moving, piece)
	end
end

local function cool(piece: Piece)
	if piece.neon then
		piece.neon = false
		embers -= 1
		piece.part.Material = piece.material
	end
end

local function forget(piles_: { [number]: Piece }, piece: Piece)
	piles_[piece.id] = nil
	cool(piece)
	PileGlow.forget(piece)
	dropRibbon(piece.ribbon)
	piece.ribbon = nil
	if piece.tag then
		PriceTag.free(piece.tag)
		piece.tag = nil
	end
	if piece.light then
		piece.light:Destroy()
		piece.light = nil
	end
	piece.id = -1 -- the loop drops it
end

local function fly(piece: Piece, path: any, now: number)
	piece.path, piece.began = path, now
	piece.touch, piece.rests = VoxelFlight.times(path)
	piece.touched = false
	piece.at = path.to
	wake(piece)
end

-- small blocks off a piece that breaks, thrown the way it goes: they only fall and shrink
local function crumble(position: Vector3, size: Vector3, color: Color3, material: Enum.Material, count: number, push: Vector3, floor: number)
	local cap = math.floor((if phone() then D.PhoneCrumbs else D.Crumbs) * Settings.get("particles"))
	for _ = 1, count do
		if #crumbs >= cap then
			return
		end
		local part = takePart(home())
		local side = (0.16 + math.random() * 0.2) * math.max(size.X, size.Y, size.Z)
		part.Size, part.Color, part.Material, part.Reflectance = Vector3.one * side, color, material, 0
		local out = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
		local start = position + out * size
		part.CFrame = CFrame.new(start)
		table.insert(crumbs, {
			part = part, position = start, velocity = push + out * 22 + Vector3.new(0, 10 + math.random() * 16, 0),
			spin = out * 30, age = 0, life = 0.5 + math.random() * 0.45, size = side, floor = floor + side / 2,
		})
	end
end

-- bits of the toy thrown out of a hit (client/Impact), mostly along `push`
function Voxels.shards(position: Vector3, color: Color3, count: number, push: Vector3, size: number)
	crumble(position, Vector3.one * size * 1.4, color, Enum.Material.SmoothPlastic, count, push, position.Y - 30)
end

local function add(piles_: { [number]: Piece }, own: boolean, line: { any }, now: number, blast: number)
	local id, at, size, color, material, reflectance, voxels, value, core, count, rarity, path = table.unpack(line, 1, 12)
	local part = takePart(home())
	part.Size, part.Color, part.Material, part.Reflectance = size, color, material, reflectance
	local piece: Piece = {
		id = id, part = part, own = own, core = core, rarity = rarity, size = size, color = color, material = material,
		voxels = voxels, value = value, count = count, path = nil, began = now, touch = 0, rests = 0,
		touched = true, hot = false, ember = blast > 0, at = at, tag = nil, light = nil, ribbon = nil, bump = -10, sleeping = true,
	}
	piles_[id] = piece
	if core then
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = color, 12, 3, false
		light.Parent = part
		piece.light = light
	end
	if path then
		part.CFrame = path.from
		fly(piece, path, now)
	else
		part.CFrame = CFrame.new(at)
	end
	return piece
end

-- a dome of light that races out of an explosion and along the floor
local function shockwave(at: Vector3, blast: number)
	if Settings.on("calm") or Anim.reduced() then
		return
	end
	if wave then
		giveBack(wave.part)
	end
	local part = takePart(home())
	part.Shape = Enum.PartType.Ball
	part.Material, part.Color, part.Reflectance = Enum.Material.ForceField, Color3.fromRGB(255, 214, 140), 0
	part.Size, part.CFrame = Vector3.one, CFrame.new(at)
	wave = { part = part, began = os.clock(), size = 9 + blast * 5 }
	Particles.play("blast", at, { scale = 0.8 + blast * 0.3 })
end

local function pileOf(who: number): ({ [number]: Piece }, boolean)
	local pile = piles[who]
	if not pile then
		pile = {}
		piles[who] = pile
	end
	return pile, who == Players.LocalPlayer.UserId
end

local function click(name: string, pitch: number): boolean
	local now = os.clock()
	if now - lastClick <= 0.045 then
		return false
	end
	lastClick = now
	return Fx.play(name, pitch)
end

-- messages -------------------------------------------------------------------------------------

function Voxels.loose(data: any)
	local pile, own = pileOf(data.who)
	local now = os.clock()
	local flying = 0
	for _, line in data.add do
		local piece = add(pile, own, line, now, data.blast)
		if piece.path then
			flying += 1
		end
	end
	if flying > 0 and data.blast > 0 then
		shockwave(data.at, data.blast)
	end
	for _, line in data.grow do
		local piece = pile[line[1]]
		if piece then
			-- voxels past the limit jump into a piece that is already there
			piece.voxels, piece.value, piece.bump = line[2], line[3], now
			local grown = piece.size * 1.05
			piece.size = grown:Min(Vector3.one * math.max(D.MaxEdge, piece.size.X, piece.size.Y, piece.size.Z))
			wake(piece)
			if piece.tag then
				PriceTag.set(piece.tag, piece)
			end
		end
	end
end

-- old pieces joining up: the others hop into one, which swells
function Voxels.merge(data: any)
	local pile, own = pileOf(data.who)
	local now = os.clock()
	local joined = 0
	for _, line in data.list do
		local id, voxels, value, count, at, size, from = table.unpack(line, 1, 7)
		local into = pile[id]
		if not into then
			continue
		end
		for i, other in from do
			local piece = pile[other]
			if not piece then
				continue
			end
			local part = piece.part
			joined += 1
			local pull: Pull = {
				part = part, size = piece.size, from = part.CFrame, began = now + math.min(i * 0.02, 0.3),
				length = VoxelFlight.pullTime((at - part.Position).Magnitude), side = if i % 2 == 0 then 1 else -1, spin = Vector3.zero,
				target = function()
					return at
				end, last = at, own = false, voxels = 0, value = 0, core = false, id = other, color = piece.color, ribbon = false,
				rarity = piece.rarity, glows = own,
			}
			PileGlow.pass(piece, pull)
			forget(pile, piece)
			part.Color, part.Material = piece.color, piece.material
			part.Parent = home()
			table.insert(pulls, pull)
		end
		into.voxels, into.value, into.count, into.size, into.at = voxels, value, count, size, at
		into.path = nil
		into.part.Size, into.part.CFrame = size, CFrame.new(at) * into.part.CFrame.Rotation
		into.bump = now + 0.4 -- it swells as the others arrive
		wake(into)
		if into.tag then
			-- taken again so it sits above the bigger block
			PriceTag.free(into.tag)
			into.tag = nil
		end
	end
	if joined > 0 then
		click("up_cubes", 0.7)
		sorted = 0
	end
	if own and joined > 0 then
		Fx.play("parts_pile")
	end
end

function Voxels.toss(data: any)
	local pile = pileOf(data.who)
	local now = os.clock()
	for _, line in data.list do
		local piece = pile[line[1]]
		if piece then
			local path = line[2]
			path.from = piece.part.CFrame -- from where it is on this screen
			path.crumbs = true -- it broke off long ago
			fly(piece, path, now)
		end
	end
end

function Voxels.shift(data: any)
	local pile = pileOf(data.who)
	for _, piece in pile do
		piece.at += data.by
		piece.part.CFrame += data.by
		if piece.path then
			piece.path.from += data.by
			piece.path.to += data.by
		end
	end
end

function Voxels.clear(data: any)
	local pile = pileOf(data.who)
	for _, piece in pile do
		local part = piece.part
		forget(pile, piece)
		giveBack(part)
	end
	piles[data.who] = nil
end

-- from the server's state: what parts sell for right now, and whether the bag has room
function Voxels.setState(state: any)
	local was = firstRound
	firstRound = Stages.firstRound(state)
	local full = state.bagVoxels >= state.capacity - 1e-3
	PileGlow.setFull(full)
	local rated, filled = PriceTag.setRate(state.sellRate or 1), PriceTag.setFull(full)
	if rated or filled or was ~= firstRound then
		for _, piece in pileOf(Players.LocalPlayer.UserId) do
			if piece.tag then
				PriceTag.set(piece.tag, piece)
			end
		end
	end
end

-- the chest of whoever the pieces fly to
local function chestOf(who: number): () -> Vector3?
	return function()
		local player = Players:GetPlayerByUserId(who)
		local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		return if root then (root :: BasePart).Position + Vector3.new(0, 0.4, 0) else nil
	end
end

local function fetch(data: any)
	local pile, own = pileOf(data.who)
	local now = os.clock()
	local target: () -> Vector3? = if data.to then function()
		return data.to + Vector3.new(0, 2, 0)
	end else chestOf(data.who)
	local gap = math.min(D.Stream, D.StreamMost / #data.list)
	for i, line in data.list do
		local id, voxels, value, left, leftValue = table.unpack(line, 1, 5)
		local piece = pile[id]
		if not piece then
			if own then
				Gains.land(voxels, value)
			end
			continue
		end
		local from = piece.part.CFrame
		local part, size = piece.part, piece.size
		if left > 0 then
			-- the bag filled up: a share of it goes and the rest stays, a little smaller
			local share = math.clamp((voxels / (voxels + left)) ^ (1 / 3), 0.3, 0.8)
			part = takePart(home())
			part.Color, part.Material, part.Reflectance = piece.color, piece.material, 0
			size = piece.size * share
			piece.voxels, piece.value, piece.bump = left, leftValue, now
			wake(piece)
			if piece.tag then
				PriceTag.set(piece.tag, piece)
			end
		end
		local aim = target() or from.Position
		local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 16
		local pull: Pull = {
			part = part, size = size, from = from, began = now + (i - 1) * gap,
			length = VoxelFlight.pullTime((aim - from.Position).Magnitude), side = if i % 2 == 0 then 1 else -1, spin = spin,
			target = target, last = aim, own = own, voxels = voxels, value = value, core = piece.core, id = piece.id, color = piece.color, ribbon = nil,
			rarity = piece.rarity, glows = own,
		}
		if left <= 0 then
			PileGlow.pass(piece, pull) -- it stays lit all the way in
			forget(pile, piece)
			part.Color, part.Material = piece.color, piece.material
			part.Parent = home()
		end
		table.insert(pulls, pull)
	end
end

function Voxels.taken(data: any)
	local own = data.who == Players.LocalPlayer.UserId
	if own then
		for _, line in data.list do
			Gains.leave(line[2], line[3]) -- the counters wait for them from now
		end
	end
	-- in the slow motion of a finishing blow they stay to be seen, and fly to the bag after it
	local wait_ = SlowMo.wait()
	if own and wait_ > 0 then
		task.delay(wait_, fetch, data)
	else
		fetch(data)
	end
end

-- every frame -------------------------------------------------------------------------------------

-- a piece reached the bag
local function arrive(pull: Pull, now: number)
	if not pull.own then
		return
	end
	streak = if now - lastPickup < D.Streak then streak + 1 else 1
	climbed = if streak == 1 then 0 else climbed
	lastPickup = now
	Gains.land(pull.voxels, pull.value)
	SaleShow.saw(pull.color)
	-- up a scale while they keep coming, a step for each note that is heard
	if not pull.core and click("pickup", 0.9 * 2 ^ (math.min(climbed + 1, 10) / 14)) then
		climbed += 1
	end
	if pull.core then
		Tickets.landed(pull.id, pull.last)
		Particles.play("unlock", pull.last, { color = pull.color, scale = 0.7 })
		Fx.play("core_grab")
		Fx.shake(0.4)
	elseif streak % 2 == 1 and now - sparked > 0.06 then
		sparked = now
		Particles.play("collect", pull.last, { color = PileGlow.mainOf(pull) })
	end
end

local parts: { BasePart } = {}
local frames: { CFrame } = {}
local function move(part: BasePart, frame: CFrame)
	table.insert(parts, part)
	table.insert(frames, frame)
end

local function stepPiece(piece: Piece, now: number): boolean
	local since = now - piece.bump
	local grow = if since < 0 then 0 else math.max(0, 1 - since / 0.25)
	local swell = 1 + 0.3 * math.sin(grow * math.pi) * grow
	local path = piece.path
	if not path then
		piece.part.Size = piece.size * swell
		return since < 0.25
	end
	local t = now - piece.began
	local frame, wide, tall, heat = VoxelFlight.at(path, t)
	move(piece.part, frame)
	piece.part.Size = Vector3.new(piece.size.X * wide, piece.size.Y * tall, piece.size.Z * wide) * swell
	-- white at the crack, then its own color; out of an explosion it glows and cools
	local cooling = if piece.ember then math.clamp(1 - (t - path.delay - 0.25) / 0.7, 0, 1) else 0
	if heat > 0 or cooling > 0 and t > path.delay then
		if not piece.hot then
			piece.hot = true
			if piece.ember and embers < EMBERS then
				embers += 1
				piece.neon = true
				piece.part.Material = Enum.Material.Neon
				piece.ribbon = ribbonOn(piece.part, EMBER, 0.7, 0.35)
			end
		end
		local base = piece.color:Lerp(EMBER, cooling * 0.85)
		piece.part.Color = if Settings.on("calm") then base else base:Lerp(HOT, heat * 0.8)
		if cooling <= 0.35 and piece.neon then
			cool(piece)
		end
	elseif piece.hot then
		piece.hot = false
		cool(piece)
		piece.part.Color, piece.part.Material = piece.color, piece.material
		dropRibbon(piece.ribbon)
		piece.ribbon = nil
	end
	-- the moment it leaves the toy, it sheds crumbs
	if t >= path.delay + VoxelFlight.Crack and not piece.sleeping and path.crumbs == nil then
		path.crumbs = true
		local way = (path.to - path.from.Position) * Vector3.new(1, 0, 1)
		crumble(path.from.Position, piece.size, piece.color, piece.material, if piece.ember then 4 else 3, way * 1.6, path.to.Y - piece.size.Y / 2)
	end
	if not piece.touched and t >= piece.touch then
		piece.touched = true
		sorted = math.min(sorted, now - 0.15) -- its price tag goes up any moment
		if piece.own then
			Fx.play("parts_land", 0.85 + math.random() * 0.3)
		end
		if piece.core or #moving < 24 then
			Particles.play("thud", path.to - Vector3.new(0, piece.size.Y / 2, 0), { color = piece.color, scale = if piece.core then 1.5 else 1 })
		end
	end
	if t >= piece.rests and not piece.hot then
		piece.path = nil
		piece.part.Size = piece.size
		return grow > 0
	end
	return true
end

local function stepPulls(now: number)
	for i = #pulls, 1, -1 do
		local pull = pulls[i]
		local t = (now - pull.began) / pull.length
		if t < 0 then
			continue
		end
		pull.last = pull.target() or pull.last
		if t >= 1 then
			table.remove(pulls, i)
			dropRibbon(pull.ribbon)
			PileGlow.forget(pull)
			giveBack(pull.part)
			arrive(pull, now)
			continue
		end
		if t > 0.25 and pull.ribbon == nil then
			pull.ribbon = ribbonOn(pull.part, if pull.glows then PileGlow.mainOf(pull) else pull.color:Lerp(HOT, 0.35), 0.8, 0.24) or false
		end
		local position, scale = VoxelFlight.pull(pull.from.Position, pull.last, pull.side, t)
		pull.part.Size = pull.size * scale
		move(pull.part, CFrame.new(position) * CFrame.Angles(pull.spin.X * t, pull.spin.Y * t, pull.spin.Z * t) * pull.from.Rotation)
	end
end

local function stepCrumbs(dt: number)
	for i = #crumbs, 1, -1 do
		local crumb = crumbs[i]
		crumb.age += dt
		if crumb.age >= crumb.life then
			crumbs[i] = crumbs[#crumbs]
			crumbs[#crumbs] = nil
			giveBack(crumb.part)
			continue
		end
		crumb.velocity -= Vector3.new(0, VoxelFlight.Gravity * dt, 0)
		crumb.position += crumb.velocity * dt
		if crumb.position.Y < crumb.floor then
			crumb.position = Vector3.new(crumb.position.X, crumb.floor, crumb.position.Z)
			crumb.velocity *= Vector3.new(0.6, -0.4, 0.6)
		end
		local left = (crumb.life - crumb.age) / 0.2
		if left < 1 then
			crumb.part.Size = Vector3.one * math.max(0.05, crumb.size * left)
		end
		local a = crumb.spin * crumb.age
		move(crumb.part, CFrame.new(crumb.position) * CFrame.Angles(a.X, a.Y, a.Z))
	end
end

local function stepWave(now: number)
	if not wave then
		return
	end
	local t = (now - wave.began) / 0.38
	if t >= 1 then
		wave.part.Shape = Enum.PartType.Block
		giveBack(wave.part)
		wave = nil
		return
	end
	local out = 1 - (1 - t) ^ 3
	wave.part.Size = Vector3.one * math.max(1, wave.size * out)
	wave.part.Transparency = 0.35 + 0.65 * t
end

-- hands the price tags to the nearest of this player's pieces, a few times a second
local function label(now: number)
	if now - sorted < 0.2 then
		return
	end
	sorted = now
	local pile = piles[Players.LocalPlayer.UserId]
	if not pile then
		return
	end
	PriceTag.setScale(if phone() then D.PhoneScale else 1)
	local view = Workspace.CurrentCamera.CFrame
	local eye = view.Position
	local near = {}
	local close = if phone() then PHONE_CLOSE else 0
	for _, piece in pile do
		local far = (piece.at - eye).Magnitude
		if piece.touched and far > close and far < D.LabelRange then
			table.insert(near, { piece = piece, far = if piece.core then 0 else far, first = if piece.core then 0 elseif piece.count > 1 then 1 else 2 })
		elseif piece.tag then
			PriceTag.free(piece.tag)
			piece.tag = nil
		end
	end
	table.sort(near, function(a, b)
		if a.first ~= b.first then
			return a.first < b.first
		end
		return a.far < b.far
	end)
	local most = if firstRound then D.FirstLabels elseif phone() then D.PhoneLabels else D.Labels
	-- on the first break one part speaks for them all, so they read as worth something
	local all: any = nil
	if firstRound then
		all = { voxels = 0, value = 0, count = 0 }
		for _, piece in pile do
			if not piece.core then
				all.voxels += piece.voxels
				all.value += piece.value
				all.count += piece.count
			end
		end
	end
	local chosen, speaker = {}, false
	for _, one in near do
		local piece = one.piece
		local clear = #chosen < most
		for _, other in chosen do
			if not clear then
				break
			end
			clear = ((other.piece.at - piece.at) * Vector3.new(1, 0, 1)).Magnitude >= D.TagRoom * 0.8
		end
		-- Cores come first in the list: nothing ordinary may cover the tag of one
		if clear and not piece.core then
			for _, other in chosen do
				if not other.piece.core then
					break
				elseif PriceTag.touches(view, piece, piece.at, other.piece, other.piece.at) then
					clear = false
					break
				end
			end
		end
		if all and not piece.core then
			clear = clear and not speaker
			speaker = speaker or clear
		end
		if clear then
			table.insert(chosen, one)
		elseif piece.tag then -- first, so the others find a spare
			PriceTag.free(piece.tag)
			piece.tag = nil
		end
	end
	-- the nearest few wear the whole card, as long as no two of those lie over each other on screen
	local cards, whole = if firstRound then 1 elseif phone() then D.PhoneCards else D.Cards, {}
	for _, one in chosen do
		local piece = one.piece
		if not piece.tag then
			piece.tag = PriceTag.take(home(), piece.part, piece)
		end
		local full = #whole < cards
		for _, other in whole do
			if not full then
				break
			end
			full = not PriceTag.touches(view, piece, piece.at, other, other.at)
		end
		if full then
			table.insert(whole, piece)
		end
		PriceTag.detail(piece.tag :: PriceTag.Tag, full)
		if all and not piece.core then
			PriceTag.set(piece.tag :: PriceTag.Tag,
				{ voxels = all.voxels, value = all.value, count = all.count, size = piece.size, rarity = piece.rarity })
		end
	end
end

local thinned = false

-- how see-through a loose part is, by how near the fight camera it is
local function thin(part: BasePart, eye: Vector3): number
	local far = (part.Position - eye).Magnitude - part.Size.Magnitude / 2
	local amount = math.round(math.clamp((WHOLE - far) / (WHOLE - GONE), 0, 1) * 10) / 10
	if part.LocalTransparencyModifier ~= amount then
		part.LocalTransparencyModifier = amount
	end
	return amount
end

-- keeps loose parts and their price tags from covering the fight camera's view
local function clearView()
	-- not in the shot of the drops themselves (client/FinalSmash)
	local active = CombatCam.active() and CombatCam.playing() ~= "final"
	if not active and not thinned then
		return
	end
	thinned = active
	local eye = if active then Workspace.CurrentCamera.CFrame.Position else Vector3.new(0, 1e5, 0)
	for _, pile in piles do
		for _, piece in pile do
			piece.thin = thin(piece.part, eye)
			if piece.tag then
				piece.tag.gui.Enabled = (piece.part.Position - eye).Magnitude > TAG_NEAR
			end
		end
	end
	for _, pull in pulls do
		pull.thin = thin(pull.part, eye)
	end
	for _, crumb in crumbs do
		thin(crumb.part, eye)
	end
end

-- counted apart inside "voxels", to see which of them costs
local labels = FrameCost.wrap("voxels.labels", label)
local glow = FrameCost.wrap("voxels.glow", function()
	PileGlow.update(piles[Players.LocalPlayer.UserId], pulls, Workspace.CurrentCamera.CFrame.Position, os.clock())
end)

function Voxels.update(dt: number)
	local now = os.clock()
	-- slow motion (client/FinalSmash): everything in the air started that much later
	local rate = SlowMo.rate()
	if rate < 1 then
		local lag = dt * (1 - rate)
		for _, piece in moving do
			piece.began = math.min(now, piece.began + lag)
		end
		for _, pull in pulls do
			pull.began = math.min(now, pull.began + lag)
		end
		if wave then
			wave.began = math.min(now, wave.began + lag)
		end
	end
	for i = #moving, 1, -1 do
		local piece = moving[i]
		if piece.id == -1 or not stepPiece(piece, now) then
			piece.sleeping = true
			moving[i] = moving[#moving]
			moving[#moving] = nil
		end
	end
	stepPulls(now)
	stepCrumbs(dt * rate)
	stepWave(now)
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(frames)
	end
	labels(now)
	clearView()
	glow()
end

-- what is in use, for the tests and the Studio check
function Voxels.stats(): { [string]: number }
	local lying, tags = 0, 0
	for _, pile in piles do
		for _, piece in pile do
			lying += 1
			tags += if piece.tag then 1 else 0
		end
	end
	return { pieces = lying, tags = tags, moving = #moving, pulls = #pulls, crumbs = #crumbs, ribbons = ribbons, embers = embers, spare = #spareParts, outlines = PileGlow.stats().cages }
end

function Voxels.init()
	home()
	RunService.RenderStepped:Connect(FrameCost.wrap("voxels", Voxels.update))
end

return Voxels
