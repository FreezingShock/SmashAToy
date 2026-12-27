-- The one label of the game: a block-cut pixel tag with the thing's icon, its word and, when there is one,
-- its number in a dark socket. Rarity, trait, size, machine bonus, firsts, names and shop badges are all
-- kinds of it, so a change here reaches every screen (docs/reference/ui.md, "Labels").
--
--   Tag.new(row, Tag.rarity("Divine"), 22)
--   Tag.new(row, Tag.trait("candied"), 22)
--   local plate, set = Tag.new(row, { tag = "waiting", text = "2 toys waiting" }, 14)
--   Tag.chip({ Size = UDim2.fromOffset(22, 22), Parent = button }, C.red, { text = "2" }) -- a set size
--   set({ tag = "waiting", text = "No toys waiting", color = Theme.Faces.grey[1] })
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local Icons = require(script.Parent.Icons)
local Pixel = require(script.Parent.Pixel)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Tag = {}

export type Spec = {
	tag: string?, -- a name in KINDS
	text: string, -- empty for the picture alone
	value: string?, -- a number or odds, in the socket on the right
	color: Color3?, -- instead of the kind's
	icon: string?, -- instead of the kind's
	theme: string?, -- a name in THEMES
	sparkle: boolean?,
	upper: boolean?, -- false keeps the words as written
}

-- what each kind looks like when the spec says nothing else
local KINDS: { [string]: { color: Color3, icon: string?, sparkle: boolean? } } = {
	plain = { color = C.window },
	job = { color = C.gold, icon = "coin" },
	rarity = { color = C.blue },
	tier = { color = C.blue }, -- of a weapon or gear (Shared/Tiers)
	trait = { color = C.pink },
	size = { color = C.blue },
	machine = { color = C.gold, icon = "machine" },
	new = { color = C.green, icon = "book", sparkle = true },
	first = { color = C.pink, icon = "trophy", sparkle = true },
	double = { color = Theme.Faces.violet[1], icon = "double", sparkle = true },
	worth = { color = C.gold, icon = "coin" },
	team = { color = C.green, icon = "friends", sparkle = true },
	waiting = { color = C.blue, icon = "toys" },
	best = { color = C.gold, icon = "trophy", sparkle = true },
	boost = { color = Theme.Faces.cyan[3], icon = "timer" },
	deal = { color = Theme.Faces.pink[3], icon = "deal", sparkle = true },
	soon = { color = C.gold, icon = "lock" },
	tool = { color = C.gold }, -- the one in hand, on the hotbar
	paid = { color = C.gold }, -- what something gave or took
	-- a player's own (Shared/PlayerTag)
	owner = { color = Theme.hex("FFB81E"), icon = "key" },
	rebirth = { color = Theme.hex("8A5CFF"), icon = "star" },
	premium = { color = Theme.hex("4CC8F0"), icon = "gem", sparkle = true },
}

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

function Tag.rarity(name: string): Spec
	local info = Rarity.Info[name]
	return { tag = "rarity", text = name, color = rgb(info.trim), icon = ("shard_" .. string.lower(name)) }
end

-- a rarity with the chance the thing came with: "LEGENDARY 1 in 2,400"
function Tag.odds(rarity: string, chance: number): Spec
	local spec = Tag.rarity(rarity)
	spec.value = Pool.oneIn(chance)
	return spec
end

local function extra(kind: string, key: string, info: any): Spec
	return { tag = kind, text = info.name, value = Pool.oneIn(1 / info.oneIn), color = rgb(info.color), icon = `{kind}_{key}`,
		theme = `{kind}_{key}` }
end

-- nil for a toy without one, so callers can pass whatever the toy carries
function Tag.trait(id: string?): Spec?
	local info = Traits.get(id)
	return if info then extra("trait", id :: string, info) else nil
end

function Tag.size(id: string?): Spec?
	local info = Traits.size(id)
	return if info then extra("size", id :: string, info) else nil
end

