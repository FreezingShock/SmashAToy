--!strict
-- Random extras a won toy can roll: at most one trait (Galaxy, Golden...) and one size (Tiny, Huge...).
-- Pure: no Instances, so the tests and the preview renderer can call it. Odds and values are in Economy.luau.
--
-- Roblox has no custom shaders, so a look is a recipe that works on any toy:
--   ramp      gradient map: how light a voxel was picks its new color, dark first
--   wave      colors that sweep across the toy, shaded by how light the voxel was
--   slices    with wave: hard-edged colors in this many jumbled layers instead of a smooth sweep
--   keep      share of the toy's own color left in (0 to 1)
--   material  Enum.Material name for the body; `dark` is used for the darkest colors
--   spark     { color, share }: this share of the smallest parts becomes neon
--   aura      what floats around the toy; `cycle` colors are animated on the client
--   snow      no recoloring: snow and icicles go onto the toy (Traits.dress)
-- A trait with a `season` rolls only while that season is on, and never where a trait is certain
-- (Traits.sure, star cups, dice). Traits.get knows it all year, so saved toys keep it.
local Economy = require(script.Parent.Economy)
local VoxelGrid = require(script.Parent.VoxelGrid)
local Winter = require(script.Parent.Winter)

local Traits = {}

export type RGB = { number }
export type Aura = {
	cycle: { RGB },
	speed: number, -- color cycles per second
	texture: string?, -- built-in particle image, nil = sparkles
	rise: number, -- studs per second the particles drift up
	rate: number, -- particles per second
	size: number,
}
export type Look = {
	ramp: { RGB }?,
	wave: { RGB }?,
	slices: number?,
	keep: number?,
	material: string,
	dark: string?,
	reflect: number?,
	spark: { color: RGB, share: number }?,
	snow: boolean?,
	core: RGB,
	aura: Aura,
}
export type Trait = { id: string, name: string, color: RGB, look: Look, oneIn: number, value: number, season: string? }
export type Size = {
	id: string,
	name: string,
	color: RGB,
	scale: number, -- on the smash pad
	shelf: number, -- in the claw machine and on shelves, where there is less room
	oneIn: number,
	value: number,
	health: number,
}

local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

