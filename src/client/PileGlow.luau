-- The highlight on loose parts, from the crack in the toy to the bag, in the rarity of the toy they came
-- from; red when the bag is full and gold on Cores. There can be hundreds, so each has one glowing block,
-- its skin: a shell round it in the air that drops to a slab under it on the floor. The nearest also wear
-- a voxel outline, which stays on while they fly to the player. client/Voxels hands it the pieces.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local D = require(Shared:WaitForChild("Config")).Debris
local GlowLooks = require(Shared:WaitForChild("GlowLooks"))
local Outline = require(Shared:WaitForChild("Outline"))

local GlowBars = require(script.Parent.GlowBars)

local PileGlow = {}

local hex = Color3.fromHex
local PLAIN = GlowLooks.of(hex("#BEC4CC")) -- a piece nobody named a rarity for
local GOLD = { hex("#A85F00"), hex("#FFC21A"), hex("#FFF3B0"), hex("#FFC21A") }
local EDGE = { hex("#5E2400"), hex("#B84A00"), hex("#FF8A1A"), hex("#B84A00") } -- a Core's outline: gold on a gold Core cannot be seen
local BRIGHT = { hex("#FFB800"), hex("#FFD84A") } -- the beam over a Core
local RED = { hex("#8A0F1E"), hex("#FF2B3B"), hex("#FF9A80"), hex("#FF2B3B") }

type Lit = {
	skin: Part, cage: GlowBars.Cage?, size: Vector3, at: Vector3, frame: CFrame, shade: number, colors: { Color3 },
	lying: boolean,
	landed: number, -- when it last came to rest, for the slab's splash
	place: number, -- where it is in the gradient
	beam: Part?, -- the column over a drop, as its toy is finished
	beacon: { Part }?, -- a Core at rest: a ring that spreads on the floor, then the blocks of its beam
}

local lit: { [any]: Lit } = {}
local wanted, full = false, false
local ticked = 0
local SLAB, LIP = 0.16, 0.36 -- studs: how thick the slab is, and how far it shows round the piece
local SHELL, CLEAR = 0.24, 0.8 -- how far the shell reaches past a flying piece, and how see-through it is
-- a Core is small and worth the most, so it has to show past the big parts round it
local CORE_LIP, CORE_BOLD = 0.8, 3.4 -- its slab, and how much thicker its outline is
local BEAM, STEP = 8, 1.05 -- blocks in the beam over it, and studs between them
local RING, RING_TIME = 4.2, 1.5 -- studs the ring reaches, and seconds it takes
local THROWN, PHONE_THROWN, FAINT = 12, 5, 0.35 -- pieces breaking off that wear an outline at once, and how strong it is
local SPLASH = 0.32 -- seconds the slab takes to draw in after a landing

-- A few parts each get a clear outline. The more there are, the quieter each one is, or a big break is one
-- white tangle: fewer and thinner outlines, all near the player, and narrow, darker slabs under the rest.
local CROWD_FROM, CROWD_FULL = 14, 70 -- parts at rest when it starts to calm down, and when it is as calm as it gets
local CROWD_STEPS = 4
local CROWD_OUTLINES, PHONE_CROWD_OUTLINES = 12, 6 -- outlines left in the biggest pile
local CROWD_THIN, CROWD_LIP = 0.45, 0.14 -- how strong those are, times the usual, and how far a slab shows
-- As a toy is finished (client/FinalSmash) every drop stands in a column of its own light, and the calming
-- down waits.
local BEAMS, PHONE_BEAMS = 240, 60
local BATCH = 30 -- new columns a frame, so lighting up is no spike
local TALL, THICK, SHEER = 4.5, 0.18, 0.55 -- studs, studs, transparency
local WAIT, RISE, FADE = 0.5, 0.35, 0.5 -- seconds: the burst is seen bare, then they shoot up; and to sink
local shine, rises = -math.huge, 0 -- until when, and from when the columns stand

local crowd = 0 -- 0 to 1, in steps, so slabs are not resized for every part that comes or goes

-- while picking parts up is the goal they glow stronger
function PileGlow.want(on: boolean)
	wanted = on
end

function PileGlow.setFull(now: boolean)
	full = now
end

-- the colors of a piece, or of a pull into the bag
function PileGlow.colorsOf(thing: any): { Color3 }
	return if thing.core then GOLD else GlowLooks.rarity(thing.rarity) or PLAIN
end

-- one color for its ribbon and its sparkles: the light end, as the plain one can be dark
function PileGlow.mainOf(thing: any): Color3
	local colors = PileGlow.colorsOf(thing)
	return if thing.core then colors[2] else colors[3]:Lerp(colors[4], 0.4)
