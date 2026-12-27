-- The pictures the voxel cover makes while it is closed: one of the game's own toys (or a joke) on the way
-- to a room, a joke death screen on the way back to life. Pure math: `paint` gives a color for every cell.
--
-- Adding one: an entry in WarpArt.List. Its art is rows of letters from KEYS ('.' = the background shows),
-- at most 14 rows and 22 columns, or `words` drawn in blocks, or both (words go on top). Toys need nothing:
-- every toy in Shared/Toys takes part, seen from the front.
local WarpArt = {}

export type Toy = { id: string, grid: { number }, palette: { { color: { number } } }, blocks: { { number } } }
export type Picture = { id: string, when: "travel" | "death", rows: { string }?, words: { string }?, ink: string?, back: number? }
export type Choice = { picture: Picture?, toy: Toy?, says: string?, flipped: boolean?, back: number }
type RGB = { number }

WarpArt.Rows = 16 -- cells from top to bottom of the screen
WarpArt.PhoneRows = 14
WarpArt.MinColumns = 16

local KEYS: { [string]: RGB } = {
	K = { 24, 18, 44 }, W = { 255, 255, 255 }, w = { 205, 210, 232 }, G = { 128, 134, 160 }, g = { 88, 92, 118 },
	R = { 255, 70, 92 }, r = { 178, 34, 66 }, Y = { 255, 217, 46 }, O = { 255, 146, 40 }, L = { 124, 255, 91 }, l = { 50, 170, 74 },
	C = { 61, 235, 255 }, B = { 58, 110, 236 }, P = { 255, 79, 200 }, V = { 154, 92, 255 }, S = { 255, 206, 158 }, N = { 122, 78, 48 },
}

-- two shades each, drawn as rays from the middle
local BACKS: { { RGB } } = {
	{ { 86, 44, 176 }, { 108, 62, 206 } }, -- violet
	{ { 16, 138, 166 }, { 28, 166, 192 } }, -- teal
	{ { 214, 42, 142 }, { 238, 66, 164 } }, -- pink
	{ { 240, 150, 20 }, { 255, 178, 40 } }, -- orange
	{ { 34, 140, 72 }, { 48, 166, 90 } }, -- green
	{ { 24, 86, 206 }, { 32, 102, 230 } }, -- blue screen
	{ { 28, 20, 56 }, { 40, 28, 78 } }, -- night
	{ { 126, 18, 48 }, { 154, 28, 62 } }, -- game over
}
local BRIGHT = 5 -- the first five are for toys

WarpArt.List = {
	{ id = "ufo", when = "travel", back = 7, rows = {
		"........CCCCCC........",
		".......CCWCCCCC.......",
		".......CCCCCCCC.......",
		"....VVVVVVVVVVVVVV....",
		"..VVYVVVYVVVVYVVVYVV..",
		"....gGGGGGGGGGGGGg....",
		"........LLLLLL........",
		".......LLLNNLLL.......",
		".......LLSSSSLL.......",
		"......LRLSKKSLRL......",
		"......LRRRRRRRRL......",
		".....LLLLRRRRLLLL.....",
		".....LLLLBBBBLLLL.....",
		"....LLLLLBLLBLLLLL....",
	} },
	{ id = "almost", when = "travel", back = 1, words = { "99%" }, ink = "W", rows = {
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"KKKKKKKKKKKKKKKKKKKKKK",
		"KWWWWWWWWWWWWWWWWWWWWK",
		"KLLLLLLLLLLLLLLLLLLKKK",
		"KLLLLLLLLLLLLLLLLLLKKK",
		"KllllllllllllllllllKKK",
		"KKKKKKKKKKKKKKKKKKKKKK",
		"......................",
	} },
	{ id = "brb", when = "travel", back = 3, words = { "BRB" }, ink = "W", rows = {
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......YYYYYYYYYY......",
		".....YYYYYYYYYYYY.....",
		".....YYWKYYYYWKYY.....",
		".....YYKKYYYYKKYY.....",
		".....YYYYYYYYYYYY.....",
		".....YYKRRRRRRKYY.....",
		".....YYYKRPPRKYYY.....",
		"......YYYYYYYYYY......",
	} },
	{ id = "gameover", when = "death", back = 7, words = { "GAME", "OVER" }, ink = "R" },
	{ id = "skull", when = "death", back = 8, rows = {
		"......WWWWWWWWWW......",
		"....WWWWWWWWWWWWWW....",
		"....WWWWWWWWWWWWWw....",
		"....WWKKKWWWWKKKWw....",
		"....WKKRKKWWKKRKKw....",
		"....WKKKKKWWKKKKKw....",
		"....WWKKKWWWWKKKWw....",
		"....WWWWWWKKWWWWWw....",
		".....wWWWWKKWWWWw.....",
		"......WWWWWWWWWw......",
		"......WKWWKWWKWw......",
		"......WKWWKWWKWw......",
		".......PPPPwwww.......",
		".......PPPP...........",
	} },
	{ id = "grave", when = "death", back = 7, rows = {
		"......GGGGGGGGGG......",
		"....GGwwwwwwwwwwGG....",
		"...GwwwwwwwwwwwwwwG...",
		"...GwwwwwwwwwwwwwwG...",
		"...GwKKwwKKKwKKKwwG...",
		"...GwKwKwwKwwKwKwwG...",
		"...GwKKwwwKwwKKKwwG...",
		"...GwKwKwwKwwKwwwwG...",
		"...GwKwKwKKKwKwwwwG...",
		"...GwwwwwwwwwwwwwwG...",
		"...GwwwwwwwwwwwwwwG...",
		".P.GwwwwwwwwwwwwwwG.Y.",
		"PYPGwwwwwwwwwwwwwwGYOY",
		"llllllllllllllllllllll",
	} },
	{ id = "ghost", when = "death", back = 1, rows = {
		".......WWWWWWWW.......",
		".....WWWWWWWWWWWW.....",
		"....WWWWWWWWWWWWWW....",
		"....WWWKKWWWWKKWWW....",
		"....WWWKKWWWWKKWWW....",
		".WW.WWWKKWWWWKKWWW.WW.",
		".WWWWPPWWWKKWWWPPWWWW.",
		"..WWWWWWWKKKKWWWWWWW..",
		"....WWWWWKRRKWWWWW....",
		"....WWWWWWKKWWWWWW....",
		"....WWWWWWWWWWWWWw....",
		"....WWWWWWWWWWWWww....",
		"....WWwWWWwwWWWwWw....",
		"....WW..WWW..WW..W....",
	} },
	{ id = "bluescreen", when = "death", back = 6, words = { "OOPS" }, ink = "W", rows = {
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"......................",
		"............WWW.......",
		"...........WW.........",
		"......WW...W..........",
		"...........W..........",
		"......WW...W..........",
		"...........WW.........",
		"............WWW.......",
		"......................",
	} },
} :: { Picture }