-- most common first
-- Keep glows weak: in Studio, white neon or strong reflections washed out faces.
local TRAITS: { any } = {
	{ id = "snowcapped", name = "Snowcapped", color = { 214, 240, 255 }, season = "winter", look = {
		snow = true, material = "Snow", core = { 150, 240, 255 },
		aura = { cycle = { { 255, 255, 255 }, { 190, 228, 255 } }, speed = 0.25, rise = -2.5, rate = 9, size = 0.45 } } },
	{ id = "wooden", name = "Wooden", color = { 214, 150, 86 }, look = {
		ramp = { { 62, 34, 18 }, { 134, 80, 40 }, { 200, 138, 78 }, { 242, 202, 142 } }, keep = 0.08,
		material = "Wood", core = { 150, 220, 80 },
		aura = { cycle = { { 130, 206, 70 }, { 226, 150, 60 } }, speed = 0.25, rise = -2, rate = 5, size = 0.5 } } },
	{ id = "poisonous", name = "Poisonous", color = { 140, 255, 60 }, look = {
		ramp = { { 34, 12, 58 }, { 92, 34, 140 }, { 96, 190, 40 }, { 196, 255, 92 } }, keep = 0.12,
		material = "SmoothPlastic", reflect = 0.04, spark = { color = { 150, 255, 40 }, share = 0.15 }, core = { 150, 255, 40 },
		aura = { cycle = { { 140, 255, 60 }, { 150, 60, 220 } }, speed = 0.4, texture = SMOKE, rise = 2, rate = 7, size = 1.2 } } },
	{ id = "zombified", name = "Zombified", color = { 134, 176, 96 }, look = {
		ramp = { { 30, 34, 26 }, { 78, 92, 58 }, { 124, 152, 92 }, { 190, 204, 150 } }, keep = 0.22,
		material = "Slate", spark = { color = { 255, 60, 50 }, share = 0.1 }, core = { 255, 60, 50 },
		aura = { cycle = { { 90, 130, 60 }, { 40, 60, 30 } }, speed = 0.25, texture = SMOKE, rise = 1, rate = 5, size = 1.5 } } },
	{ id = "rusty", name = "Rusty", color = { 226, 116, 54 }, look = {
		ramp = { { 38, 24, 24 }, { 130, 56, 28 }, { 212, 112, 50 }, { 126, 200, 180 } }, keep = 0.06,
		material = "CorrodedMetal", core = { 255, 140, 60 },
		aura = { cycle = { { 226, 116, 54 }, { 120, 60, 36 } }, speed = 0.3, rise = -1, rate = 6, size = 0.5 } } },
	{ id = "frozen", name = "Frozen", color = { 150, 228, 255 }, look = {
		ramp = { { 30, 72, 140 }, { 84, 160, 226 }, { 160, 222, 255 }, { 240, 252, 255 } }, keep = 0.1,
		material = "Ice", reflect = 0.05, core = { 150, 240, 255 },
		aura = { cycle = { { 170, 232, 255 }, { 255, 255, 255 } }, speed = 0.3, rise = -2, rate = 8, size = 0.4 } } },
	{ id = "candied", name = "Candied", color = { 255, 140, 200 }, look = {
		wave = { { 255, 120, 190 }, { 255, 244, 250 }, { 130, 226, 255 }, { 255, 244, 250 } }, keep = 0.12,
		material = "SmoothPlastic", reflect = 0.04, core = { 255, 120, 190 },
		aura = { cycle = { { 255, 140, 200 }, { 140, 226, 255 } }, speed = 0.4, rise = 1, rate = 6, size = 0.5 } } },
	{ id = "fiery", name = "Fiery", color = { 255, 122, 30 }, look = {
		ramp = { { 34, 12, 12 }, { 132, 20, 10 }, { 236, 70, 12 }, { 255, 176, 40 } }, keep = 0.05,
		material = "CrackedLava", dark = "Basalt", spark = { color = { 255, 190, 40 }, share = 0.2 }, core = { 255, 150, 30 },
		aura = { cycle = { { 255, 90, 20 }, { 255, 200, 60 } }, speed = 1.4, texture = FIRE, rise = 5, rate = 12, size = 1.3 } } },
	{ id = "inked", name = "Inked", color = { 240, 238, 228 }, look = {
		ramp = { { 10, 10, 16 }, { 92, 92, 106 }, { 234, 232, 222 }, { 255, 255, 250 } }, keep = 0,
		material = "SmoothPlastic", core = { 255, 60, 70 },
		aura = { cycle = { { 16, 16, 24 }, { 250, 250, 244 } }, speed = 0.5, rise = -3, rate = 8, size = 0.7 } } },
	{ id = "electric", name = "Electric", color = { 255, 240, 70 }, look = {
		ramp = { { 14, 22, 60 }, { 24, 70, 190 }, { 40, 170, 255 }, { 255, 244, 90 } }, keep = 0.05,
		material = "Metal", reflect = 0.05, spark = { color = { 255, 250, 120 }, share = 0.2 }, core = { 255, 250, 120 },
		aura = { cycle = { { 255, 240, 70 }, { 60, 190, 255 } }, speed = 1.5, rise = 0, rate = 12, size = 0.6 } } },
	{ id = "shadow", name = "Shadow", color = { 150, 90, 255 }, look = {
		ramp = { { 6, 4, 12 }, { 20, 14, 36 }, { 44, 30, 76 }, { 128, 84, 226 } }, keep = 0,
		material = "Slate", spark = { color = { 170, 80, 255 }, share = 0.18 }, core = { 170, 80, 255 },
		aura = { cycle = { { 90, 30, 190 }, { 20, 8, 44 } }, speed = 0.35, texture = SMOKE, rise = 2, rate = 9, size = 1.8 } } },
	{ id = "chrome", name = "Chrome", color = { 200, 214, 236 }, look = {
		ramp = { { 22, 26, 40 }, { 92, 104, 130 }, { 184, 198, 220 }, { 248, 252, 255 } }, keep = 0,
		material = "Metal", reflect = 0.2, core = { 190, 220, 255 },
		aura = { cycle = { { 200, 214, 236 }, { 255, 255, 255 } }, speed = 0.6, rise = 1, rate = 8, size = 0.5 } } },
	{ id = "golden", name = "Golden", color = { 255, 205, 50 }, look = {
		ramp = { { 92, 48, 6 }, { 196, 126, 14 }, { 255, 196, 40 }, { 255, 240, 150 } }, keep = 0,
		material = "Metal", reflect = 0.18, core = { 255, 220, 80 },
		aura = { cycle = { { 255, 200, 40 }, { 255, 246, 170 } }, speed = 0.5, rise = 1, rate = 8, size = 0.5 } } },
	{ id = "emerald", name = "Emerald", color = { 40, 230, 120 }, look = {
		ramp = { { 2, 44, 28 }, { 6, 122, 68 }, { 24, 204, 108 }, { 170, 255, 206 } }, keep = 0,
		material = "Glass", reflect = 0.12, spark = { color = { 120, 255, 180 }, share = 0.08 }, core = { 90, 255, 160 },
		aura = { cycle = { { 40, 230, 120 }, { 180, 255, 214 } }, speed = 0.5, rise = 1, rate = 9, size = 0.5 } } },
	{ id = "ruby", name = "Ruby", color = { 255, 50, 90 }, look = {
		ramp = { { 46, 0, 16 }, { 150, 6, 42 }, { 236, 28, 72 }, { 255, 176, 196 } }, keep = 0,
		material = "Glass", reflect = 0.12, spark = { color = { 255, 110, 140 }, share = 0.08 }, core = { 255, 90, 120 },
		aura = { cycle = { { 255, 50, 90 }, { 255, 190, 205 } }, speed = 0.6, rise = 1, rate = 11, size = 0.6 } } },
	{ id = "diamond", name = "Diamond", color = { 130, 240, 255 }, look = {
		ramp = { { 40, 116, 170 }, { 92, 204, 238 }, { 176, 244, 255 }, { 255, 255, 255 } }, keep = 0,
		material = "Glass", reflect = 0.16, spark = { color = { 150, 226, 255 }, share = 0.12 }, core = { 200, 255, 255 },
		aura = { cycle = { { 120, 236, 255 }, { 255, 255, 255 } }, speed = 0.8, rise = 1, rate = 14, size = 0.7 } } },
	{ id = "glitched", name = "Glitched", color = { 40, 240, 255 }, look = {
		wave = { { 255, 40, 150 }, { 20, 236, 255 }, { 58, 34, 120 }, { 130, 255, 70 }, { 240, 240, 255 } }, slices = 10, keep = 0.25,
		material = "SmoothPlastic", spark = { color = { 40, 240, 255 }, share = 0.12 }, core = { 255, 60, 170 },
		aura = { cycle = { { 255, 40, 150 }, { 20, 236, 255 }, { 130, 255, 70 } }, speed = 2, rise = 0, rate = 14, size = 0.6 } } },
	{ id = "rainbow", name = "Rainbow", color = { 255, 110, 200 }, look = {
		wave = { { 255, 60, 70 }, { 255, 150, 30 }, { 255, 232, 50 }, { 60, 220, 90 }, { 50, 160, 255 }, { 170, 80, 255 } }, keep = 0,
		material = "SmoothPlastic", reflect = 0.04, spark = { color = { 255, 214, 120 }, share = 0.05 }, core = { 255, 255, 255 },
		aura = { cycle = { { 255, 60, 70 }, { 255, 210, 40 }, { 60, 220, 90 }, { 50, 160, 255 }, { 200, 80, 255 } }, speed = 0.35,
			rise = 2, rate = 14, size = 0.7 } } },
	{ id = "aurora", name = "Aurora", color = { 90, 255, 180 }, look = {
		wave = { { 34, 112, 180 }, { 16, 190, 140 }, { 110, 255, 180 }, { 50, 130, 240 }, { 150, 60, 220 } }, keep = 0,
		material = "SmoothPlastic", reflect = 0.04, spark = { color = { 150, 255, 210 }, share = 0.1 }, core = { 170, 255, 220 },
		aura = { cycle = { { 90, 255, 180 }, { 60, 150, 255 }, { 170, 80, 240 } }, speed = 0.2, rise = 3, rate = 16, size = 0.9 } } },
	{ id = "galaxy", name = "Galaxy", color = { 190, 110, 255 }, look = {
		wave = { { 30, 16, 96 }, { 96, 28, 176 }, { 206, 44, 178 }, { 52, 40, 190 }, { 16, 96, 196 } }, keep = 0,
		material = "SmoothPlastic", reflect = 0.04, spark = { color = { 176, 140, 255 }, share = 0.15 }, core = { 255, 170, 255 },
		aura = { cycle = { { 150, 60, 255 }, { 255, 80, 200 }, { 50, 150, 255 } }, speed = 0.25, rise = 0.5, rate = 18, size = 0.6 } } },
	{ id = "celestial", name = "Celestial", color = { 255, 232, 160 }, look = {
		ramp = { { 34, 40, 92 }, { 140, 88, 30 }, { 226, 166, 48 }, { 244, 226, 186 }, { 255, 253, 246 } }, keep = 0,
		material = "Marble", core = { 255, 226, 120 },
		aura = { cycle = { { 255, 220, 110 }, { 255, 255, 255 }, { 150, 200, 255 } }, speed = 0.3, rise = 1.5, rate = 18, size = 0.7 } } },
}

