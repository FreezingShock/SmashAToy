-- Draws voxel outlines: takes the lines shared/Outline found and shows them as neon blocks that ride on the
-- parts they belong to, in a gradient that moves in steps. Highlighter and PileGlow say what and where.
--
-- All of it is plain neon Parts from one pool, which Roblox draws together, and nothing is touched
-- unless it changed: a block is only recolored when it reaches the next shade.
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Outline = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Outline"))

local Settings = require(script.Parent.Settings)
local Anim = require(script.Parent.Anim)

local FAR = CFrame.new(0, 3000, 0)
local SHADES = 32 -- steps in one run of the colors
local SHINE = { 0, 0.1, 0.22 } -- how far toward white the wave of light takes a block
local HALO = 2.2 -- the soft outer block, times the inner one
-- each direction a little thinner, so faces never share a plane and flicker where bars cross
local THIN = { 1, 0.93, 0.86 }

local GlowBars = {}

export type Drawn = {
	from: number, to: number, -- which stretch of the edge it is
	middle: Vector3, out: Vector3, along: Vector3, turn: CFrame, -- in the part's own space
	long: number, first: boolean, last: boolean, -- the ends of an edge reach round the corner
	thin: number,
	place: number, -- 0 at the bottom of the model to 1 at the top, leaning a little sideways
	part: Part?, halo: Part?, shade: number,
}
type Line = { item: Outline.Item, drawn: { [number]: Drawn }, size: Vector3, frame: CFrame? }
export type Cage = {
	items: { Outline.Item },
	live: { [any]: Line }, -- the parts that have a line on them now
	low: Vector3, high: Vector3, -- the box round it all, in the world
	wide: number, reveal: number, traced: boolean,
	count: number, halo: boolean, -- how many blocks it has, and whether there is room for soft ones round them
	shared: boolean, -- it takes its turn in `allot`; the outline of a loose part does not, PileGlow limits those
	fits: boolean, -- whether there is room for it: an outline is shown whole or not at all
	share: number, -- how much of the pool may be in use before this one gives way to more important ones
	floor: number?, -- the height of the floor it stands on, if it does
}

local spare: { Part } = {}
local parked = 0 -- how many of the spare ones are already out of sight
local folder: Folder? = nil
local made, used = 0, 0
local caged = 0 -- how many of those in use belong to shared cages
local parts: { BasePart } = {}
local frames: { CFrame } = {}