local byWhen = { travel = {}, death = {} }
for _, picture in WarpArt.List do
	table.insert(byWhen[picture.when], picture)
end

local LETTERS: { [string]: { string } } = {
	A = { ".###.", "#...#", "#####", "#...#", "#...#" }, B = { "####.", "#...#", "####.", "#...#", "####." },
	E = { "#####", "#....", "####.", "#....", "#####" }, G = { ".####", "#....", "#..##", "#...#", ".####" },
	M = { "#...#", "##.##", "#.#.#", "#...#", "#...#" }, O = { ".###.", "#...#", "#...#", "#...#", ".###." },
	P = { "####.", "#...#", "####.", "#....", "#...." }, R = { "####.", "#...#", "####.", "#..#.", "#...#" },
	S = { ".####", "#....", ".###.", "....#", "####." }, V = { "#...#", "#...#", "#...#", ".#.#.", "..#.." },
	["9"] = { ".###.", "#...#", ".####", "....#", ".###." }, ["%"] = { "##..#", "##.#.", "..#..", ".#.##", "#..##" },
}
-- what a toy says, three cells wide a letter
local SMALL: { [string]: { string } } = {
	H = { "#.#", "#.#", "###", "#.#", "#.#" }, I = { "###", ".#.", ".#.", ".#.", "###" }, Y = { "#.#", "#.#", ".#.", ".#.", ".#." },
	O = { "###", "#.#", "#.#", "#.#", "###" }, W = { "#.#", "#.#", "###", "###", "#.#" }, U = { "#.#", "#.#", "#.#", "#.#", "###" },
	["!"] = { ".#.", ".#.", ".#.", "...", ".#." }, ["?"] = { "###", "..#", ".##", "...", ".#." },
}
WarpArt.Says = { "HI", "YO", "OH", "?!" }
WarpArt.Cries = { "OW", "UH", "OH", "!!" }

type Sheet = { columns: number, rows: number, cells: { RGB } }

local function put(sheet: Sheet, column: number, row: number, color: RGB)
	if column >= 1 and column <= sheet.columns and row >= 1 and row <= sheet.rows then
		sheet.cells[(row - 1) * sheet.columns + column] = color
	end
end

local function write(sheet: Sheet, text: string, font: { [string]: { string } }, left: number, top: number, color: RGB)
	local x = left
	for char in string.gmatch(text, ".") do
		local letter = font[char]
		for r, line in letter do
			for c = 1, #line do
				if string.sub(line, c, c) == "#" then
					put(sheet, x + c - 1, top + r - 1, color)
				end
			end
		end
		x += #letter[1] + 1
	end
end

local function width(text: string, letter: number): number
	return #text * (letter + 1) - 1
end