local SIZES: { any } = {
	{ id = "small", name = "Small", color = { 190, 226, 255 }, scale = 0.75, shelf = 0.78 },
	{ id = "large", name = "Large", color = { 255, 214, 120 }, scale = 1.2, shelf = 1.06 },
	{ id = "tiny", name = "Tiny", color = { 140, 255, 214 }, scale = 0.5, shelf = 0.55 },
	{ id = "huge", name = "Huge", color = { 255, 150, 70 }, scale = 1.4, shelf = 1.13 },
	{ id = "colossal", name = "Colossal", color = { 255, 80, 90 }, scale = 1.75, shelf = 1.2 },
}

Traits.List = {} :: { Trait } -- every trait there is
Traits.Always = {} :: { Trait } -- the ones of every season
Traits.Sizes = {} :: { Size }
local traitById: { [string]: Trait } = {}
local sizeById: { [string]: Size } = {}
for _, trait in TRAITS do
	local numbers = (Economy.Traits :: any)[trait.id]
	trait.oneIn, trait.value = numbers.oneIn, numbers.value
	table.insert(Traits.List, trait)
	if not trait.season then
		table.insert(Traits.Always, trait)
	end
	traitById[trait.id] = trait
end
for _, size in SIZES do
	local numbers = (Economy.Sizes :: any)[size.id]
	size.oneIn, size.value, size.health = numbers.oneIn, numbers.value, numbers.health
	table.insert(Traits.Sizes, size)
	sizeById[size.id] = size
