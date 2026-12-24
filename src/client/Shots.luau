-- Plays what weapons shoot, throw and drop (shared/Shots) with real parts, for anyone's attack.
--   Shots.launch("rocket", muzzle, target, seconds, toy)   returns a function that ends it early
--   Shots.effect("rocket")   the same, as a `launch` function for client/Attacks
-- Looks only: the server decides what breaks and when.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local Config = require(Shared:WaitForChild("Config"))
local Folder = Shared:WaitForChild("Shots")
local Kit = require(Folder:WaitForChild("Kit"))
local WeaponGlow = require(Shared:WaitForChild("WeaponGlow"))
local List = require(Folder:WaitForChild("List"))

local CombatCam = require(script.Parent.CombatCam)
local Fx = require(script.Parent.Fx)
local Particles = require(script.Parent.Particles)
local React = require(script.Parent.React)
local Settings = require(script.Parent.Settings)

local Shots = {}

local C = Config.Shots
local FREE = Vector3.new(3, 0, 3) -- how much room a shot with no toy takes up where it lands

type Piece = { part: Part, look: string, seen: number, sheet: Sheet? }
type Sheet = { part: Part, beam: Beam, from: Attachment, to: Attachment, long: number, wide: number, clear: number, color: Color3? }
type Playing = {
	shot: any, module: any, began: number, length: number, cues: { any }, next: number,
	pieces: { [string]: Piece }, handles: { any }, mark: number, own: boolean,
	hand: (() -> CFrame?)?,
}

local playing: { Playing } = {}
local spare: { Part } = {}
local sheets: { Sheet } = {} -- pictures kept for the next shot
local loop: RBXScriptConnection? = nil

local function takePart(): Part
	local part = table.remove(spare)
	if part then
		return part
	end
	part = Instance.new("Part")
	part.Name = "Shot"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return part
end

local function giveBack(part: Part)
	part.Parent = nil
	if #spare < C.Spare then
		table.insert(spare, part)
	else
		part:Destroy()
	end
end

-- A picture is a Beam between two points of a part nobody sees: the one thing in Roblox that adds light
-- and can be put, turned and faded every frame.
local function takeSheet(): Sheet
	local kept = table.remove(sheets)
	if kept then
		return kept
	end
	local part = Instance.new("Part")
	part.Name = "Shot"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Transparency, part.Size = 1, Vector3.one * 0.1
	local from, to, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	from.Parent, to.Parent = part, part
	beam.Attachment0, beam.Attachment1 = from, to
	beam.Segments, beam.CurveSize0, beam.CurveSize1 = 1, 0, 0
	beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Enum.TextureMode.Stretch, 1, 0
	beam.LightInfluence = 0
	beam.Parent = part
	return { part = part, beam = beam, from = from, to = to, long = -1, wide = -1, clear = -1 }
end

local function dropSheet(sheet: Sheet)
	sheet.part.Parent = nil
	if #sheets < C.Sheets then
		table.insert(sheets, sheet)
	else
		sheet.part:Destroy()
	end
end

-- A Beam that does not face the camera stands in its attachments' X and Y (measured in Studio); FLAT lays it in X and Z.
local ALONG = CFrame.Angles(0, -math.pi / 2, 0) -- a streak runs down Z, a beam down X
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- a beam that does not face the camera is wide along its attachments' Y
local function drawSheet(piece: Piece, look: string, cframe: CFrame, size: Vector3, color: Color3, clear: number)
	local info = Kit.Sheets[look]
	local sheet = piece.sheet :: Sheet
	local beam = sheet.beam
	if piece.look ~= look then
		piece.look = look
		beam.Texture = Particles.picture(info.sprite)
		beam.LightEmission = info.shine
		beam.FaceCamera = info.way ~= "flat"
		beam.ZOffset = 0
	end
	local long, wide = size.X, size.Z
	if info.way == "face" then
		wide = size.Y
		local lens = Workspace.CurrentCamera
		sheet.part.CFrame = CFrame.new(cframe.Position) * (if lens then lens.CFrame.Rotation else CFrame.identity)
	elseif info.way == "along" then
		long, wide = size.Z, size.X
		sheet.part.CFrame = cframe * ALONG
	else
		sheet.part.CFrame = cframe * FLAT
	end
	if long ~= sheet.long then
		sheet.long = long
		sheet.from.Position, sheet.to.Position = Vector3.new(-long / 2, 0, 0), Vector3.new(long / 2, 0, 0)
	end
	if wide ~= sheet.wide then
		sheet.wide = wide
		beam.Width0, beam.Width1 = wide, wide
		if info.over then
			beam.ZOffset = wide * 0.5
		end
	end
	if color ~= sheet.color then
		sheet.color = color
		beam.Color = ColorSequence.new(color)
	end
	if math.abs(clear - sheet.clear) > 0.008 then
		sheet.clear = clear
		beam.Transparency = NumberSequence.new(clear)
	end
end

local function dropPiece(piece: Piece)
	if piece.sheet then
		dropSheet(piece.sheet)
	else
		giveBack(piece.part)
	end
