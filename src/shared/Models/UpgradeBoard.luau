-- The UPGRADES sign on the door wall, which opens the UPGRADES window: a wide workshop front with a
-- striped awning, the window's three sections as picture tiles in their own colors, and arrows
-- climbing both sides. The claw's board is a tall marquee ringed in bulbs; this one is wide and
-- gold, so the two are told apart at a glance. It hangs flat on the wall: nothing reaches further
-- back than the old board did, and no two faces share a plane.
local Kit = require(script.Parent.Claws.Kit)

local GOLD, WHITE, DARK, INK = Kit.Gold, Kit.White, Kit.Dark, { 14, 10, 34 }
local DEEP, GREEN = { 58, 34, 108 }, { 120, 255, 110 }

-- the window's sections, left to right: name, color (Theme.Faces) and picture
local TILES = {
	{ "WEAPONS", { 255, 154, 46 }, {
		".#####...",
		"#######..",
		"#######..",
		".##o##...",
		"....oo...",
		".....oo..",
		"......oo.",
		".......oo",
	} },
	{ "GEAR", { 124, 255, 91 }, {
		"...##....",
		".#.##.#..",
		"..####...",
		"###..###.",
		"###..###.",
		"..####...",
		".#.##.#..",
		"...##....",
	} },
	{ "WORKERS", { 53, 217, 255 }, {
		".##...oo.",
		"####.oooo",
		"####.oooo",
		".##...oo.",
		".........",
		"####.oooo",
		"####.oooo",
		"####.oooo",
	} },
}
local CHEVRON = {
	"..#..",
	".###.",
	"##.##",
	"#...#",
}
local ARROW = {
	"...#...",
	"..###..",
	".#####.",
	"#######",
	"..###..",
	"..###..",
}

local NARROW = 0.88

local Board = {}

-- accent: the Arcade's color, as { r, g, b }
function Board.parts(accent: { number }): { any }
	local k = Kit.new("Common", 1)
	local flat = { group = "" }
	local neonly = { group = "", material = "Neon" }
	local metal = { group = "", material = "Metal" }
	local function box(name: string, x: number, y: number, z: number, w: number, h: number, d: number, color: { number }, extra: any?)
		k.box(name, x, y, z, w, h, d, color, Kit.with(flat, extra))
	end
	local function neon(name: string, x: number, y: number, z: number, w: number, h: number, d: number, color: { number }, extra: any?)
		box(name, x, y, z, w, h, d, color, Kit.with({ material = "Neon" }, extra))
	end
	local function words(name: string, x: number, y: number, z: number, w: number, h: number, text: string, color: { number }, back: { number }, font: string)
		box(name, x, y, z, w, h, 0.12, back, { text = text, textColor = color, font = font })
	end

	-- legs on broad feet
	for _, x in { -4.6, 4.6 } do
		box("BoardLeg", x, 0.95, -0.1, 0.7, 1.5, 0.6, DARK)
		box("BoardFoot", x, 0.2, 0, 1.6, 0.4, 0.9, GOLD, metal)
	end

	-- the board, framed in gold inside a rim of the Arcade's color
	box("UpgradeBoard", 0, 5.3, -0.15, 10.6, 6.8, 0.3, INK)
	for _, side in { -1, 1 } do
		box("BoardFrame", side * 5.5, 5.3, -0.1, 0.4, 6.8, 0.7, GOLD, metal)
		box("BoardRim", side * 5.85, 5.3, -0.2, 0.3, 7.6, 0.5, accent)
	end
	box("BoardFrame", 0, 1.7, -0.1, 11.4, 0.4, 0.7, GOLD, metal)
	box("BoardFrame", 0, 8.9, -0.1, 11.4, 0.4, 0.7, GOLD, metal)
	box("BoardRim", 0, 1.35, -0.2, 12, 0.3, 0.5, accent)
	neon("BoardGlow", 0, 2.02, 0.06, 10.4, 0.1, 0.12, accent)

	-- the name
	box("TitlePlate", 0, 7.5, 0.1, 8.6, 1.5, 0.2, DEEP)
	words("Title", 0, 7.5, 0.28, 8.2, 1.35, "UPGRADES", { 255, 222, 74 }, DEEP, "heading")

	-- one tile for each section of the window
	for i, tile in TILES do
		local name, color, art = tile[1], tile[2], tile[3]
		local x = (i - 2) * 2.75
		box("Tile", x, 4.95, 0.07, 2.55, 3.1, 0.14, color)
		box("TileFace", x, 4.95, 0.17, 2.29, 2.84, 0.06, Kit.mix(color, INK, 0.78))
		k.pixels("TileArt", x, 4.0, 0.26, 0.23, 0.12, art,
			{ ["#"] = { color, { material = "Neon" } }, o = { Kit.mix(WHITE, color, 0.2) } }, flat)
		words("TileName", x, 2.75, 0.14, 2.55, 0.9, name, WHITE, Kit.mix(color, INK, 0.45), "button")
	end

	-- arrows climbing both sides, lit from the bottom up
	for _, side in { -1, 1 } do
		for i = 1, 3 do
			k.pixels("Chevron", side * 4.68, 2.6 + (i - 1) * 1.55, 0.1, 0.24, 0.16, CHEVRON,
				{ ["#"] = { GREEN, { material = "Neon" } } }, Kit.with(neonly, { anim = Kit.blink((3 - i) / 3, 1.2) }))
		end
	end

	-- the striped awning, scalloped along its lip
	for i = 0, 9 do
		local x = -5.4 + i * 1.2
		local color = if i % 2 == 0 then GOLD else WHITE
		box("Awning", x, 9.55, 0.15, 1.2, 0.9, 1.2, color)
		box("Scallop", x, 8.93, 0.66, 1.2, 0.34, 0.18, color)
		box("Scallop", x, 8.6, 0.66, 0.8, 0.32, 0.18, color)
	end
	box("AwningCap", 0, 10.1, 0.05, 12.2, 0.2, 1.2, accent)

	-- the crest: a big arrow that lifts and settles
	box("Crest", 0, 10.55, -0.1, 3.4, 0.7, 0.5, DEEP)
	neon("CrestGlow", 0, 10.55, 0.18, 2.9, 0.14, 0.06, GOLD)
	k.pixels("UpArrow", 0, 10.95, 0.05, 0.3, 0.3, ARROW, { ["#"] = { GREEN, { material = "Neon" } } }, { group = "", anim = Kit.bob(0.2, 2.5) })

	-- drawn roomy, then narrowed to the old board's width, so the wall art beside it keeps its place
	for _, part in k.parts do
		part.pos[1] *= NARROW
		part.size[1] *= NARROW
	end
	return k.parts
end

return Board