end

-- nil for a plain toy, and for an id this build does not know
function Traits.get(id: any): Trait?
	return if type(id) == "string" then traitById[id] else nil
end

function Traits.size(id: any): Size?
	return if type(id) == "string" then sizeById[id] else nil
end

function Traits.inSeason(trait: Trait): boolean
	return trait.season == nil or (trait.season == "winter" and Winter.enabled)
end

-- the traits a won toy can roll today
function Traits.live(): { Trait }
	local out = {}
	for _, trait in Traits.List do
		if Traits.inSeason(trait) then
			table.insert(out, trait)
		end
	end
	return out
end

-- rolling ---------------------------------------------------------------------

local function pick(list: { any }, roll: number, luck: number): string?
	for _, entry in list do
		roll -= luck / entry.oneIn
		if roll < 0 then
			return entry.id
		end
	end
	return nil
end

-- how many times more often than usual each comes up; 1 without it
export type Luck = { trait: number, size: number }

-- `random` returns 0 to 1. The trait and the size are separate rolls.
function Traits.roll(random: () -> number, luck: Luck?): (string?, string?)
	return pick(Traits.live(), random(), if luck then luck.trait else 1), pick(Traits.Sizes, random(), if luck then luck.size else 1)
end

-- how many of a hundred toys have a trait, to one decimal, with everything `luck` times as often
function Traits.share(luck: number): number
	local all = 0
	for _, trait in Traits.live() do
		all += luck / trait.oneIn
	end
	return math.floor(all * 1000 + 0.5) / 10
end

-- a trait for certain, each as likely against the others as ever
function Traits.sure(random: () -> number): string
	local all = 0
	for _, trait in Traits.Always do
		all += 1 / trait.oneIn
	end
	return pick(Traits.Always, random() * all, 1) or Traits.Always[1].id
end

function Traits.value(traitId: string?, sizeId: string?): number
	local trait, size = Traits.get(traitId), Traits.size(sizeId)
	return (if trait then trait.value else 1) * (if size then size.value else 1)
end

-- one in how many toys has exactly this trait and size; a plain half counts as certain
function Traits.oneIn(traitId: string?, sizeId: string?): number
	local trait, size = Traits.get(traitId), Traits.size(sizeId)
	return (if trait then trait.oneIn else 1) * (if size then size.oneIn else 1)
end

-- "Huge Galaxy", or "" for a plain toy
function Traits.prefix(traitId: string?, sizeId: string?): string
	local words = {}
	local trait, size = Traits.get(traitId), Traits.size(sizeId)
	if size then
		table.insert(words, size.name)
	end
	if trait then
		table.insert(words, trait.name)
	end
	return table.concat(words, " ")