end

local function dress(piece: Piece, look: string)
	piece.look = look
	local info = Kit.Looks[look]
	piece.part.Material = (Enum.Material :: any)[info[1]]
	piece.part.Shape = (Enum.PartType :: any)[info[2]]
end

-- a light that flares and dies away; skipped when flashing is reduced
local function flare(cue: any, calm: boolean)
	if calm then
		return
	end
	local holder = takePart()
	holder.Transparency, holder.Size, holder.CFrame = 1, Vector3.one * 0.1, CFrame.new(cue.position)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = cue.color, cue.range, cue.bright, false
	light.Parent = holder
	holder.Parent = Workspace
	task.spawn(function()
		local began = os.clock()
		while os.clock() - began < cue.life do
			light.Brightness = cue.bright * (1 - (os.clock() - began) / cue.life)
			task.wait()
		end
		light:Destroy()
		giveBack(holder)
	end)
end

-- the nuke keeps its white sparks (Shots/nuke)
local function glint(shot: any): Color3?
	return if shot.pale then nil else WeaponGlow.glint(shot.tier or 0)
end

local function fire(play: Playing, cue: any)
	if cue.kind == "effect" then
		Particles.play(cue.name, cue.position, { color = cue.color, accent = cue.accent, white = glint(play.shot), scale = cue.scale, amount = cue.amount })
	elseif cue.kind == "follow" then
		local piece = play.pieces[cue.id]
		if piece then
			local handle = Particles.attach(cue.name, piece.part, { scale = cue.scale, color = cue.color, accent = cue.accent, white = glint(play.shot) })
			table.insert(play.handles, { handle = handle, ends = cue.at + cue.life })
		end
	elseif cue.kind == "light" then
		flare(cue, play.shot.calm)
	elseif cue.kind == "sound" and play.own then
		Fx.play(cue.name, cue.pitch, cue.step)
	elseif cue.kind == "shake" and play.own then
		Fx.shake(cue.amount)
	end
end

local function finish(play: Playing)
	for _, entry in play.handles do
		entry.handle:stop()
	end
	for _, piece in play.pieces do
		dropPiece(piece)
	end
	table.clear(play.handles)
	table.clear(play.pieces)
end

local function advance(play: Playing, t: number)
	play.mark += 1
	local hand = play.hand and play.module.follows and play.module.follows(play.shot, t) and play.hand()
	if hand then
		play.shot.from = hand.Position
	end
	play.module.frame(play.shot, t, function(id: string, look: string, cframe: CFrame, size: Vector3, color: Color3, clear: number?)
		local piece = play.pieces[id]
		if not piece then
			local sheet = if Kit.Sheets[look] then takeSheet() else nil
			piece = { part = if sheet then sheet.part else takePart(), look = "", seen = 0, sheet = sheet }
			play.pieces[id] = piece
		end
		local part = piece.part
		if piece.sheet then
			drawSheet(piece, look, cframe, size, color, clear or 0)
		else
			if piece.look ~= look then
				dress(piece, look)
			end
			part.Size, part.CFrame, part.Color, part.Transparency = size, cframe, color, clear or 0
		end
		if piece.seen ~= play.mark - 1 or not part.Parent then
			part.Parent = Workspace
		end
		piece.seen = play.mark
	end)
	-- particles that follow a piece go before the piece does
	for i = #play.handles, 1, -1 do
		if t >= play.handles[i].ends then
			play.handles[i].handle:stop()
			table.remove(play.handles, i)
		end
	end
	for id, piece in play.pieces do
		if piece.seen ~= play.mark then
			play.pieces[id] = nil
			dropPiece(piece)
		end
	end
	while play.next <= #play.cues and play.cues[play.next].at <= t do
		fire(play, play.cues[play.next])
		play.next += 1
	end
end

local function update()
	for i = #playing, 1, -1 do
		local play = playing[i]
		local t = os.clock() - play.began
		if t >= play.length then
			table.remove(playing, i)
			finish(play)
		else
			advance(play, t)
		end
	end
	if #playing == 0 and loop then
		loop:Disconnect()
		loop = nil
	end
end