-- Custom labels: one for a character's job, each with its own theme above (skill make-label)
local JOBS: { [string]: { text: string, color: string, icon: string } } = {
	parts_buyer = { text = "Parts buyer", color = "FFC21E", icon = "coin" },
	scrap_dealer = { text = "Scrap dealer", color = "FF9A2E", icon = "scrap" },
	tool_shop = { text = "Tool shop", color = "FF5A4A", icon = "hammer" },
	bag_shop = { text = "Bag shop", color = "3CC8F0", icon = "bag" },
}

function Tag.job(id: string): Spec
	local job = JOBS[id]
	return { tag = "job", text = job.text, color = Theme.hex(job.color), icon = job.icon, theme = `job_{id}` }
end

-- white words on every color, so the outline does the reading; the socket's words take the color
local function shades(color: Color3): (Color3, Color3, Color3)
	return color, color:Lerp(C.text, 0.55), color:Lerp(C.ink, 0.45)
end

-- a plus of five blocks
local function sparkle(parent: Instance, position: UDim2, block: number)
	for _, spot in { { 0, 0 }, { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
		Ui.box({ Name = "Sparkle", AnchorPoint = Vector2.new(0.5, 0.5), Position = position + UDim2.fromOffset(spot[1] * block, spot[2] * block),
			Size = UDim2.fromOffset(block, block), BackgroundColor3 = C.text, ZIndex = 3, Parent = parent }, 0)
	end
end

-- Every trait and size has its own face colors and its own pixel trim: drips, icicles, flames and so on
-- along the edge, where the words can never cover them. A stamp's rows are blocks ("X" drawn), `at` are
-- the places along the tag, and it hangs from the bottom edge unless `top`.
type Stamp = { rows: { string }, at: { number }, color: string, top: boolean? }
type Theme_ = { colors: { string }, across: boolean?, stamps: { Stamp } }

local DRIP = { "XXXX", ".XX.", ".XX." }
local BEAD = { "XXX", ".X." }
local SPIKE = { "XXX", ".X.", ".X." }
local STAR = { ".X.", "XXX", ".X." }
local GEM = { "XXXXX", ".XXX.", "..X.." }

-- sizes are measured: ruler ticks, closer together the smaller the toy
local function ruler(colors: { string }, at: { number }, tall: number): Theme_
	return { colors = colors, stamps = { { rows = table.create(tall, "X"), at = at, color = "FFFFFF" } } }
end

local THEMES: { [string]: Theme_ } = {
	trait_poisonous = { colors = { "8CF03C", "4FB81E" }, stamps = {
		{ rows = DRIP, at = { 0.2, 0.72 }, color = "6FDC28" },
		{ rows = BEAD, at = { 0.46, 0.9 }, color = "B45CFF" } } },
	trait_zombified = { colors = { "90AE6C", "55663E" }, stamps = {
		{ rows = { "X.X", ".X.", "X.X" }, at = { 0.22, 0.5, 0.78 }, color = "D8E8B0" } } },
	trait_snowcapped = { colors = { "7FC4F2", "3F86C8" }, stamps = {
		{ rows = { "..XXX...", "XXXXXXXX" }, at = { 0.16, 0.5, 0.84 }, color = "FFFFFF", top = true },
		{ rows = BEAD, at = { 0.28, 0.6, 0.92 }, color = "FFFFFF" } } },
	trait_frozen = { colors = { "96E4FF", "2E9AD8" }, stamps = {
		{ rows = SPIKE, at = { 0.16, 0.5, 0.84 }, color = "FFFFFF" },
		{ rows = BEAD, at = { 0.33, 0.67 }, color = "9CE8FF" } } },
	trait_candied = { colors = { "FF8CC8", "F25AAA" }, stamps = {
		{ rows = { "XXXX", ".XX." }, at = { 0.14, 0.38, 0.62, 0.86 }, color = "FFFFFF" },
		{ rows = { "XXXX", ".XX." }, at = { 0.26, 0.5, 0.74 }, color = "7CF0FF" } } },
	trait_fiery = { colors = { "D8301A", "FF8A1E" }, stamps = {
		{ rows = { "..X..", ".XX..", "XXXXX" }, at = { 0.2, 0.55, 0.88 }, color = "FF9A20", top = true },
		{ rows = { ".X.", "XXX" }, at = { 0.38, 0.72 }, color = "FFE040", top = true } } },
	trait_electric = { colors = { "F2D21C", "B08800" }, stamps = {
		{ rows = { "..XX", ".XX.", "XXXX", ".XX.", "XX.." }, at = { 0.06 }, color = "FFFFFF", top = true },
		{ rows = { "..XX", ".XX.", "XXXX", ".XX.", "XX.." }, at = { 0.94 }, color = "FFFFFF" } } },
	trait_shadow = { colors = { "6A3CC8", "241048" }, stamps = {
		{ rows = { "XXXXX", ".X.X.", ".X..." }, at = { 0.24, 0.74 }, color = "7A48E0" },
		{ rows = { "XXX", "..X" }, at = { 0.5 }, color = "4A2890" } } },
	trait_golden = { colors = { "D88C00", "FFD93A", "FFF2A8", "FFC21E", "D88C00" }, across = true, stamps = {
		{ rows = STAR, at = { 0.96 }, color = "FFFFFF", top = true },
		{ rows = STAR, at = { 0.08 }, color = "FFF2A8" },
		{ rows = { "XXXXXX", ".XXXX." }, at = { 0.55 }, color = "FFC21E" } } },
	trait_emerald = { colors = { "34F088", "08804A" }, stamps = {
		{ rows = GEM, at = { 0.22, 0.5, 0.78 }, color = "6CFFB0" } } },
	trait_diamond = { colors = { "3CC0E0", "BCF4FF", "58AEFF", "C8F8FF" }, across = true, stamps = {
		{ rows = GEM, at = { 0.5 }, color = "DCFCFF" },
		{ rows = STAR, at = { 0.04, 0.96 }, color = "FFFFFF", top = true },
		{ rows = STAR, at = { 0.24, 0.76 }, color = "8CE8FF" } } },
	trait_rainbow = { colors = { "FF4040", "FF9A20", "FFE030", "40D848", "30B8FF", "8858FF", "FF50D0" }, across = true, stamps = {
		{ rows = { "XXX", "XXX" }, at = { 0.08 }, color = "FF4040" },
		{ rows = { "XXX", "XXX", "XXX" }, at = { 0.22 }, color = "FF9A20" },
		{ rows = { "XXX", "XXX" }, at = { 0.36 }, color = "FFE030" },
		{ rows = { "XXX", "XXX", "XXX" }, at = { 0.5 }, color = "40D848" },
		{ rows = { "XXX", "XXX" }, at = { 0.64 }, color = "30B8FF" },
		{ rows = { "XXX", "XXX", "XXX" }, at = { 0.78 }, color = "8858FF" },
		{ rows = { "XXX", "XXX" }, at = { 0.92 }, color = "FF50D0" } } },
	trait_galaxy = { colors = { "1C0C48", "5A24A8", "B44CD0", "33166E" }, across = true, stamps = {
		{ rows = STAR, at = { 0.04, 0.6 }, color = "FFFFFF", top = true },
		{ rows = STAR, at = { 0.3, 0.92 }, color = "8CE8FF" },
		{ rows = { "XX", "XX" }, at = { 0.18, 0.52, 0.74 }, color = "FF9CE8" } } },
	trait_wooden = { colors = { "D89A58", "8A5228" }, stamps = {
		{ rows = { "XXXXXX", ".XX..." }, at = { 0.2, 0.66 }, color = "6A3C1C" },
		{ rows = { ".XX", "XXX", "XX." }, at = { 0.42, 0.93 }, color = "8CE048", top = true } } },
	trait_rusty = { colors = { "E8803C", "7A3418" }, stamps = {
		{ rows = { "XX", "XX" }, at = { 0.05, 0.95 }, color = "C8D0DC", top = true },
		{ rows = { "XXXXX", ".XXX.", "..X.." }, at = { 0.24, 0.7 }, color = "5A2412" },
		{ rows = BEAD, at = { 0.48 }, color = "7CC8B4" } } },
	trait_inked = { colors = { "F4F2E8", "A8A8B4" }, stamps = {
		{ rows = { "XXXXX", ".XXX.", "..X..", "..X.." }, at = { 0.2, 0.68 }, color = "2A2A38" },
		{ rows = { "XXX", ".X." }, at = { 0.44, 0.9 }, color = "2A2A38" } } },
	trait_chrome = { colors = { "7C88A4", "E8F0FF", "98A6C4", "F8FCFF", "7C88A4" }, across = true, stamps = {
		{ rows = { "XXXXXXXX" }, at = { 0.5 }, color = "C8D6F0" },
		{ rows = STAR, at = { 0.06, 0.8 }, color = "FFFFFF", top = true } } },
	trait_ruby = { colors = { "FF4A74", "98082E" }, stamps = {
		{ rows = { ".XXX.", "XXXXX", ".XXX.", "..X.." }, at = { 0.22, 0.78 }, color = "FF7A9C" },
		{ rows = STAR, at = { 0.5 }, color = "FFD0DC" } } },
	trait_glitched = { colors = { "FF2896", "3A2278", "14C8E0", "3A2278", "FF2896" }, across = true, stamps = {
		{ rows = { "XXXXXX", "..XXXX" }, at = { 0.12, 0.7 }, color = "14ECFF", top = true },
		{ rows = { "XXXX", "XX.." }, at = { 0.32, 0.9 }, color = "82FF46" },
		{ rows = { "XX" }, at = { 0.54 }, color = "FF4AA8" } } },
	trait_aurora = { colors = { "0C3C70", "18C890", "5AF0B0", "3080E8", "7A38C8" }, across = true, stamps = {
		{ rows = { "X", "X", "X" }, at = { 0.12, 0.2, 0.28 }, color = "7CFFC4", top = true },
		{ rows = { "X", "X" }, at = { 0.62, 0.7, 0.78 }, color = "B07CFF", top = true },
		{ rows = STAR, at = { 0.46, 0.95 }, color = "E8FFF4" } } },
	trait_celestial = { colors = { "D89A20", "FFF4D0", "FFFFFF", "FFF4D0", "D89A20" }, across = true, stamps = {
		{ rows = { ".XXXXX.", "X.....X" }, at = { 0.5 }, color = "FFD040", top = true },
		{ rows = { "XX...", "XXXX.", ".XXXX" }, at = { 0.03 }, color = "FFFFFF", top = true },
		{ rows = { "...XX", ".XXXX", "XXXX." }, at = { 0.97 }, color = "FFFFFF", top = true },
		{ rows = STAR, at = { 0.24, 0.76 }, color = "FFE070" } } },
	-- a buyer's plate: banded gold with coins stacked along the edges
	job_parts_buyer = { colors = { "A85E00", "F2A900", "FFDA55", "F2A900", "A85E00" }, across = true, stamps = {
		{ rows = { ".XXX.", "XXXXX", "XXXXX", ".XXX." }, at = { 0.14, 0.86 }, color = "FFD93A" },
		{ rows = { ".....", "..X..", "..X..", "....." }, at = { 0.14, 0.86 }, color = "9A5A00" },
		{ rows = { ".XXX.", "XXXXX", ".XXX." }, at = { 0.5 }, color = "FFB81E" },
		{ rows = { ".....", "..X..", "....." }, at = { 0.5 }, color = "FFF2A8" },
		{ rows = STAR, at = { 0.3, 0.97 }, color = "FFFFFF", top = true } } },
	-- scrap: rusty iron with bolts and offcuts
	job_scrap_dealer = { colors = { "6E3410", "C8641E", "F09038", "C8641E", "6E3410" }, across = true, stamps = {
		{ rows = { ".XXX.", "XXXXX", "XXXXX", ".XXX." }, at = { 0.14, 0.86 }, color = "B8C0CC" },
		{ rows = { ".....", "..X..", "..X..", "....." }, at = { 0.14, 0.86 }, color = "4A5260" },
		{ rows = { "XXXX.", ".XXXX" }, at = { 0.5 }, color = "8A94A4" },
		{ rows = BEAD, at = { 0.32, 0.68 }, color = "FFD080", top = true } } },
	-- tools: red paint over a row of hammer heads
	job_tool_shop = { colors = { "8C1424", "D83040", "FF6A50", "D83040", "8C1424" }, across = true, stamps = {
		{ rows = { "XXXXX", "XXXXX", "..X..", "..X.." }, at = { 0.14, 0.5, 0.86 }, color = "C8D0DC" },
		{ rows = { ".....", ".....", "..X..", "..X.." }, at = { 0.14, 0.5, 0.86 }, color = "B07840" },
		{ rows = STAR, at = { 0.32, 0.97 }, color = "FFE070", top = true } } },
	-- bags: bright canvas with little packs hanging off it
	job_bag_shop = { colors = { "0C5C8C", "1C9CD0", "5CE0F8", "1C9CD0", "0C5C8C" }, across = true, stamps = {
		{ rows = { ".X.X.", "XXXXX", "XXXXX", "XXXXX" }, at = { 0.14, 0.5, 0.86 }, color = "FF8CC8" },
		{ rows = { ".....", ".....", ".XXX.", "....." }, at = { 0.14, 0.5, 0.86 }, color = "FFFFFF" },
		{ rows = STAR, at = { 0.32, 0.97 }, color = "FFFFFF", top = true } } },
	-- whoever owns the game: royal pink and gold under a crown
	owner = { colors = { "8E1470", "F0389C", "FFB03C", "F0389C", "8E1470" }, across = true, stamps = {
		{ rows = { "X..X..X", "XX.X.XX", "XXXXXXX" }, at = { 0.5 }, color = "FFD93A", top = true },
		{ rows = STAR, at = { 0.04, 0.96 }, color = "FFF2A8" } } },
	-- Roblox's paying members: cut ice with glints
	premium = { colors = { "0E5C9C", "38B8F0", "D8F8FF", "38B8F0", "0E5C9C" }, across = true, stamps = {
		{ rows = GEM, at = { 0.5 }, color = "B8F4FF" } } },
	-- rebirths: the night sky of the rebirth area
	rebirth = { colors = { "1A0E48", "5230C0", "9A5CFF", "5230C0", "1A0E48" }, across = true, stamps = {
		{ rows = STAR, at = { 0.06 }, color = "8CE8FF", top = true },
		{ rows = STAR, at = { 0.94 }, color = "FFE070" } } },
	size_tiny = ruler({ "70F0C8", "28A882" }, { 0.08, 0.18, 0.29, 0.39, 0.5, 0.61, 0.71, 0.82, 0.92 }, 1),
	size_small = ruler({ "A8D4FF", "5A8CD0" }, { 0.1, 0.26, 0.42, 0.58, 0.74, 0.9 }, 1),
	size_large = ruler({ "FFD678", "CC9428" }, { 0.12, 0.31, 0.5, 0.69, 0.88 }, 2),
	size_huge = ruler({ "FF9646", "C25410" }, { 0.14, 0.38, 0.62, 0.86 }, 2),
	size_colossal = ruler({ "FF505A", "A01428" }, { 0.18, 0.5, 0.82 }, 3),
}

local function hex(colors: { string }): ColorSequence
	local keys = {}
	for i, color in colors do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), Theme.hex(color)))
	end
	return ColorSequence.new(keys)