end

function Traits.title(name: string, traitId: string?, sizeId: string?): string
	local prefix = Traits.prefix(traitId, sizeId)
	return if prefix == "" then name else `{prefix} {name}`
end

-- the trait's color, or the size's when there is no trait
function Traits.color(traitId: string?, sizeId: string?): RGB?
	local trait, size = Traits.get(traitId), Traits.size(sizeId)
	return if trait then trait.color elseif size then size.color else nil
end

-- saved finds ("trait:size", either half may be empty) --------------------------

function Traits.key(traitId: string?, sizeId: string?): string
	return `{traitId or ""}:{sizeId or ""}`
end

function Traits.parseKey(key: string): (string?, string?)
	local trait, size = string.match(key, "^([^:]*):([^:]*)$")
	return if trait ~= "" then trait else nil, if size ~= "" then size else nil
end

export type Find = { key: string, trait: string?, size: string?, value: number, count: number }

-- every special version of a toy the player has won, the most valuable first
function Traits.ranked(finds: { [string]: number }?): { Find }
	local out: { Find } = {}
	for key, count in finds or {} do
		local trait, size = Traits.parseKey(key)
		if count > 0 and (Traits.get(trait) or Traits.size(size)) then
			table.insert(out, { key = key, trait = trait, size = size, value = Traits.value(trait, size), count = count })
		end
	end
	table.sort(out, function(a, b)
		-- ties go to the first key by name, so the shelf never changes by itself
		return if a.value == b.value then a.key < b.key else a.value > b.value
	end)
	return out
end

-- the most valuable one of those, to show off on the shelf
function Traits.best(finds: { [string]: number }?): (string?, string?)
	local first = Traits.ranked(finds)[1]
	if first then
		return first.trait, first.size
	end
	return nil, nil
end

-- size -------------------------------------------------------------------------

-- studs per voxel, held to `maxWidth` and `maxHeight` studs
function Traits.scale(grid: RGB, base: number, factor: number, maxWidth: number, maxHeight: number): number
	-- the limits stop a toy growing; they never shrink one below its plain scale
	local most = math.max(base, math.min(maxWidth / math.max(grid[1], grid[3]), maxHeight / grid[2]))
	return math.min(base * factor, most)
end

-- look --------------------------------------------------------------------------