end

local quiets: { [any]: { Color3 } } = {}

-- a gradient without its light end, for the slabs of a crowd
local function quiet(colors: { Color3 }): { Color3 }
	local known = quiets[colors]
	if not known then
		known = { colors[1], colors[1]:Lerp(colors[#colors], 0.6) }
		quiets[colors] = known
	end
	return known
end

local function strip(one: Lit)
	if one.cage then
		GlowBars.clear(one.cage)
		one.cage = nil
	end
end

local function unbeam(one: Lit)
	if one.beam then
		GlowBars.give(one.beam)
		one.beam = nil
	end
end

-- `wait_` is how long the burst is seen bare first
function PileGlow.blaze(seconds: number, wait_: number?)
	rises = os.clock() + (wait_ or WAIT)
	shine = os.clock() + seconds
end

local function douse(one: Lit)
	for _, part in one.beacon or {} do
		GlowBars.give(part)
	end
	one.beacon = nil
end

function PileGlow.forget(thing: any)
	local one = lit[thing]
	if one then
		strip(one)
		douse(one)
		unbeam(one)
		GlowBars.give(one.skin)
		lit[thing] = nil
	end
end

-- a piece leaves for the bag: its light goes with it
function PileGlow.pass(piece: any, pull: any)
	if lit[piece] then
		unbeam(lit[piece])
	end
	lit[pull], lit[piece] = lit[piece], nil
end

local function lightUp(thing: any, at: Vector3): Lit
	local one: Lit = {
		skin = GlowBars.take(CLEAR), cage = nil, size = thing.size, at = at, frame = CFrame.identity, shade = -1, colors = PLAIN,
		lying = false, landed = -10, place = (at.X + at.Z) * 0.06 % 1,
	}
	lit[thing] = one
	return one
end

local function paint(one: Lit, colors: { Color3 }, hurry: number, now: number)
	if one.colors ~= colors then
		one.colors, one.shade = colors, -1
	end
	local shade, color = GlowBars.shade(colors, one.place + (if GlowBars.still() then 0 else hurry), 0.4, now)
	if shade ~= one.shade then
		one.shade = shade
		one.skin.Color = color
	end
end

-- one block is outlined at once, without a mask: `frame` and `size` are how it is this moment
local function outline(one: Lit, frame: CFrame, size: Vector3, eye: Vector3, strength: number, colors: { Color3 }, now: number, recolor: boolean, halo: boolean)
	local cage = one.cage :: GlowBars.Cage
	local solid = cage.items[1].solid
	solid.CFrame = frame
	if recolor or not cage.traced then
		solid.Size = size
		local traced = Outline.trace(cage.items, eye, Outline.Block)
		if traced then
			GlowBars.follow(cage, traced)
		end
	end
	GlowBars.draw(cage, eye, 1, strength, colors, 0.4, now, recolor, halo, colors == EDGE) -- a wave of white would turn the dark edge dull
end

-- a part right in front of the fight camera is see-through (client/Voxels), and so is its light
local function thin(thing: any, one: Lit): boolean
	local amount = thing.thin or 0
	if one.skin.LocalTransparencyModifier ~= amount then
		one.skin.LocalTransparencyModifier = amount
	end
	if amount > 0 then
		strip(one)
	end
	return amount > 0
end

local function dress(one: Lit)
	if not one.cage then
		local cage = GlowBars.cage()
		GlowBars.fit(cage, { { CFrame = one.frame, Size = one.size } })
		one.cage = cage
	end
end

-- a piece in the air: the shell and the outline ride along with it, however it turns and shrinks
local function ride(thing: any, eye: Vector3, now: number, recolor: boolean, spare: number, hurry: number, strength: number): number
	local part: BasePart = thing.part
	local one = lit[thing] or lightUp(thing, part.Position)
	if one.lying then
		one.lying = false
		douse(one)
		one.skin.Transparency = CLEAR
	end
	if one.size ~= thing.size then
		strip(one)
		one.size = thing.size
	end
	local frame, size = part.CFrame, part.Size
	one.skin.Size = size + Vector3.one * SHELL * math.min(1, size.Y / one.size.Y)
	GlowBars.move(one.skin, frame)
	local colors = PileGlow.colorsOf(thing)
	if recolor or one.shade < 0 then
		paint(one, colors, hurry, now)
	end
	if not thin(thing, one) and spare > 0 and not one.cage then -- one that had an outline on the floor keeps it, however many fly
		dress(one)
		spare -= 1
	end
	if one.cage then
		-- in steps, so its blocks are not all resized every frame
		local scale = math.max(0.25, math.round(size.Magnitude / one.size.Magnitude * 8) / 8)
		outline(one, frame, one.size * scale, eye, if thing.core then CORE_BOLD else strength, if thing.core then EDGE else colors, now, recolor, thing.core and not GlowBars.phone())
	end
	return spare
end

-- the light over a Core at rest: a stepped beam that climbs past the parts round it, and a ring that
-- spreads over the floor
local function beacon(one: Lit, now: number)
	local fresh = not one.beacon
	local parts = one.beacon or {}
	if fresh then
		for i = 0, if GlowBars.phone() then BEAM // 2 else BEAM do
			parts[i + 1] = GlowBars.take(if i == 0 then 0.5 else 0.1 + 0.6 * (i - 1) / BEAM)
		end
		one.beacon = parts
	end
	local still = GlowBars.still()
	local ring = if still then 0.35 else (now / RING_TIME + one.place) % 1
	local reach = one.size.X + CORE_LIP + RING * (1 - (1 - ring) ^ 2)
	parts[1].Size = Vector3.new(reach, 0.08, reach)
	parts[1].Transparency = 0.3 + 0.65 * ring
	parts[1].Color = GOLD[2]
	GlowBars.move(parts[1], CFrame.new(one.at - Vector3.new(0, one.size.Y / 2 - 0.05, 0)))
	for i = 2, #parts do
		local high = i - 2
		-- a swell climbs it, in steps
		local swell = if still then 0 else math.max(0, 1 - math.abs(high - now * 7 % (#parts + 3)) / 1.6)
		local wide = math.round((0.62 - 0.05 * high + 0.3 * swell) * 10) / 10
		if parts[i].Size.X ~= wide then
			parts[i].Size = Vector3.new(wide, STEP - 0.15, wide)
		end
		local _, color = GlowBars.shade(BRIGHT, one.place + high * 0.08, 0.4, now)
		parts[i].Color = color
		if fresh then
			GlowBars.move(parts[i], CFrame.new(one.at + Vector3.new(0, one.size.Y / 2 + 0.75 + high * STEP, 0)))
		end
	end
end

local near: { any } = {}

-- a piece at rest: a slab under it, which spreads as it lands and draws in
local function rest(piece: any, from: Vector3, now: number)
	local one = lit[piece]
	local still = GlowBars.still()
	if not one or not one.lying or one.size ~= piece.size or one.at ~= piece.at then
		if one then
			if not one.lying then
				one.landed = now
			end
			if one.size ~= piece.size then
				strip(one)
			end
			douse(one)
		end
		local ready: Lit = one or lightUp(piece, piece.at)
		ready.lying, ready.size, ready.at = true, piece.size, piece.at
		ready.frame = piece.part.CFrame.Rotation + piece.at
		ready.skin.Transparency = 0
		-- sunk a little into the floor, and no two at quite the same height
		GlowBars.move(ready.skin, ready.frame * CFrame.new(0, -piece.size.Y / 2 + 0.03 + (piece.id % 7) * 0.004, 0))
		one = ready
	end
	local known = one :: Lit
	local since = (now - known.landed) / SPLASH
	local lip = (if piece.core then CORE_LIP else LIP + (CROWD_LIP - LIP) * crowd) * (if since < 1 and not still then 1 + 2.4 * (1 - since) ^ 2 else 1)
	local wide = Vector3.new(known.size.X + lip, SLAB, known.size.Z + lip)
	if known.skin.Size ~= wide then
		known.skin.Size = wide
	end
	local colors = if full and not piece.core then RED else PileGlow.colorsOf(piece)
	paint(known, if crowd >= 0.5 and not piece.core then quiet(colors) else colors, 0, now)
	if piece.core then
		beacon(known, now)
	end
	if thin(piece, known) then
		return
	end
	table.insert(near, { one = known, colors = colors, core = piece.core, far = if piece.core then 0 else (piece.at - from).Magnitude })
end

local function columns(pile: { [number]: any }?, now: number, recolor: boolean)
	local left = shine - now
	local most = if left <= 0 then 0 elseif GlowBars.phone() then PHONE_BEAMS else BEAMS
	local high = math.round(TALL * math.clamp(math.min((now - rises) / RISE, left / FADE), 0, 1) * 4) / 4
	local up, made = 0, 0
	for _, piece in pile or {} do
		local one = lit[piece]
		if not one then
			continue
		elseif piece.core or up >= most or high <= 0 or (piece.thin or 0) > 0 then
			unbeam(one)
			continue
		end
		local beam = one.beam
		local fresh = not beam
		if not beam then
			if made >= BATCH then
				continue
			end
			made += 1
			beam = GlowBars.take(SHEER)
			local colors = PileGlow.colorsOf(piece)
			beam.Color = colors[3]
			one.beam = beam
		end
		up += 1
		local column = beam :: Part
		if fresh or column.Size.Y ~= high then
			column.Size = Vector3.new(THICK, high, THICK)
		end
		if fresh or recolor or piece.path then
			GlowBars.move(column, CFrame.new(piece.part.Position + Vector3.new(0, high / 2, 0)))
		end
	end
end

-- `pile` is this player's pieces by id, `pulls` what is on its way to a bag. Every frame for what flies; a
-- piece lying still is only looked at a few times a second.
function PileGlow.update(pile: { [number]: any }?, pulls: { any }, eye: Vector3, now: number)
	local recolor = now - ticked >= 1 / 14
	if recolor then
		ticked = now
	end
	-- how many more in the air may put an outline on, past those that already wear one
	local spare = if GlowBars.phone() then D.PhoneFlyOutlines else D.FlyOutlines
	-- a big break is busy enough: few of its pieces are outlined before they land, and thinly
	local thrown = if GlowBars.phone() then PHONE_THROWN else THROWN
	local blazing = now < shine
	if blazing then
		thrown = spare
	end
	for thing, one in lit do
		if one.cage and (thing.path or thing.glows) then
			spare -= 1
			if thing.path and not thing.core then
				thrown -= 1
			end
		end
	end
	for _, pull in pulls do
		if pull.glows then
			local t = math.clamp((now - pull.began) / pull.length, 0, 1)
			-- the colors race as it rushes in
			spare = ride(pull, eye, now, recolor, spare, -t * t * 1.5, 1.6)
		end
	end
	if recolor then
		local resting = 0
		for _, piece in pile or {} do
			resting += if piece.path or piece.core then 0 else 1
		end
		-- it calms down at once and livens up a little later, so it does not flip back and forth
		local step = 1 / CROWD_STEPS
		local full_ = math.clamp((resting - CROWD_FROM) / (CROWD_FULL - CROWD_FROM), 0, 1)
		if full_ >= crowd + step or full_ < crowd - step / 2 then
			crowd = math.floor(full_ / step) * step
		end
	end
	-- the parts round the player matter, not the ones by the camera
	local character = Players.LocalPlayer and Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local from = if root then root.Position else eye
	table.clear(near)
	for _, piece in pile or {} do
		if piece.path then
			local room = if piece.core then spare else math.min(spare, thrown)
			local used = room - ride(piece, eye, now, recolor, room, 0, FAINT)
			spare -= used
			thrown -= if piece.core then 0 else used
		elseif recolor then
			rest(piece, from, now)
		end
	end
	columns(pile, now, recolor)
	if not recolor then
		return
	end

	table.sort(near, function(a, b)
		return a.far < b.far
	end)
	local most, least = D.Outlines, CROWD_OUTLINES
	if GlowBars.phone() then
		most, least = D.PhoneOutlines, PHONE_CROWD_OUTLINES
	end
	local calmed = if blazing then 0 else crowd
	most = math.round(most + (least - most) * math.sqrt(calmed))
	local strength = (if wanted or blazing then 1.6 else 0.9) * (1 + (CROWD_THIN - 1) * calmed)
	for i, entry in near do
		local one: Lit = entry.one
		-- the last few places are sticky, so two pieces equally far do not swap every tick
		if i <= most or one.cage and i <= most + 6 then
			dress(one)
			if one.cage then
				outline(one, one.frame, one.size, eye, if entry.core then CORE_BOLD else strength, if entry.core then EDGE else entry.colors, now, true, entry.core and not GlowBars.phone())
			end
		else
			strip(one)
		end
	end
end

-- `riding` is how many are lit in the air
function PileGlow.stats(): { [string]: number }
	local slabs, cages, riding, beacons, beams = 0, 0, 0, 0, 0
	for _, one in lit do
		slabs += if one.lying then 1 else 0
		riding += if one.lying then 0 else 1
		cages += if one.cage then 1 else 0
		beacons += if one.beacon then 1 else 0
		beams += if one.beam then 1 else 0
	end
	return { slabs = slabs, cages = cages, riding = riding, beacons = beacons, beams = beams }
end

return PileGlow