end

-- each run of blocks gets an ink edge behind it, so the trim reads on any background
local function stamp(parent: Instance, mark: Stamp, block: number)
	local function bar(name: string, position: UDim2, size: UDim2, color: Color3, layer: number)
		Ui.box({ Name = name, Position = position, Size = size, BackgroundColor3 = color, ZIndex = layer, Parent = parent }, 0)
	end
	for _, x in mark.at do
		for down, line in mark.rows do
			local y = if mark.top then (down - #mark.rows) * block else (down - 2) * block
			for first, run in string.gmatch(line, "()(X+)") do
				local left = math.floor((tonumber(first) :: number - 1 - #line / 2) * block)
				local at = UDim2.new(x, left, if mark.top then 0 else 1, y)
				bar("Edge", at - UDim2.fromOffset(2, 2), UDim2.fromOffset(#run * block + 4, block + 4), C.ink, 1)
				bar("Bit", at, UDim2.fromOffset(#run * block, block), Theme.hex(mark.color), 2)
			end
		end
	end
end

-- The raised block plate every label is made of: an ink edge, a light rim, and a face with a dark lip along
-- the bottom and a light along the top. `lifted` is how far the face sits in from the ink, on each side.
local function body(plate: Frame, block: number, lifted: number)
	Pixel.box({ Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = plate }, C.ink, block)
	local _, rim = Pixel.box({ Position = UDim2.fromOffset(block, block), Size = UDim2.new(1, -block * 2, 1, -block * 2), ZIndex = 1,
		Parent = plate }, C.text, block, { 1 })
	local inset = block + lifted
	local face = Ui.box({ Name = "Face", Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2),
		BackgroundColor3 = C.window, Parent = plate }, 0)
	local paint = Ui.make("UIGradient", { Enabled = false, Parent = face })
	local thick = math.max(1, math.min(block, lifted + 1))
	local lip = Ui.box({ Name = "Lip", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, thick),
		Parent = face }, 0)
	-- a light along the top, so the face reads as a raised plate
	local shine = Ui.box({ Name = "Shine", Size = UDim2.new(1, 0, 0, thick), BackgroundTransparency = 0.45, Parent = face }, 0)
	return rim, face, paint, lip, shine
end

export type Chip = {
	text: string?,
	textSize: number?,
	textColor: Color3?,
	font: Font?,
	name: string?, -- of the words' label
	sparkle: boolean?,
	thin: boolean?, -- a narrow frame, where the words need the room (a price, a count)
	edge: Color3?, -- of the rim, instead of the color's own light one
	bare: boolean?, -- no ink round the words: dark ones, or one of many (every outline costs a draw)
}

-- A label of a set size, for a count, a step, a sticker or a price: the same plate as Tag.new, thinner
-- the smaller it is. `props` place it (its Size height in pixels picks the thickness). Returns it, the
-- words' label, and a setter for its color (and, when given, its rim).
function Tag.chip(props: { [string]: any }, color: Color3, chip: Chip?): (Frame, TextLabel?, (Color3, Color3?) -> ())
	local root = Ui.clear(props)
	local tall = root.Size.Y.Offset
	local said = chip or {}
	local block = if tall >= 30 then 3 elseif tall >= 19 then 2 else 1
	local lifted = if tall >= 19 then block else 1
	if said.thin then
		block, lifted = if tall >= 24 then 2 else 1, 1
	end
	-- the shape lies under whatever the caller puts on it
	local plate = Ui.clear({ Name = "Shape", Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = root })
	local rim, face, _, lip, shine = body(plate, block, lifted)
	local function set(new: Color3, edge: Color3?)
		local base, light, dark = shades(new)
		rim(edge or light)
		face.BackgroundColor3, lip.BackgroundColor3, shine.BackgroundColor3 = base, dark, light
	end
	set(color, said.edge)
	local label: TextLabel? = nil
	if said.text then -- a price well has its own words, and every outline costs a draw
		label = Ui.text({ Name = said.name or "Word", Size = UDim2.fromScale(1, 1), TextWrapped = false, ZIndex = 2,
			FontFace = said.font or Theme.Fonts.button, TextSize = said.textSize or math.max(9, math.floor(tall * 0.62)),
			TextColor3 = said.textColor or C.text, Text = said.text, Parent = root })
		if not said.bare then
			Theme.outline(label :: TextLabel, nil, 0.14)
		end
	end
	if said.sparkle then
		local spot = Ui.clear({ Name = "Deco", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = root })
		sparkle(spot, UDim2.new(1, -block, 0, block), block)
	end
	return root, label :: any, set
end

-- The one price plate: every button, menu, prompt and sign writes its price on this. A dark face in a gold
-- frame with a light along its top and a stud in each corner; `rim` turns the frame another color (grey while
-- the coins are short). The words and the coin are the caller's, laid on top (src/client/Amount.luau).
local GOLD, GOLD_LIGHT, GOLD_DEEP = Theme.hex("FFC21E"), Theme.hex("FFF0A0"), Theme.hex("A85E00")

function Tag.price(props: { [string]: any }): (Frame, (Color3?) -> ())
	local root = Ui.clear(props)
	-- a plate that takes its height from its button is about this tall
	local tall = if root.Size.Y.Scale == 0 then root.Size.Y.Offset else 30
	local block = if tall >= 44 then 3 elseif tall >= 22 then 2 else 1
	local plate = Ui.clear({ Name = "Shape", Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = root })
	Pixel.box({ Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = plate }, C.ink, block)
	local _, frame = Pixel.box({ Position = UDim2.fromOffset(block, block), Size = UDim2.new(1, -block * 2, 1, -block * 2), ZIndex = 1,
		Parent = plate }, GOLD, block, { 1 })
	local glint = Ui.box({ Name = "Glint", Position = UDim2.fromOffset(block * 2, block), Size = UDim2.new(1, -block * 4, 0, block),
		BackgroundColor3 = GOLD_LIGHT, Parent = plate }, 0)
	local shade = Ui.box({ Name = "Shade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, block * 2, 1, -block),
		Size = UDim2.new(1, -block * 4, 0, block), BackgroundColor3 = GOLD_DEEP, Parent = plate }, 0)
	local face = Ui.box({ Name = "Face", Position = UDim2.fromOffset(block * 2, block * 2), Size = UDim2.new(1, -block * 4, 1, -block * 4),
		BackgroundColor3 = C.text, Parent = plate }, 0)
	Theme.gradient(face, { Theme.hex("120A26"), Theme.hex("3D2270") }, 90)
	local studs = {}
	for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		table.insert(studs, Ui.box({ Name = "Stud", AnchorPoint = corner, Position = UDim2.fromScale(corner.X, corner.Y),
			Size = UDim2.fromOffset(block, block), BackgroundColor3 = GOLD_LIGHT, Parent = face }, 0))
	end
	return root, function(rim: Color3?)
		local base, light, deep = GOLD, GOLD_LIGHT, GOLD_DEEP
		if rim then
			base, light, deep = shades(rim)
		end
		frame(base)
		glint.BackgroundColor3, shade.BackgroundColor3 = light, deep
		for _, stud in studs do
			stud.BackgroundColor3 = light
		end
	end
end

-- Returns the tag (which grows with its words) and a setter that redraws it for another spec.
function Tag.new(parent: Instance, spec: Spec?, size: number, height: number?): (Frame, (Spec) -> ())
	local tall = height or size + 14
	local block = if tall >= 30 then 3 else 2
	local root = Ui.clear({ Name = "Tag", Size = UDim2.fromOffset(0, tall), Parent = parent })
	-- the shape is its own layer, so the row's list does not place it too
	local plate = Ui.clear({ Name = "Shape", Size = UDim2.fromScale(1, 1), Parent = root })
	local rim, face, paint, lip, shine = body(plate, block, block)
	local deco = Ui.clear({ Name = "Deco", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = root })

	local row = Ui.clear({ Name = "Hug", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 4, Parent = root })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, math.max(3, math.floor(size / 4))), Parent = row })
	local pad = Ui.make("UIPadding", { Parent = row })
	local label = Ui.text({ Name = "Word", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		FontFace = Theme.Fonts.button, TextSize = size, LayoutOrder = 2, Parent = row })
	Theme.outline(label, nil, 0.14)
	local socket = Ui.box({ Name = "Socket", Size = UDim2.fromOffset(0, tall - block * 4), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.ink, LayoutOrder = 3, Visible = false, Parent = row }, 0)
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, block * 2), PaddingRight = UDim.new(0, block * 2), Parent = socket })
	local value = Ui.text({ Name = "Value", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		FontFace = Theme.Fonts.value, TextSize = math.max(9, math.floor(size * 0.85)), Parent = socket })

	-- the deco reaches past the shape, so the width comes from the words, not AutomaticSize
	Ui.hug(root, row, tall)

	local icon: GuiObject? = nil
	local shownIcon: string? = nil

	local function set(new: Spec)
		local kind = KINDS[new.tag or "plain"] or KINDS.plain
		local base, light, dark = shades(new.color or kind.color)
		rim(light)
		local theme = if new.theme then THEMES[new.theme] else nil
		face.BackgroundColor3 = if theme then C.text else base
		paint.Enabled = theme ~= nil
		if theme then
			paint.Color, paint.Rotation = hex(theme.colors), if theme.across then 0 else 90
		end
		lip.BackgroundColor3 = dark
		shine.BackgroundColor3 = light
		-- a plain tag holds a name; the others are small labels
		label.FontFace = if new.tag then Theme.Fonts.button else Theme.Fonts.name
		label.Text = if new.upper == false then new.text else string.upper(new.text)
		label.Visible = new.text ~= ""
		socket.Visible = new.value ~= nil
		value.Text = if new.value then string.upper(new.value) else ""
		value.TextColor3 = light

		local name = new.icon or kind.icon
		if name ~= shownIcon then
			if icon then
				icon:Destroy()
				icon = nil
			end
			shownIcon = name
			if name and Icons.ready(name) then
				-- a little taller than the face, so the picture reads at phone sizes
				local picture = Icons.new(name, tall - block, row)
				picture.LayoutOrder = 1
				icon = picture
			end
		end
		-- the same room at both ends, so the picture and words sit in the middle of the face
		pad.PaddingLeft = UDim.new(0, if icon then block * 2 else block * 2 + 5)
		pad.PaddingRight = UDim.new(0, if new.value then block * 2 elseif icon then block * 2 + 2 else block * 2 + 5)

		for _, child in deco:GetChildren() do
			child:Destroy()
		end
		if theme then
			for _, mark in theme.stamps do
				stamp(deco, mark, if tall >= 22 then block + 1 else block)
			end
		end
		if new.sparkle or (new.sparkle == nil and kind.sparkle) then
			sparkle(deco, UDim2.new(1, -block, 0, block), block)
		end
	end
	if spec then
		set(spec)
	end
	return root, set