-- the toy from its front: the first block behind each cell, a little darker the deeper it is
function WarpArt.front(toy: Toy): { { RGB | false } }
	local gx, gy, gz = toy.grid[1], toy.grid[2], toy.grid[3]
	local depth: { { number } }, look: { { RGB | false } } = {}, {}
	for y = 1, gy do
		depth[y], look[y] = table.create(gx, math.huge), table.create(gx, false)
	end
	for _, b in toy.blocks do
		local color = toy.palette[b[7]].color
		for y = b[2] + 1, b[2] + b[5] do
			for x = b[1] + 1, b[1] + b[4] do
				if b[3] < depth[y][x] then
					local dim = 1 - 0.3 * b[3] / gz
					depth[y][x] = b[3]
					look[y][x] = { color[1] * dim, color[2] * dim, color[3] * dim }
				end
			end
		end
	end
	-- top row first, left as the viewer sees it
	local out = {}
	for y = gy, 1, -1 do
		local row = {}
		for x = gx, 1, -1 do
			table.insert(row, look[y][x])
		end
		table.insert(out, row)
	end
	return out
end

local function solid(row: { RGB | false }): boolean
	for _, cell in row do
		if cell then
			return true
		end
	end
	return false
end

-- the background that stands out most from the toy's outline
local function backFor(rows: { { RGB | false } }): number
	local best, most = 1, -1
	for i = 1, BRIGHT do
		local total = 0
		for _, row in rows do
			for x, cell in row do
				if cell and (not row[x - 1] or not row[x + 1]) then
					local b = BACKS[i][1]
					-- what counts is how many edge cells nearly vanish
					local far = math.abs(cell[1] - b[1]) + math.abs(cell[2] - b[2]) + math.abs(cell[3] - b[3])
					total += math.min(far, 220)
				end
			end
		end
		if total > most then
			best, most = i, total
		end
	end
	return best
end

-- a picture for this trip, never the same one twice running. `last` is the id used before.
function WarpArt.choose(when: "travel" | "death", toys: { Toy }, last: string?, random: () -> number): (Choice, string)
	local function from(list: { any }): any
		local at = math.min(#list, 1 + math.floor(random() * #list))
		if list[at].id == last and #list > 1 then
			at = at % #list + 1
		end
		return list[at]
	end
	-- mostly toys on a trip, mostly jokes after a death
	if #toys > 0 and random() < (if when == "travel" then 0.75 else 0.25) then
		local toy = from(toys)
		local lines = if when == "travel" then WarpArt.Says else WarpArt.Cries
		return { toy = toy, flipped = when == "death", says = lines[1 + math.floor(random() * #lines * 0.999)], back = 1 }, toy.id
	end
	local picture = from(byWhen[when])
	return { picture = picture, back = picture.back or 1 }, picture.id
end

-- a color, { r, g, b } from 0 to 255, for every cell, row by row from the top left
function WarpArt.paint(choice: Choice, columns: number, rows: number): { RGB }
	local sheet: Sheet = { columns = columns, rows = rows, cells = table.create(columns * rows) }
	local art = if choice.toy then WarpArt.front(choice.toy) else nil
	local back = BACKS[if art then backFor(art) else choice.back]
	for row = 1, rows do
		for column = 1, columns do
			local angle = math.atan2(row - rows / 2 - 0.5, column - columns / 2 - 0.5)
			put(sheet, column, row, back[1 + math.floor((angle / math.pi + 1) * 8) % 2])
		end
	end
	if art then
		while #art > 0 and not solid(art[1]) do
			table.remove(art, 1)
		end
		local says = choice.says
		local wide = #art[1]
		local bubble = if says then width(says, 3) + 2 else 0
		local room = columns - wide - bubble - 1 >= 1
		local left = if room then math.floor((columns - wide - bubble) / 2) else math.floor((columns - wide) / 2)
		if choice.flipped then
			-- on its head: hanging from the top edge, so the face still shows
			for r = 1, math.min(#art, rows - 1) do
				for x, cell in art[r] do
					if cell then
						put(sheet, left + wide + 1 - x, rows - r, cell)
					end
				end
			end
		else
			for r = 1, #art do -- a tall toy stands with its feet below the screen, so the face shows
				for x, cell in art[r] do
					if cell then
						put(sheet, left + x, r + math.max(1, rows - #art), cell)
					end
				end
			end
		end
		if says and room then
			local x, y = left + wide + 1, if choice.flipped then rows - 9 else 2
			for r = 0, 6 do
				for c = 0, bubble - 1 do
					if (r > 0 and r < 6) or (c > 0 and c < bubble - 1) then
						put(sheet, x + c, y + r, KEYS.W)
					end
				end
			end
			put(sheet, x + 1, y + 7, KEYS.W)
			write(sheet, says, SMALL, x + 1, y + 1, KEYS.K)
		end
		return sheet.cells
	end
	local picture = choice.picture :: Picture
	local lines = picture.rows or {}
	local top = math.floor((rows - 14) / 2)
	for r, line in lines do
		for c = 1, #line do
			local color = KEYS[string.sub(line, c, c)]
			if color then
				put(sheet, math.floor((columns - #line) / 2) + c, top + r, color)
			end
		end
	end
	local words = picture.words or {}
	for i, word in words do
		-- one word along the top, or two filling the height
		local y = if #words > 1 then top + i * 7 - 5 else top + 1
		write(sheet, word, LETTERS, math.floor((columns - width(word, 5)) / 2) + 1, y, KEYS[picture.ink or "W"])
	end
	return sheet.cells
end

return WarpArt