-- the toy's box and some of its blocks that face the shooter, nearest the hit first
local function survey(toy: Model?, from: Vector3, to: Vector3): (Vector3, Vector3, number, { any })
	local found = {}
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	local body = toy and (toy:FindFirstChild("Body") or toy)
	for _, part in if body then body:GetDescendants() else {} do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local half = part.Size / 2
			local at = part.Position
			local reach = Vector3.new(half.X, half.Y, half.Z)
			-- toys stand square to the world, so a quarter turn is the most a block has
			if math.abs(part.CFrame.RightVector.X) < 0.5 then
				reach = Vector3.new(half.Z, half.Y, half.X)
			end
			low, high = low:Min(at - reach), high:Max(at + reach)
			-- the point of the block's skin that is nearest the shooter
			local skin = Vector3.new(
				math.clamp(from.X, at.X - reach.X, at.X + reach.X),
				math.clamp(to.Y, at.Y - reach.Y, at.Y + reach.Y),
				math.clamp(from.Z, at.Z - reach.Z, at.Z + reach.Z)
			)
			-- long blocks would all give the same corner, so slide along them
			local slide = Kit.rand(#found, 3)
			skin = Vector3.new(Kit.mix(at.X - reach.X, at.X + reach.X, slide), skin.Y, skin.Z)
			table.insert(found, { at = skin, color = part.Color, far = (skin - to).Magnitude })
		end
	end
	if #found == 0 then
		return to, Vector3.one * 3, to.Y - 3, {}
	end
	table.sort(found, function(a, b)
		return a.far < b.far
	end)
	-- a sample that thins out with distance
	local bits = {}
	local n = math.min(C.Bits, #found)
	for i = 1, n do
		bits[i] = found[math.max(i, math.floor((i / n) ^ 1.5 * #found * 0.7))]
	end
	return (low + high) / 2, (high - low) / 2, low.Y, bits
end

-- a shot with no toy lands on whatever was clicked; this finds the floor under that
local function ground(from: Vector3, to: Vector3): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local bodies = {}
	for _, someone in Players:GetPlayers() do
		table.insert(bodies, someone.Character)
	end
	params.FilterDescendantsInstances = bodies
	local back = from - to
	local start = to + (if back.Magnitude > 0.5 then back.Unit * 0.5 else Vector3.zero) + Vector3.yAxis * 0.5
	local hit = Workspace:Raycast(start, Vector3.yAxis * -80, params)
	return if hit then hit.Position.Y else to.Y
end

local function detailFor(own: boolean?): number
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	return (if phone then C.PhoneDetail else 1) * (if own == false then C.OthersDetail else 1)
end

local function begin(module: any, shot: any, own: boolean, hand: (() -> CFrame?)?): () -> ()
	-- a crowded room shows the newest shots
	if #playing >= C.Most then
		finish(table.remove(playing, 1) :: Playing)
	end
	local cues = module.cues(shot)
	table.sort(cues, function(a, b)
		return a.at < b.at
	end)
	local play: Playing = {
		shot = shot, module = module, began = os.clock(), length = module.length(shot), cues = cues, next = 1,
		pieces = {}, handles = {}, mark = 0, own = own, hand = hand,
	}
	table.insert(playing, play)
	if not loop then
		loop = RunService.RenderStepped:Connect(FrameCost.wrap("shots", update))
	end
	return function()
		local i = table.find(playing, play)
		if i then
			table.remove(playing, i)
			finish(play)
		end
	end
end

-- `own` is false for someone else's shot: no sound or shake. `hand` says where the muzzle is now.
-- `free` is a shot with no toy to hit, `tier` the weapon's stage
function Shots.launch(id: string, from: Vector3, to: Vector3, delay: number, toy: Model?, own: boolean?, calm: boolean?, hand: (() -> CFrame?)?, free: boolean?, tier: number?): () -> ()
	local module = List[id]
	assert(module, "no shot for the tool " .. tostring(id))
	local center, half, floor, bits
	if free then
		center, half, floor, bits = to, FREE, ground(from, to), {}
	else
		center, half, floor, bits = survey(toy, from, to)
	end
	local shot = {
		from = from, to = to, delay = delay, center = center, half = half, floor = floor, bits = bits,
		seed = math.random(1, 1000), detail = detailFor(own), calm = calm or Settings.on("calm"), free = free == true, tier = tier or 0,
	}
	if own ~= false and not free then
		CombatCam.shot(id, shot, module.at)
	end
	return begin(module, shot, own ~= false, hand)
end

-- Something small that is drawn like a shot but is not a tool's: `name` is a module in Shared/Shots.
-- `fields` needs from, to and tier; anything else of a Shot may be in it too.
function Shots.extra(name: string, fields: any, own: boolean?): () -> ()
	local shot = table.clone(fields)
	shot.delay, shot.center, shot.half = shot.delay or 0, shot.center or shot.to, shot.half or FREE
	shot.floor, shot.bits, shot.seed = shot.floor or shot.to.Y - 3, {}, math.random(1, 1000)
	shot.detail, shot.calm = detailFor(own), shot.calm or Settings.on("calm")
	return begin(require(Folder:WaitForChild(name)) :: any, shot, own ~= false)
end

function Shots.effect(id: string): (any) -> ()
	return function(ctx: any)
		local muzzle = ctx.point("muzzle")
		if muzzle then
			-- not kept with the weapon: a rocket flies on when its launcher is put away
			local toy = if ctx.free then nil else React.near(ctx.target, 50) :: Model?
			Shots.launch(id, muzzle.Position, ctx.target, ctx.delay, toy, ctx.own, ctx.calm, function()
				return if ctx.tool and ctx.tool.Parent == ctx.character then ctx.point("muzzle") else nil
			end, ctx.free, ctx.tier or (ctx.tool and ctx.tool:GetAttribute("Tier")))
		end
	end
end

return Shots