end

-- The floating name over a toy in the world (Shared/Aura.sign makes the billboard): its plain words are
-- swapped here for the trait and size labels, one a line, scaled with the billboard.
local LINE, SIZE = 28, 16
local SIGN_WIDTH = 130

function Tag.sign(gui: BillboardGui)
	if gui:FindFirstChild("Tags") then
		return
	end
	local specs = {}
	local size, trait = Tag.size(gui:GetAttribute("Size")), Tag.trait(gui:GetAttribute("Trait"))
	if size then
		table.insert(specs, size)
	end
	if trait then
		table.insert(specs, trait)
	end
	local tall = #specs * LINE
	if tall == 0 then
		return
	end
	local holder = Ui.clear({ Name = "Tags", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(SIGN_WIDTH, tall), Parent = gui })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 2), Parent = holder })
	local tags: { Frame } = {}
	for i, spec in specs do
		spec.value = nil
		local tag = Tag.new(holder, spec, SIZE, LINE - 2)
		tag.LayoutOrder = i
		table.insert(tags, tag)
	end
	local scale = Ui.make("UIScale", { Scale = 1, Parent = holder })
	-- a long word shrinks its label rather than lie over the toy next to it
	local function fit()
		local room = gui.AbsoluteSize
		if room.Y > 0 then
			local widest = 1
			for _, tag in tags do
				widest = math.max(widest, tag.Size.X.Offset)
			end
			scale.Scale = math.min(room.Y / tall, room.X / widest)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	for _, tag in tags do
		tag:GetPropertyChangedSignal("Size"):Connect(fit)
	end
	fit()
	local words = gui:FindFirstChildOfClass("TextLabel")
	if words then
		words.Visible = false
	end
end

-- A character's overhead name (server/Npcs, a billboard sized in studs): the plain job line under the
-- name is swapped for its custom label, scaled with the billboard.
function Tag.plate(gui: BillboardGui, id: string)
	local words = gui:FindFirstChild("Title") :: TextLabel?
	if not words or gui:FindFirstChild("Job") then
		return
	end
	local holder = Ui.clear({ Name = "Job", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.82),
		Size = UDim2.fromOffset(SIGN_WIDTH, LINE), Parent = gui })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
		Parent = holder })
	Tag.new(holder, Tag.job(id), SIZE, LINE - 4)
	local scale = Ui.make("UIScale", { Scale = 1, Parent = holder })
	local function fit()
		if gui.AbsoluteSize.Y > 0 then
			scale.Scale = gui.AbsoluteSize.Y * words.Size.Y.Scale / LINE
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	words.Visible = false
end

return Tag
