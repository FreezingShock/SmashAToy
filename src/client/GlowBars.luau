-- Draws voxel outlines: takes a shell's bars (shared/VoxelShell) and shows the ones on the silhouette as
-- neon blocks, in a gradient that moves in steps. Highlighter and PileGlow say what and where.
--
-- All of it is plain neon Parts from one pool, which Roblox draws together, and nothing is touched
-- unless it changed: a block is only recolored when it reaches the next shade.
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local VoxelShell = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("VoxelShell"))

local Settings = require(script.Parent.Settings)
local Anim = require(script.Parent.Anim)

local FAR = CFrame.new(0, 3000, 0)
local SHADES = 32 -- steps in one run of the colors
local SHINE = { 0, 0.2, 0.42 } -- how far toward white the wave of light takes a block
local HALO = 2.6 -- the soft outer block, times the inner one
-- each direction a little thinner, so faces never share a plane and flicker where bars cross
local THIN = { 1, 0.93, 0.86 }

local GlowBars = {}

export type Drawn = { bar: VoxelShell.Bar, part: Part?, halo: Part?, shade: number }
export type Cage = { bars: { Drawn }, low: Vector3, high: Vector3, wide: number, scale: number, frame: CFrame?, eye: Vector3, reveal: number }

local spare: { Part } = {}
local parked = 0 -- how many of the spare ones are already out of sight
local folder: Folder? = nil
local made, used = 0, 0
local parts: { BasePart } = {}
local frames: { CFrame } = {}

function GlowBars.phone(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- blocks on screen at once, for everything together
function GlowBars.most(): number
	return if GlowBars.phone() then 340 else 1300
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

function GlowBars.cage(shell: VoxelShell.Shell): Cage
	local bars = table.create(#shell.bars)
	for i, bar in shell.bars do
		bars[i] = { bar = bar, part = nil, halo = nil, shade = -1 }
	end
	return { bars = bars, low = shell.low, high = shell.high, wide = 0, scale = 1, frame = nil, eye = Vector3.zero, reveal = -1 }
end

local function hide(drawn: Drawn)
	if drawn.part then
		GlowBars.give(drawn.part)
		drawn.part, drawn.shade = nil, -1
	end
	if drawn.halo then
		GlowBars.give(drawn.halo)
		drawn.halo = nil
	end
end

function GlowBars.clear(cage: Cage)
	for _, drawn in cage.bars do
		hide(drawn)
	end
	cage.frame = nil
end

local function put(drawn: Drawn, part: Part, frame: CFrame, wide: number, resize: boolean, core: number, scale: number)
	local bar = drawn.bar
	local thick = wide * THIN[bar.axis]
	if resize then
		local long = bar.length * scale + (if bar.first then core * 0.5 else 0) + (if bar.last then core * 0.5 else 0)
		part.Size = if bar.axis == 1 then Vector3.new(long, thick, thick)
			elseif bar.axis == 2 then Vector3.new(thick, long, thick)
			else Vector3.new(thick, thick, long)
	end
	local slide = ((if bar.last then core else 0) - (if bar.first then core else 0)) * 0.25
	local along = if bar.axis == 1 then Vector3.xAxis elseif bar.axis == 2 then Vector3.yAxis else Vector3.zAxis
	GlowBars.move(part, frame * CFrame.new(bar.middle * scale + along * slide + bar.out * (core * 0.3)))
end

-- Shows the cage at `frame` as seen from `eye` (world). `reveal` from 0 to 1 sweeps it in from the
-- bottom, `strength` sets how thick it is, `recolor` is true on the ticks when colors may change, and
-- `scale` shrinks or grows the whole cage, `plain` is as in shade.
function GlowBars.draw(cage: Cage, frame: CFrame, eye: Vector3, reveal: number, strength: number, colors: { Color3 }, speed: number, now: number, recolor: boolean, halo: boolean, scale: number?, plain: boolean?)
	local size = scale or 1
	local seen = frame:PointToObjectSpace(eye) / size
	local far = (seen - (cage.low + cage.high) / 2).Magnitude * size
	-- about as thick on screen from any distance, but never coarser than the thing itself
	local across = cage.high - cage.low
	local wide = math.clamp(far * 0.0085, 0.05, math.max(0.06, math.max(across.X, across.Y, across.Z) * size * 0.07)) * (0.55 + 0.45 * strength)
	local resize = cage.wide == 0 or cage.scale ~= size or wide > cage.wide * 1.2 or wide < cage.wide * 0.83
	if resize then
		cage.wide, cage.scale = wide, size
	end
	wide = cage.wide
	local moved = resize or cage.frame ~= frame
	if not moved and not recolor and cage.reveal == reveal and (seen - cage.eye).Magnitude < 0.05 then
		return
	end
	cage.frame, cage.eye, cage.reveal = frame, seen, reveal
	local limit = GlowBars.most()
	for _, drawn in cage.bars do
		local bar = drawn.bar
		if bar.place > reveal or not VoxelShell.lit(bar, seen) then
			if drawn.part then
				hide(drawn)
			end
			continue
		end
		local new = drawn.part == nil
		if new then
			if used >= limit then
				continue
			end
			drawn.part = GlowBars.take(0)
			if halo then
				drawn.halo = GlowBars.take(0.8)
			end
		end
		local part = drawn.part :: Part
		if new or moved then
			put(drawn, part, frame, wide, new or resize, wide, size)
			if drawn.halo then
				put(drawn, drawn.halo, frame, wide * HALO, new or resize, wide, size)
			end
		end
		if new or recolor then
			local shade, color = GlowBars.shade(colors, bar.place, speed, now, plain)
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

return GlowBars