local function gradient(colors: { RGB }, at: number): RGB
	local position = math.clamp(at, 0, 1) * (#colors - 1)
	local i = math.min(math.floor(position), #colors - 2)
	local a, b, t = colors[i + 1], colors[i + 2], position - i
	return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end

-- like gradient, but the last color runs back into the first
function Traits.cycle(colors: { RGB }, at: number): RGB
	local position = (at % 1) * #colors
	local i = math.floor(position)
	local a, b, t = colors[i % #colors + 1], colors[(i + 1) % #colors + 1], position - i
	return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end

export type Paint = { color: RGB, material: string?, reflect: number, clear: boolean }

-- What a box of voxels looks like under a trait. x, y, z is its centre as a share of the grid (0 to 1) and
-- `volume` its size in voxels. `material` nil means the toy's own. The same box always gets the same answer.
function Traits.paint(look: Look, color: RGB, kind: string, x: number, y: number, z: number, volume: number): Paint
	-- what Traits.dress put on the toy already has its own color
	if kind == "Snow" or kind == "Ice" then
		return { color = color, material = kind, reflect = 0, clear = false }
	end
	if kind == "Gem" then
		return { color = look.core, material = "Neon", reflect = 0, clear = false }
	end
	local light = (0.299 * color[1] + 0.587 * color[2] + 0.114 * color[3]) / 255
	local spark = look.spark
	if spark and volume <= 2 and light > 0.2 then
		local noise = math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453
		if noise - math.floor(noise) < spark.share then
			return { color = spark.color, material = "Neon", reflect = 0, clear = false }
		end
	end
	if look.snow then
		return { color = color, material = nil, reflect = 0, clear = kind == "Glass" }
	end
	local out: RGB
	if look.wave then
		local sweep = x * 0.7 + y * 1.1 + z * 0.4 + 0.12 * math.sin(x * 9 + z * 7)
		local hue: RGB
		if look.slices then
			-- each layer starts on its own color and holds it in blocks, like a torn picture
			local torn = math.sin(math.floor(y * look.slices) * 12.9898) * 43758.5453
			hue = look.wave[math.floor((torn - math.floor(torn) + math.floor(x * 3) * 0.2) * #look.wave) % #look.wave + 1]
		else
			hue = Traits.cycle(look.wave, sweep)
		end
		-- darker voxels stay darker, so faces and details still read
		local shade = 0.22 + 0.88 * math.sqrt(light)
		out = { hue[1] * shade, hue[2] * shade, hue[3] * shade }
	else
		out = gradient(look.ramp :: { RGB }, light)
	end
	local keep = look.keep or 0
	for i = 1, 3 do
		out[i] = math.clamp(math.floor(out[i] + (color[i] - out[i]) * keep + 0.5), 0, 255)
	end
	if kind == "Neon" then
		return { color = out, material = "Neon", reflect = 0, clear = false }
	end
	return {
		color = out,
		material = if look.dark and light < 0.4 then look.dark else look.material,
		reflect = look.reflect or 0,
		clear = kind == "Glass",
	}
end

-- snow --------------------------------------------------------------------------

local ICICLES = 8 -- the most on one toy

local function noise(x: number, y: number, z: number): number
	local n = math.sin(x * 12.9898 + y * 78.233 + z * 37.719) * 43758.5453
	return n - math.floor(n)
end

local dressed: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

local function snowy(toy: any): any
	local grid = VoxelGrid.new(toy)
	local palette = table.clone(toy.palette)
	local function entry(rgb: RGB, kind: string): number
		table.insert(palette, { color = rgb, kind = kind })
		return #palette
	end
	local white, shade, ice = entry(Winter.SNOW[1], "Snow"), entry(Winter.SNOW[3], "Snow"), entry(Winter.ICE[1], "Ice")
	local blocks = {}
	local function at(x: number, y: number, z: number): any
		if x < 0 or y < 0 or z < 0 or x >= grid.gx or y >= grid.gy or z >= grid.gz then
			return nil
		end
		return grid.cells[grid:key(x, y, z)]
	end
	local function put(x: number, y: number, z: number, p: number)
		table.insert(blocks, { x, y, z, 1, 1, 1, p })
	end
	-- glass, lights and the Core stay bare
	local function takes(v: any): boolean
		local kind = toy.palette[v.p].kind
		return kind ~= "Gem" and kind ~= "Glass" and kind ~= "Neon"
	end
	-- snow on whatever sees the sky, now and then slumping one voxel down a side of the same color
	for x = 0, grid.gx - 1 do
		for z = 0, grid.gz - 1 do
			for y = grid.gy - 1, 0, -1 do
				local v = at(x, y, z)
				if v then
					if takes(v) then
						put(x, y, z, if noise(x, y, z) < 0.25 then shade else white)
						local under = at(x, y - 1, z)
						if under and under.p == v.p and noise(z, x, y) < 0.35
							and not (at(x - 1, y - 1, z) and at(x + 1, y - 1, z) and at(x, y - 1, z - 1) and at(x, y - 1, z + 1)) then
							put(x, y - 1, z, white)
						end
					end
					break
				end
			end
		end
	end
	-- icicles under ledges, only where nothing is behind them, so none hangs over a face (the front is -z)
	local hung = 0
	for y = grid.gy - 1, 3, -1 do
		for x = 0, grid.gx - 1 do
			for z = 0, grid.gz - 1 do
				local v = at(x, y, z)
				if v and hung < ICICLES and takes(v) and not at(x, y - 1, z) and not at(x, y - 2, z) and noise(y, z, x) < 0.3 then
					local clear = true
					for behind = z + 1, grid.gz - 1 do
						clear = clear and at(x, y - 1, behind) == nil
					end
					if clear then
						put(x, y - 1, z, ice)
						hung += 1
					end
				end
			end
		end
	end
	for _, block in toy.blocks do
		table.insert(blocks, block)
	end
	local out = table.clone(toy)
	out.palette, out.blocks = palette, blocks
	return out
end

-- The toy as it is drawn under a trait: the same table, or for a snowy look a copy with snow voxels in
-- front of its blocks (VoxelGrid keeps the first). What it pays and how tough it is come from the plain toy.
function Traits.dress(toy: any, traitId: string?): any
	local trait = Traits.get(traitId)
	if not (trait and trait.look.snow) then
		return toy
	end
	if not dressed[toy] then
		dressed[toy] = snowy(toy)
	end
	return dressed[toy]
end

return Traits