function GlowBars.phone(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- blocks on screen at once, for everything together
function GlowBars.most(): number
	return if GlowBars.phone() then 340 else 1800
end

function GlowBars.used(): number
	return used
end

-- true when nothing should pulse or race
function GlowBars.still(): boolean
	return Settings.on("calm") or Anim.reduced()
end

function GlowBars.take(clear: number): Part
	used += 1
	local part = table.remove(spare)
	parked = math.min(parked, #spare)
	if not part then
		if not folder or not folder.Parent then
			local home = Instance.new("Folder")
			home.Name = "VoxelGlow"
			home.Parent = Workspace
			folder = home
		end
		local new = Instance.new("Part")
		new.Name = "Glow"
		new.Anchored, new.CanCollide, new.CanTouch, new.CanQuery, new.CastShadow = true, false, false, false, false
		new.TopSurface, new.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		new.Material = Enum.Material.Neon
		new.CFrame = FAR
		new.Parent = folder
		made += 1
		part = new
	end
	local ready = part :: Part
	if ready.Transparency ~= clear then
		ready.Transparency = clear
	end
	return ready
end

function GlowBars.give(part: Part)
	used -= 1
	part.LocalTransparencyModifier = 0
	table.insert(spare, part)
end

function GlowBars.move(part: BasePart, frame: CFrame)
	table.insert(parts, part)
	table.insert(frames, frame)
end

-- once a frame, after everything has been drawn
function GlowBars.flush()
	for i = parked + 1, #spare do
		GlowBars.move(spare[i], FAR)
	end
	parked = #spare
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(frames)
	end
end

function GlowBars.stats(): { [string]: number }
	return { used = used, made = made, spare = #spare }
end

-- colors ------------------------------------------------------------------------------------

local ramps: { [any]: { { Color3 } } } = setmetatable({}, { __mode = "k" }) :: any

-- the colors round and back to the first, in steps, at each strength of the light that runs over them
local function rampOf(colors: { Color3 }): { { Color3 } }
	local known = ramps[colors]
	if known then
		return known
	end
	local out = {}
	for level, white in SHINE do
		local ramp = table.create(SHADES)
		for i = 0, SHADES - 1 do
			local place = i / SHADES * #colors
			local a = math.floor(place)
			ramp[i + 1] = colors[a + 1]:Lerp(colors[(a + 1) % #colors + 1], place - a):Lerp(Color3.new(1, 1, 1), white)
		end
		out[level] = ramp
	end
	ramps[colors] = out
	return out
end

-- The color at `place` along the gradient (0 to 1) right now. `speed` is runs of the colors a second.
-- The number changes only when the color does. `plain` leaves out the light that runs over them.
function GlowBars.shade(colors: { Color3 }, place: number, speed: number, now: number, plain: boolean?): (number, Color3)
	local still = GlowBars.still()
	local i = math.floor((place * 0.8 - now * (if still then math.min(speed, 0.06) else speed)) * SHADES) % SHADES
	local level = 1
	if not still and not plain then
		local off = math.abs(place - (now * 0.6) % 1.7)
		level = if off < 0.07 then 3 elseif off < 0.16 then 2 else 1
	end
	return i + level * 100, rampOf(colors)[level][i + 1]
end

-- cages ---------------------------------------------------------------------------------------

function GlowBars.cage(shared: boolean?): Cage
	return { items = {}, live = {}, low = Vector3.zero, high = Vector3.zero, wide = 0, reveal = -1, traced = false, count = 0, shared = shared == true, halo = not shared, fits = not shared, share = 1 }
end

-- the parts it is drawn round. What was there before keeps its place.
function GlowBars.fit(cage: Cage, solids: { Outline.Solid })
	local known = {}
	for _, item in cage.items do
		known[item.solid] = item
	end
	local items = table.create(#solids)
	for i, solid in solids do
		items[i] = known[solid] or Outline.item(solid)
	end
	cage.items = items
end

local function hide(cage: Cage, drawn: Drawn)
	local one = if cage.shared then 1 else 0
	if drawn.part then
		GlowBars.give(drawn.part)
		caged -= one
		drawn.part, drawn.shade = nil, -1
	end
	if drawn.halo then
		GlowBars.give(drawn.halo)
		caged -= one
		drawn.halo = nil
	end
end

local function drop(cage: Cage, line: Line)
	for _, drawn in line.drawn do
		hide(cage, drawn)
	end
end

-- hands the blocks back but keeps the trace, for a cage that is only out of room for now
function GlowBars.hide(cage: Cage)
	for _, line in cage.live do
		drop(cage, line)
	end
end

function GlowBars.clear(cage: Cage)
	GlowBars.hide(cage)
	cage.live, cage.traced, cage.count = {}, false, 0
end

-- takes in a new trace; blocks that are still where they were are left alone
function GlowBars.follow(cage: Cage, traced: Outline.Traced)
	local low, across = traced.low, traced.high - traced.low
	cage.low, cage.high, cage.traced = low, traced.high, true
	local live: { [any]: Line } = {}
	for _, stroke in traced.strokes do
		local item = stroke.item
		local line = live[item]
		if not line then
			line = { item = item, drawn = {}, size = item.size, frame = nil }
			live[item] = line
		end
		local key = stroke.edge * 64 + stroke.block
		local old = cage.live[item]
		local drawn = old and old.size == item.size and old.drawn[key]
		if drawn and drawn.from == stroke.from and drawn.to == stroke.to then
			old.drawn[key] = nil
		else
			local a, b, out = Outline.edge(item, stroke.edge)
			local along = (b - a).Unit
			local side = (out - along * out:Dot(along)).Unit
			-- square to one of the two sides, so a block never leans on a flat face
			local turn = CFrame.fromMatrix(Vector3.zero, along, side) * CFrame.Angles(math.acos(math.clamp(1 / out.Magnitude, -1, 1)), 0, 0)
			local middle = a:Lerp(b, (stroke.from + stroke.to) / 2)
			local p = item.solid.CFrame * middle - low
			local place = 0.8 * p.Y / math.max(across.Y, 0.01) + 0.2 * (p.X + p.Z) / math.max(across.X + across.Z, 0.01)
			drawn = {
				from = stroke.from, to = stroke.to, middle = middle, out = out, along = along, turn = turn,
				long = (b - a).Magnitude * (stroke.to - stroke.from),
				first = stroke.from <= 0, last = stroke.to >= 1, thin = THIN[stroke.edge % 3 + 1],
				place = math.clamp(place, 0, 1), part = nil, halo = nil, shade = -1,
			}
		end
		line.drawn[key] = drawn :: Drawn
	end
	for _, line in cage.live do
		drop(cage, line)
	end
	cage.live = live
	cage.count = #traced.strokes
end

-- Shares out the pool, the most important first. Lines come before soft blocks, and a cage with something on it
-- keeps it a little longer than another would get it, so nothing comes and goes.
function GlowBars.allot(cages: { Cage })
	local most = GlowBars.most()
	local total = used - caged -- what the loose parts have
	for _, cage in cages do
		cage.fits = cage.traced and total + cage.count <= most * cage.share * (if cage.fits then 1 else 0.92)
		total += if cage.fits then cage.count else 0
	end
	for _, cage in cages do
		cage.halo = cage.fits and total + cage.count <= most * (if cage.halo then 0.85 else 0.75)
		total += if cage.halo then cage.count else 0
	end
end

local function put(cage: Cage, drawn: Drawn, part: Part, frame: CFrame, wide: number, core: number, resize: boolean)
	local head, tail = if drawn.first then core * 0.8 else 0, if drawn.last then core * 0.8 else 0
	if resize then
		part.Size = Vector3.new(drawn.long + head + tail, wide * drawn.thin, wide * drawn.thin)
	end
	-- a tenth of it lies over the edge and the rest outside, so there is never air between the two
	local at = frame * (drawn.middle + drawn.along * ((tail - head) / 2) + drawn.out * (core * 0.4))
	-- a line along the floor would sink into it
	local up = cage.floor and cage.floor + core * 0.45 - at.Y or 0
	if up > 0 then
		at += Vector3.new(0, up, 0)
	end
	GlowBars.move(part, frame.Rotation * drawn.turn + at)
end

-- Shows the cage as last traced, on where its parts are now. `reveal` from 0 to 1 sweeps it in from the
-- bottom, `strength` sets how thick it is, `recolor` is true on the ticks when colors may change. `halo`
-- adds a soft outer block, `plain` is as in shade.
function GlowBars.draw(cage: Cage, eye: Vector3, reveal: number, strength: number, colors: { Color3 }, speed: number, now: number, recolor: boolean, halo: boolean, plain: boolean?)
	local far = ((cage.low + cage.high) / 2 - eye).Magnitude
	-- about as thick on screen from any distance, but never coarser than the thing itself
	local across = cage.high - cage.low
	local wide = math.clamp(far * 0.0075, 0.04, math.max(0.05, math.max(across.X, across.Y, across.Z) * 0.045)) * (0.55 + 0.45 * strength)
	local resize = cage.wide == 0 or wide > cage.wide * 1.2 or wide < cage.wide * 0.83
	if resize then
		cage.wide = wide
	end
	wide = cage.wide
	local swept = cage.reveal ~= reveal
	cage.reveal = reveal
	local limit, one = GlowBars.most(), if cage.shared then 1 else 0
	halo = halo and cage.halo
	if not cage.fits then
		for _, line in cage.live do
			drop(cage, line)
		end
		return
	end
	for key, line in cage.live do
		local solid: any = line.item.solid
		if typeof(solid) == "Instance" and not solid.Parent then
			drop(cage, line) -- it broke off since the last trace
			cage.live[key] = nil
			continue
		end
		local frame = solid.CFrame
		local moved = resize or line.frame ~= frame
		line.frame = frame
		for _, drawn in line.drawn do
			if drawn.place > reveal then
				if swept and drawn.part then
					hide(cage, drawn)
				end
				continue
			end
			local new = drawn.part == nil
			if new then
				if used >= limit then
					continue
				end
				drawn.part = GlowBars.take(0)
				caged += one
			end
			local part = drawn.part :: Part
			if halo and not drawn.halo and used < limit then
				local soft = GlowBars.take(0.84)
				caged += one
				soft.Color = part.Color
				drawn.halo = soft
				put(cage, drawn, soft, frame, wide * HALO, wide, true)
			elseif not halo and drawn.halo then
				GlowBars.give(drawn.halo)
				caged -= one
				drawn.halo = nil
			end
			if new or moved then
				put(cage, drawn, part, frame, wide, wide, new or resize)
				if drawn.halo then
					put(cage, drawn, drawn.halo, frame, wide * HALO, wide, new or resize)
				end
			end
			if new or recolor then
				local shade, color = GlowBars.shade(colors, drawn.place, speed, now, plain)
				if shade ~= drawn.shade then
					drawn.shade = shade
					part.Color = color
					if drawn.halo then
						drawn.halo.Color = color
					end
				end
			end
		end
	end
end

return GlowBars
