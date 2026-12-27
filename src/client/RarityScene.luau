-- What stands on a tall card for its rarity, on top of what RarityDress gives a plate: a drawn crest on its top
-- edge and a moving scene behind its words. Each of the fifteen has its own, and each is fuller than the last:
--   Common bare stone · Uncommon sprouts, leaves · Rare crystals, light shafts · Epic a charged crystal, lightning
--   Legendary a crown, falling gold · Mythic a horned crown, magic waves · Divine wings and a halo, clouds
--   Astral a great star, constellations · Primal a burning edge, flames · Abyssal a crashing wave, bubbles
--   Eternal an hourglass, meshing brass gears · Paradox a split cube, turning tiles · Infinite a running loop, a tunnel
--   Cosmic a ringed planet with moons, a galaxy · Singularity a black hole which pulls the card's own light in
--
-- RarityDress draws it for a look with `scene`. With "Reduce flashing" or reduced motion it stands still. A phone
-- gets about half the blocks, and "Particles" thins them everywhere.
local Settings = require(script.Parent.Settings)
local Shine = require(script.Parent.Shine)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local RarityScene = {}

export type Stage = {
	back: Frame, -- behind the card
	face: Frame, -- over the card's face, under its words
	front: Frame, -- on the card's edge
	width: number,
	height: number,
	top: number, -- where the scene starts: under the card's title band
	middle: Vector2, -- what the scene turns round: the toy's picture
	compact: boolean,
	color: Color3,
	band: Frame, -- the card's window, whose title band the rarest also paint
	move: (step: (now: number) -> ()) -> (),
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- three colors a rarity past Divine wears round its frame and in its scene
local PALETTE: { [number]: { Color3 } } = {
	[8] = { rgb(255, 232, 140), rgb(255, 255, 255), rgb(120, 130, 255) },
	[9] = { rgb(255, 70, 48), rgb(255, 160, 40), rgb(255, 232, 120) },
	[10] = { rgb(0, 214, 178), rgb(20, 110, 220), rgb(170, 255, 240) },
	[11] = { rgb(214, 164, 92), rgb(94, 200, 170), rgb(255, 240, 210) },
	[12] = { rgb(255, 255, 255), rgb(40, 34, 70), rgb(160, 120, 255) },
	[13] = { rgb(170, 120, 255), rgb(255, 94, 122), rgb(80, 220, 255) },
	[14] = { rgb(127, 168, 255), rgb(200, 90, 255), rgb(255, 170, 230) },
	[15] = { rgb(255, 150, 24), rgb(255, 240, 170), rgb(255, 60, 90) },
}

-- and its card's face, from the top left down: dark, for the words
local FACE: { [number]: { Color3 } } = {
	[8] = { rgb(64, 58, 122), rgb(22, 20, 58), rgb(84, 70, 60) },
	[9] = { rgb(104, 18, 14), rgb(46, 8, 14), rgb(140, 54, 12) },
	[10] = { rgb(4, 82, 88), rgb(8, 28, 78), rgb(0, 58, 70) },
	[11] = { rgb(92, 58, 28), rgb(38, 24, 18), rgb(20, 78, 68) },
	[12] = { rgb(66, 56, 100), rgb(24, 20, 46), rgb(84, 70, 124) },
	[13] = { rgb(70, 42, 128), rgb(112, 30, 64), rgb(18, 78, 112) },
	[14] = { rgb(34, 48, 124), rgb(78, 26, 122), rgb(122, 50, 104) },
	[15] = { rgb(96, 40, 8), rgb(12, 5, 16), rgb(116, 16, 38) },
}

-- the frame's colors, in a ring so that they can go round without a seam; nil up to Divine
function RarityScene.palette(tier: number): { Color3 }?
	return PALETTE[tier]
end

-- a number from 0 to 1 that looks random and is the same every time
local function scatter(i: number, salt: number): number
	return (i * 0.6180339 + salt * 0.3819 + (i * i * salt) * 0.0137) % 1
end

-- c the rarity's color, l lighter, d darker, k ink, w white, g gold, a and b its other two colors
local CREST: { [number]: { string } } = {
	[2] = {
		"....l.....l....",
		"...lcl...lcl...",
		".l..cc.l.cc..l.",
		".cl..dcccd..lc.",
		"..ccdddcdddcc..",
	},
	[3] = {
		"......ww......",
		"..l..wlcd..l..",
		".wcd.wlcd.wcd.",
		".wcd.wlcd.wcdl",
		"lwcdlwlcdlwcdc",
		"cccddccccddccd",
	},
	[4] = {
		".......ww.......",
		"......wllc......",
		"..l...wlcc...l..",
		".wcd..wlcd..wcd.",
		".wcdl.wlcd.lwcd.",
		"lwcdcwwlcddlwcdd",
		"dccddcclccddccdd",
	},
	[5] = {
		"........ll........",
		".l......cc......l.",
		".c.....lccc.....c.",
		".cc...lccccd...cc.",
		".lcc.lccwwccd.ccd.",
		".lccclccwwccdcccd.",
		".lcwwcccccccdwwcd.",
		".lccccccccccccccd.",
		".dddddddddddddddd.",
	},
	[6] = {
		"w..................w",
		"wl.......ww.......lw",
		".wc.....wllc.....cw.",
		".wcc....wlcd....ccw.",
		"..lcc..wllccd..ccl..",
		"..llccwllwwccdccll..",
		"...lcccccwwccccdd...",
		"...lcwwccccccwwcd...",
		"...lccccccccccccd...",
		"...dddddddddddddd...",
	},
	[7] = {
		".........gggggg.........",
		"........gg....gg........",
		"ww.......gggggg.......ww",
		"lwww................wwwl",
		"clwwww.....ww.....wwwwlc",
		".clwwwww..wllw..wwwwwlc.",
		"..clwwwwwwllllwwwwwwlc..",
		"...cclwwwwlcclwwwwlcc...",
		".....cclwwlcclwwlcc.....",
		".......cccccccccc.......",
	},
	[8] = {
		".............ww.............",
		".............cc.............",
		"......w.....wccw.....w......",
		"......c.....wccc.....c......",
		"..w..ccc...wccccd...ccc..w..",
		"..c.wcccwwwccwwccdddcccd.c..",
		".ccc..cwcccccwwcccccdc..ccc.",
		"..c.....dccccccccccd.....c..",
		"...bb....dcccccccd....bb....",
		"....bbbb.dccdddccd.bbbb.....",
		"......bbbdccd..dccdbb.......",
	},
	[9] = {
		"k........................k",
		"kk..........bb..........kk",
		"dkk........bbbb........kkd",
		".dkk...b...baab...b...kkd.",
		".ddkkkbb..baaaab..bbkkkdd.",
		"..ddkkab.baaccaab.bakkdd..",
		"...ddcaabaaccccaabaacdd...",
		"....dcccacccwwcccacccd....",
		"....ddkwkccckkccckwkdd....",
		".....dckcccckkcccckcd.....",
		"......ddccccccccccdd......",
	},
	[10] = {
		"........bbbb................",
		"......bbwwwwbb..............",
		".....bwwccccwwb.......bb....",
		"....bwccccccccwb....bbwwb...",
		"...bwccccc..cccwb..bwwccwb..",
		"...wccccc.....cw..bwccccccw.",
		"..wcccccc....bb..wccccc..cw.",
		"..wccccccb.....bwccccca.....",
		".wccccccccbbbbbwccccccca..b.",
		"wccccaaccccccccccccaacccbbw.",
		"aaaaaaaaaaaaaaaaaaaaaaaaaaaa",
	},
	[11] = {
		".........gaaaaaaaag.........",
		"..........gwbbbbwg..........",
		"..cc......gwccccwg......cc..",
		".cwwc......gwccwg......cwwc.",
		"cwccwc..cc..gwwg..cc..cwccwc",
		"cwccwcccwwc.gwcg.cwwcccwccwc",
		".cwwcddcccc.gwcg.ccccddcwwc.",
		"..ccd.dddccgwbcwgccddd.dcc..",
		"....dddd.dgwbccbwgd.dddd....",
		"........ddgwccccwgdd........",
		".........gaaaaaaaag.........",
	},
	[12] = {
		"............wwbb............",
		"..........wwwwbbbb..........",
		"..bb....wwwwwwbbbbbb....ww..",
		".bbbb.wwwwwwwwbbbbbbbb.wwww.",
		".bbbb.wwwwwggwbggbbbbb.wwww.",
		"..bb..wwwwgwwgbbbgbbbb..ww..",
		"......bbbbbbgbwwgwwwww......",
		"..aa..bbbbbgbbwwgwwwww..aa..",
		".aaaa.bbbbbbbbwwwwwwww.aaaa.",
		"..aa....bbbbgbwwgwww....aa..",
		"..........bbbbwwww..........",
	},
	[13] = {
		"....cccccc..........bbbbbb....",
		"..cclwwwwlcc......bbwwwwwwbb..",
		".cclwccccwlcc....bbwbbbbbbwbb.",
		"clwcc....ccwlc..bbwbb....bbwbb",
		"clwc......ccwlcbbwbb......bwbb",
		"clwc.......ccwwwwbb.......bwbb",
		"clwc......aawwaawwcc......bwbb",
		"clwcc....aawaa..ccwcc....bbwbb",
		".cclwccaawwaa....ccwwccbbwwbb.",
		"..cclwwwwaa........ccwwwwbb...",
		"....aaaaa............ccbbb....",
	},
	[14] = {
		"............cccccc............",
		"..........cclwwlcccc........bb",
		".........clwwllcccccc....bbwwb",
		"........clwllaaacccccd.bbwwbb.",
		"........clllccccaaacccbwwbb...",
		"........cllccccccccbbwwbb.....",
		"........caaacccbbbwwbbdd......",
		"......bbbwwwwwwwwwbbcddd......",
		"...bbbwwwbbbbbbbbccaaddd......",
		"bbwwwbbb.cccaaacccccddd.......",
		"bwbbb......cccccccdddd........",
	},
	[15] = {
		"............aaaaaaaa............",
		".........aaaccccccccaaa.........",
		".......aacccbbbbbbbbcccaa.......",
		"......accbbkkkkkkkkkkbbcca......",
		".....accbkkkkkkkkkkkkkkbcca.....",
		"..aa.accbkkkkkkkkkkkkkkbcca.aa..",
		"aawwwaccbkkkkkkkkkkkkkkbccawwwaa",
		"cawwwwwwwwwwwwwwwwwwwwwwwwwwwwac",
		".ccaaaawwwwwwwwwwwwwwwwwwaaaacc.",
		"....cccccaaaaaaaaaaaaaacccccc...",
		".......ccccccccccccccccccc......",
	},
}

-- a drawing of blocks: each run of one color in a row is one frame
local function draw(parent: Frame, art: { string }, block: number, inks: { [string]: Color3 })
	for y, line in art do
		local x = 1
		while x <= #line do
			local mark = string.sub(line, x, x)
			local stop = x
			while stop < #line and string.sub(line, stop + 1, stop + 1) == mark do
				stop += 1
			end
			if mark ~= "." then
				Ui.box({ Name = "Block", Position = UDim2.fromOffset((x - 1) * block, (y - 1) * block), Size = UDim2.fromOffset((stop - x + 1) * block, block),
					BackgroundColor3 = inks[mark], ZIndex = 2, Parent = parent }, 0)
			end
			x = stop + 1
		end
	end
	-- an ink edge under it all, so that it reads on any background
	for y, line in art do
		local from, to = string.find(line, "[^%.].*[^%.]")
		if not from then
			from = string.find(line, "[^%.]")
			to = from
		end
		local x = from :: number
		while x <= (to :: number) do
			if string.sub(line, x, x) ~= "." then
				local stop = x
				while stop < #line and string.sub(line, stop + 1, stop + 1) ~= "." do
					stop += 1
				end
				Ui.box({ Name = "Edge", Position = UDim2.fromOffset((x - 1) * block - 2, (y - 1) * block - 2), Size = UDim2.fromOffset((stop - x + 1) * block + 4, block + 4),
					BackgroundColor3 = C.ink, ZIndex = 1, Parent = parent }, 0)
				x = stop
			end
			x += 1
		end
	end
end

type Bit = { x: number, y: number, size: number, color: Color3, see: number }

function RarityScene.new(stage: Stage, tier: number)
	local art = CREST[tier]
	if not art then
		return -- a Common's card is bare
	end
	local compact, color = stage.compact, stage.color
	local width, height, top = stage.width, stage.height, stage.top
	-- blocks need no more than 30 steps a second, and a phone's 20; a still card gets its one step
	local every = if compact then 1 / 20 else 1 / 30
	local function move(step: (now: number) -> ())
		local last = -1
		stage.move(function(now)
			if math.abs(now - last) >= every then
				last = now
				step(now)
			end
		end)
	end
	local own = PALETTE[tier] or { color, color:Lerp(C.text, 0.5), color:Lerp(C.ink, 0.4) }
	local light = color:Lerp(C.text, 0.55)
	local unit = if compact then 2 else 4 -- the blocks a scene is made of
	local deep = height - top - unit

	local function many(count: number): number
		return math.max(1, math.ceil(count * (if compact then 0.5 else 1) * Settings.get("particles")))
	end

	-- the crest ----------------------------------------------------------------------
	local block = if compact then (if tier >= 11 then 3 else 2) elseif tier >= 13 then 5 else 4 -- the rarest stand taller
	local wide, high = #art[1] * block, #art * block
	local crest = Ui.clear({ Name = "Crest", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, block), Size = UDim2.fromOffset(wide, high), ZIndex = 9, Parent = stage.front })
	draw(crest, art, block, { c = color, l = light, d = color:Lerp(C.ink, 0.4), k = C.ink, w = C.text, g = C.gold, a = own[2], b = own[3] })
	if tier >= 4 then
		-- it breathes, more the rarer it is
		local rise = math.min(1 + tier // 4, 4)
		move(function(now)
			crest.Position = UDim2.new(0.5, 0, 0, block - math.floor((math.sin(now * 2.2) + 1) * rise / 2 + 0.5) - (if tier >= 7 then 2 else 0))
		end)
	end

	if PALETTE[tier] then
		-- past Divine the title band and the card's face take all three colors, and they flow
		local flow = Ui.box({ Name = "Flow", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 0, top - 10), BackgroundColor3 = C.text, ZIndex = 1, Parent = stage.band }, 0)
		local a, b, c = own[1]:Lerp(C.ink, 0.3), own[2]:Lerp(C.ink, 0.45), own[3]:Lerp(C.ink, 0.4)
		local paint = Ui.make("UIGradient", { Parent = flow })
		move(function(now)
			local at = 0.5 + math.sin(now * 0.8) * 0.32
			paint.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(at, b), ColorSequenceKeypoint.new(1, c) })
		end)
		local tint = Ui.box({ Name = "Tint", Position = UDim2.fromOffset(4, top), Size = UDim2.new(1, -8, 1, -top - 4), BackgroundColor3 = C.text, Parent = stage.face }, 0)
		local face = FACE[tier]
		Ui.make("UIGradient", { Rotation = 70, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, face[1]), ColorSequenceKeypoint.new(0.5, face[2]),
			ColorSequenceKeypoint.new(1, face[3]) }), Parent = tint })
	end
	if tier >= 11 then
		-- gems along the bottom edge, one more a rarity, that light up one after another
		local count = tier - 9
		local gem = if compact then 7 else 12
		for i = 1, count do
			local away = (i - (count + 1) / 2) * gem * 2.4
			local stone = Ui.box({ Name = "Gem", AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, Position = UDim2.new(0.5, away, 1, 0), Parent = stage.front }, 0)
			Ui.border(stone, 2)
			move(function(now)
				local beat = math.max(0, math.sin(now * 3 - math.abs(away) / gem * 0.5))
				local size = gem + math.floor(beat * 2) * 2 + (if away == 0 then 2 else 0)
				stone.Size = UDim2.fromOffset(size, size)
				stone.BackgroundColor3 = own[i % 3 + 1]:Lerp(C.text, beat * 0.6)
			end)
		end
	end

	-- the scene ----------------------------------------------------------------------
	local sky = Ui.clear({ Name = "Scene", Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 1, -top - unit), ClipsDescendants = true, Parent = stage.face })
	-- `count` blocks, each placed by `at` for its number and the time
	local function field(parent: Frame, count: number, at: (i: number, now: number, bit: Bit) -> ())
		local bit: Bit = { x = 0, y = 0, size = 0, color = color, see = 0 }
		local blocks = {}
		for i = 1, count do
			blocks[i] = Ui.box({ Name = "Bit", BorderSizePixel = 0, Parent = parent }, 0)
		end
		move(function(now)
			for i, one in blocks do
				bit.x, bit.y, bit.size, bit.color, bit.see = 0, 0, unit, color, 0
				at(i, now, bit)
				one.Position = UDim2.fromOffset(math.floor(bit.x / 2) * 2, math.floor(bit.y / 2) * 2)
				one.Size = UDim2.fromOffset(bit.size, bit.size)
				one.BackgroundColor3, one.BackgroundTransparency = bit.color, bit.see
			end
		end)
	end
	-- columns that stand on the scene's floor, or hang from its top
	local function columns(name: string, share: number, hang: boolean, colors: ColorSequence, clear: NumberSequence, tall: (i: number, now: number) -> number)
		local step = unit * (if compact then 4 else 3)
		for i = 0, math.ceil(width / step) - 1 do
			local bar = Ui.box({ Name = name, AnchorPoint = Vector2.new(0, if hang then 0 else 1), Position = UDim2.new(0, i * step, if hang then 0 else 1, 0),
				BackgroundColor3 = C.text, Parent = sky }, 0)
			Ui.make("UIGradient", { Rotation = 90, Color = colors, Transparency = clear, Parent = bar })
			move(function(now)
				bar.Size = UDim2.fromOffset(step, math.max(unit, math.floor(tall(i, now) * share * deep / unit) * unit))
			end)
		end
	end
	local function fades(from: number, to: number): NumberSequence
		return NumberSequence.new(from, to)
	end
	local function stars(count: number)
		field(sky, many(count), function(i, now, bit)
			local beat = (now * (0.35 + scatter(i, 3) * 0.4) + scatter(i, 5)) % 1
			bit.x, bit.y = scatter(i, 1) * width, scatter(i, 2) * deep
			bit.color, bit.see = own[i % 3 + 1], 0.15 + math.floor(math.abs(beat - 0.5) * 8) / 5
			bit.size = if i % 5 == 0 then unit * 1.5 else unit
		end)
	end
	-- things that fall, or rise with a negative `speed`
	local function falling(count: number, speed: number, sway: number, size: number)
		field(sky, many(count), function(i, now, bit)
			local at = (now * speed * (0.7 + scatter(i, 4) * 0.6) + scatter(i, 2)) % 1
			bit.x = scatter(i, 1) * width + math.sin(now * 1.4 + i) * sway
			bit.y = at * (deep + 20) - 10
			bit.size = size + (if i % 3 == 0 then unit else 0)
			bit.color, bit.see = own[i % 3 + 1], 0.2 + scatter(i, 6) * 0.3
		end)
	end
	local cx, cy = stage.middle.X, stage.middle.Y - top

	if tier == 2 then
		falling(8, 0.09, 10, unit)
	elseif tier == 3 then
		-- shafts of light through crystal
		for i = 1, 4 do
			local shaft = Ui.box({ Name = "Shaft", Size = UDim2.new(0, width * 0.09, 1, 0), BackgroundColor3 = light, Parent = sky }, 0)
			Ui.make("UIGradient", { Rotation = 90, Transparency = fades(0.55, 1), Parent = shaft })
			move(function(now)
				shaft.Position = UDim2.fromScale((i * 0.27 + now * 0.03) % 1.15 - 0.1, 0)
				shaft.BackgroundTransparency = 0.3 + math.sin(now + i * 2) * 0.2
			end)
		end
		falling(8, -0.07, 4, unit)
	elseif tier == 4 then
		-- two bolts, one after the other; each fades instead of blinking
		for side = 0, 1 do
			local bolt = Ui.clear({ Name = "Bolt", Position = UDim2.fromOffset(if side == 0 then width * 0.44 else width * 0.8, 0), Size = UDim2.fromScale(0.2, 1), Parent = sky })
			local x, parts = 0, {}
			for y = 0, 13 do
				x += if scatter(y + 1, 7 + side) > 0.5 then unit * 2 else -unit * 2
				table.insert(parts, Ui.box({ Name = "Bolt", Position = UDim2.fromOffset(x, y * unit * 3), Size = UDim2.fromOffset(unit * 2, unit * 4),
					BackgroundColor3 = if y % 3 == 0 then C.text else light, Parent = bolt }, 0))
			end
			move(function(now)
				local beat = (now / 2.6 + side * 0.5) % 1
				local see = if beat < 0.12 then 0.9 - beat / 0.12 * 0.7 else math.min(0.2 + (beat - 0.12) * 1.6, 1)
				for _, part in parts do
					part.BackgroundTransparency = see
				end
			end)
		end
		falling(12, -0.12, 6, unit)
	elseif tier == 5 then
		falling(26, 0.13, 5, unit)
		columns("Gold", 0.16, false, ColorSequence.new(light, color), fades(0.35, 0.75), function(i)
			return 0.35 + scatter(i, 3) * 0.65
		end)
	elseif tier == 6 then
		for wave = 1, 2 do
			columns("Wave", 0.5 + wave * 0.16, false, ColorSequence.new(light, color:Lerp(rgb(110, 40, 220), 0.6)), fades(0.55, 0.9), function(i, now)
				return 0.72 + math.sin(i * 0.45 + now * (1.1 + wave * 0.4) + wave * 2) * 0.28
			end)
		end
		falling(18, -0.12, 8, unit)
	elseif tier == 7 then
		for i = 1, 3 do
			local shaft = Ui.box({ Name = "Shaft", Position = UDim2.fromScale(i * 0.3 - 0.15, 0), Size = UDim2.new(0.12, 0, 1, 0), BackgroundColor3 = C.text, Parent = sky }, 0)
			Ui.make("UIGradient", { Rotation = 90, Transparency = fades(0.35, 1), Parent = shaft })
			move(function(now)
				shaft.BackgroundTransparency = 0.45 + math.sin(now * 0.9 + i * 2.1) * 0.25
			end)
		end
		for i = 1, 4 do
			local cloud = Ui.clear({ Name = "Cloud", Size = UDim2.fromOffset(unit * 20, unit * 6), Parent = sky })
			for _, puff in { { 4, 0, 8 }, { 2, 2, 14 }, { 0, 4, 20 } } do
				Ui.box({ Name = "Puff", Position = UDim2.fromOffset(puff[1] * unit, puff[2] * unit), Size = UDim2.fromOffset(puff[3] * unit, unit * 2),
					BackgroundColor3 = C.text, BackgroundTransparency = 0.55, Parent = cloud }, 0)
			end
			move(function(now)
				local at = (now * 0.03 * (1 + i % 2) + i * 0.27) % 1
				cloud.Position = UDim2.fromOffset(math.floor(at * (width + unit * 22) / 2) * 2 - unit * 21, deep * (0.03 + i % 3 * 0.12))
			end)
		end
		falling(20, -0.1, 6, unit)
	elseif tier == 8 then
		stars(44)
		-- shooting stars
		for i = 1, 2 do
			field(sky, 8, function(k, now, bit)
				local at = ((now / 3.1 + i * 0.5) % 1) * 2.4 - k * 0.035
				bit.x, bit.y = width * (1.05 - at), deep * (0.02 + i * 0.12 + at * 0.4)
				bit.size, bit.color, bit.see = if k <= 2 then unit * 2 else unit, if k <= 2 then C.text else color, k / 9
			end)
		end
	elseif tier == 9 then
		columns("Flame", 0.62, false, ColorSequence.new(own[3], own[1]), fades(0.45, 0.2), function(i, now)
			return 0.4 + math.sin(i * 1.7 + now * 5) * 0.16 + math.sin(i * 0.6 - now * 3.1) * 0.22 + scatter(i, 2) * 0.2
		end)
		falling(34, -0.24, 9, unit)
	elseif tier == 10 then
		for wave = 1, 3 do
			columns("Water", 0.4 + wave * 0.17, false, ColorSequence.new(if wave == 3 then own[1] else own[2], rgb(6, 24, 60)), fades(0.35, 0.6), function(i, now)
				return 0.86 + math.sin(i * 0.4 + now * (0.8 + wave * 0.35) * (if wave == 2 then -1 else 1) + wave) * 0.14
			end)
		end
		falling(34, -0.13, 7, unit * 1.5)
	elseif tier == 11 then
		-- two brass gears that turn round the toy and drive each other a tooth at a time, like a clock
		for ring = 1, 2 do
			local count, reach = many(24 + ring * 12), (if compact then 34 else 58) + ring * (if compact then 18 else 28)
			field(sky, count, function(i, now, bit)
				local beat = math.floor(now * 2) + math.min(1, (now * 2) % 1 * 4) -- jumps on, then rests
				local turn = i / count * math.pi * 2 + beat * 0.11 * (if ring == 1 then 1 else -1)
				local tooth = i % 3 == 0
				local out = reach + (if tooth then unit * 2 else 0)
				bit.x, bit.y = cx + math.cos(turn) * out, cy + math.sin(turn) * out
				bit.size, bit.color, bit.see = if tooth then unit * 3 else unit * 2, if tooth then own[1] elseif ring == 1 then own[1]:Lerp(C.ink, 0.3) else own[2], 0.1
			end)
		end
		falling(20, -0.08, 6, unit)
	elseif tier == 12 then
		-- tiles that turn over from black to white in a wave which starts at the toy
		local tile = if compact then 26 else 30
		for ty = 0, math.ceil(deep / tile) - 1 do
			for tx = 0, math.ceil(width / tile) - 1 do
				local away = math.sqrt((tx * tile - cx) ^ 2 + (ty * tile - cy) ^ 2) / width
				local flat = Ui.box({ Name = "Tile", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((tx + 0.5) * tile, (ty + 0.5) * tile), Parent = sky }, 0)
				local odd = (tx + ty) % 2
				move(function(now)
					local turn = now * 0.35 - away * 0.9 + odd
					local at = turn % 1
					local white = math.floor(turn) % 2 == 0
					local open = math.clamp(math.abs(at - 0.5) * 2 * -5 + 5, 0, 1) -- thin only while it turns over
					flat.Size = UDim2.fromOffset(math.floor(tile * open / 2) * 2, tile)
					flat.BackgroundColor3, flat.BackgroundTransparency = if white then own[1] else own[3]:Lerp(C.ink, 0.6), if white then 0.62 else 0.35
				end)
			end
		end
		falling(20, -0.1, 0, unit * 1.5)
	elseif tier == 13 then
		-- frames that come out of the toy without end, in turning colors
		local count = if compact then 6 else 9
		for i = 1, count do
			local hole = Ui.clear({ Name = "Tunnel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Parent = sky })
			local rim = Ui.border(hole, unit)
			move(function(now)
				local at = (now * 0.14 + i / count) % 1
				local size = (0.12 + at * at * 1.6) * width
				hole.Size = UDim2.fromOffset(size, size)
				rim.Color = Color3.fromHSV((i / count + now * 0.08) % 1, 0.62, 1)
				rim.Transparency = 0.1 + at * 0.5
			end)
		end
		field(sky, many(44), function(i, now, bit)
			local at = (now * 0.2 + scatter(i, 2)) % 1
			local turn = scatter(i, 1) * math.pi * 2
			bit.x, bit.y = cx + math.cos(turn) * at * at * width, cy + math.sin(turn) * at * at * width
			bit.color, bit.size, bit.see = own[i % 3 + 1], if at > 0.6 then unit * 2 else unit, 0.1
		end)
	elseif tier == 14 then
		stars(46)
		-- a galaxy's three arms round the toy
		local count = many(96)
		field(sky, count, function(i, now, bit)
			local out = i / count
			local turn = (i % 3) * math.pi * 2 / 3 + out * 4.4 - now * (0.55 - out * 0.2)
			local reach = (0.24 + out * 0.72) * width
			bit.x, bit.y = cx + math.cos(turn) * reach, cy + math.sin(turn) * reach * 0.8
			bit.color, bit.see = if out < 0.35 then own[3] else own[i % 2 + 1], out * 0.45
			bit.size = if i % 4 == 0 then unit * 2 else unit
		end)
	else
		-- rings of light round the toy, and everything else falling into it
		stars(30)
		for ring = 1, 3 do
			local count, reach = many(24 + ring * 10), (if compact then 36 else 60) + ring * (if compact then 11 else 16)
			field(sky, count, function(i, now, bit)
				local turn = i / count * math.pi * 2 + now * (1.7 - ring * 0.35)
				bit.x, bit.y = cx + math.cos(turn) * reach, cy + math.sin(turn) * reach * 0.86
				-- the side coming toward you is the bright one
				local near = (math.cos(turn - now * 0.4) + 1) / 2
				bit.color, bit.see = own[2]:Lerp(own[if ring == 3 then 3 else 1], near), near * 0.45
				bit.size = if ring == 1 then unit * 2 else unit * 1.5
			end)
		end
		field(sky, many(110), function(i, now, bit)
			local at = 1 - (now * 0.16 + scatter(i, 2)) % 1
			local turn = scatter(i, 1) * math.pi * 2 + (1 - at) * 5
			local reach = (0.24 + at * at * 1.3) * width
			bit.x, bit.y = cx + math.cos(turn) * reach, cy + math.sin(turn) * reach
			bit.color, bit.see = own[i % 3 + 1], at * 0.5
			bit.size = if at > 0.55 then unit * 2 else unit
		end)
	end

	-- round the card -------------------------------------------------------------------
	-- the rarest have moons on a path round the whole card, behind it and before it
	if tier >= 14 then
		local count = if tier == 15 then 5 else 3
		for i = 1, count do
			local size = (if compact then 8 else 14) + i % 2 * (if compact then 2 else 6)
			local moon = Ui.box({ Name = "Moon", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = own[i % 3 + 1], Parent = stage.front }, 0)
			Ui.border(moon, 2)
			Ui.box({ Name = "Lit", Size = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = C.text, BackgroundTransparency = 0.25, Parent = moon }, 0)
			move(function(now)
				local turn = now * 0.7 + i / count * math.pi * 2
				local before = math.sin(turn) > 0
				moon.Position = UDim2.new(0.5 + math.cos(turn) * 0.5, 0, 0.5 + math.sin(turn) * 0.04 + (i / count - 0.5) * 0.7, 0)
				moon.Visible = before
			end)
		end
	end
end

return RarityScene
