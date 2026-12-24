-- Icons by name. The full set (docs/reference/icons.md) comes from uploaded sheets.
-- Until a sheet has an id in IconIds, the names in ART below are drawn in a ViewportFrame.
-- ART is pixel art from art/ui/vox.py; each letter is a color, '.' is empty.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CardPicture = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CardPicture"))
local IconPicture = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("IconPicture"))

local Preload = require(script.Parent.Preload)

local Icons = {}

local PALETTE = {
	B = Color3.fromRGB(135, 80, 42),
	C = Color3.fromRGB(20, 170, 205),
	G = Color3.fromRGB(130, 140, 170),
	L = Color3.fromRGB(52, 190, 70),
	P = Color3.fromRGB(190, 40, 170),
	R = Color3.fromRGB(196, 40, 66),
	V = Color3.fromRGB(98, 62, 214),
	Y = Color3.fromRGB(255, 178, 30),
	b = Color3.fromRGB(190, 122, 66),
	c = Color3.fromRGB(61, 245, 255),
	e = Color3.fromRGB(255, 236, 205),
	g = Color3.fromRGB(190, 200, 220),
	k = Color3.fromRGB(38, 34, 64),
	l = Color3.fromRGB(124, 255, 91),
	o = Color3.fromRGB(255, 154, 46),
	p = Color3.fromRGB(255, 79, 216),
	r = Color3.fromRGB(255, 77, 94),
	v = Color3.fromRGB(150, 105, 255),
	w = Color3.fromRGB(255, 255, 255),
	y = Color3.fromRGB(255, 221, 51),
}

local ART: { [string]: { string } } = {
	-- the rarities past Divine
	shard_astral = {
		"....ww......",
		"....yy......",
		"....yy......",
		".y..yy..y...",
		"..yyyyyy....",
		"wyyyyyyyyw..",
		"wyyyyyyyyw..",
		"..yyyyyy....",
		".y..yy..y...",
		"....yy......",
		"....yy......",
		"....ww......",
	},
	shard_primal = {
		"r..........r",
		"rr........rr",
		".rr......rr.",
		".rrrrrrrrrr.",
		".rroorroorr.",
		".rrrrrrrrrr.",
		".rrrrrrrrrr.",
		"..rrrrrrrr..",
		"..r.rrrr.r..",
		"..r..rr..r..",
		".....rr.....",
		"............",
	},
	shard_abyssal = {
		"c....cc....c",
		"cc...cc...cc",
		"cC...cc...Cc",
		"cC...cc...Cc",
		"cCc..cc..cCc",
		".cCccccccCc.",
		"..cccCCccc..",
		".....cc.....",
		".....cc.....",
		"...cccccc...",
		".....cc.....",
		"............",
	},
	shard_eternal = {
		"pppppppppp..",
		".oeeeeeeo...",
		"..oeeeeo....",
		"...oeeo.....",
		"....oo......",
		"....oo......",
		"...o..o.....",
		"..o.ee.o....",
		".oeeeeeeo...",
		"pppppppppp..",
		"............",
		"............",
	},
	shard_paradox = {
		".....ww.....",
		"....wwkk....",
		"...wwwkkk...",
		"..wwwwkkkk..",
		".wwwwwkkkkk.",
		"wwwwwwkkkkkk",
		"kkkkkkwwwwww",
		".kkkkkwwwww.",
		"..kkkkwwww..",
		"...kkkwww...",
		"....kkww....",
		".....gg.....",
	},
	shard_infinite = {
		"............",
		"............",
		".ppp....ccc.",
		"ppppp..ccccc",
		"pp..pp.cc.cc",
		"pp...ppc...c",
		"pp..ll.yy.cc",
		"lllll..yyyyy",
		".lll....yyy.",
		"............",
		"............",
		"............",
	},
	shard_cosmic = {
		"..........w.",
		"....vvvv....",
		"...vvvvvv...",
		"..vvppvvvvpp",
		"..vvvvvvpp..",
		"..vvvvpp.v..",
		"..vvppvvvv..",
		"pppp.vvvvv..",
		".....vvvv...",
		"............",
		".w..........",
		"............",
	},
	shard_singularity = {
		"....yyyy....",
		"..yyooooyy..",
		".yookkkkooy.",
		".ookkkkkkoo.",
		"yokkkkkkkkoy",
		"yokkkkkkkkoy",
		"yyyyyyyyyyyy",
		".ookkkkkkoo.",
		".yookkkkooy.",
		"..yyooooyy..",
		"....yyyy....",
		"............",
	},
	-- the Worker Chute: its ticket, with a worker on it, and the tower
	worker_ticket = {
		"cccccccccccc",
		"ckkkkkkkkkkc",
		"ck...ee...kc",
		"ck..eeee..kc",
		".k..ekke..k.",
		".k..eeee..k.",
		".k.yyyyyy.k.",
		"ck.yyyyyy.kc",
		"ck.eyyyye.kc",
		"ck..vvvv..kc",
		"ckkkkkkkkkkc",
		"cccccccccccc",
	},
	chute = {
		"...cccccc...",
		"..c.oooo.c..",
		"..coooooo.c.",
		"..c..e...c..",
		"..c..y...c..",
		"..cyyy.ppc..",
		"..c......c..",
		"..cpp.yyyc..",
		"..c......c..",
		"..cccvvccc..",
		"....vkkv....",
		"...vkkkkv...",
	},
	-- Toy Drop: the capsule, the machine and its cards
	capsule = {
		"....pppp....",
		"..pppppppp..",
		".ppwwpppppp.",
		".pwwppppppP.",
		"pppppppppppP",
		"yyyyyyyyyyyy",
		"YYYYYYYYYYYY",
		"wwwwwwwwwwwg",
		".wwwwwwwwgg.",
		".wwwwwwwggg.",
		"..wwwwgggg..",
		"....gggg....",
	},
	drop = {
		"vvvvvvvvvvvv",
		"v....pp....v",
		"v....ww....v",
		"v.c...c..c.v",
		"v..........v",
		"v...c...c..v",
		"v..........v",
		"v.c...c..c.v",
		"vVVVVVVVVVVv",
		"vyVl.V.rVyVv",
		"vyVl.V.rVyVv",
		"vvvvvvvvvvvv",
	},
	-- the Worker Chute's fan, and going back from a list
	fan = {
		"............",
		"....ccc.....",
		"...cccc..cc.",
		"...ccc..cccc",
		"....cc.ccccc",
		"......ww.ccc",
		".ccc.ww.....",
		".ccccc.cc...",
		".cccc..ccc..",
		"..cc..cccc..",
		".....ccc....",
		"............",
	},
	back = {
		"............",
		"....ww......",
		"...www......",
		"..wwww......",
		".wwwwwwwwww.",
		"wwwwwwwwwww.",
		".wwwwwwwwww.",
		"..wwww......",
		"...www......",
		"....ww......",
		"............",
		"............",
	},
	drop_wind_left = {
		"............",
		"....cccc....",
		"...c....c...",
		"........c...",
		"..cccccccc..",
		".cc.........",
		"ccccccccccc.",
		".cc.........",
		"..cccccc....",
		"........C...",
		".....CCC....",
		"............",
	},
	drop_cups_left = {
		"............",
		"...pp.......",
		"..ppp.......",
		".ppppppppppp",
		"pppppppppppp",
		".ppppppppppp",
		"..ppp.......",
		"...pp.......",
		"............",
		".VyV.VoV.VlV",
		".VyV.VoV.VlV",
		".VVV.VVV.VVV",
	},
	drop_gold = {
		".....y......",
		".y..yyy..y..",
		"....yyy.....",
		".yyyywyyyyy.",
		"..yywwyyyy..",
		"...ywyyyy...",
		"...yyyyyy...",
		"..yyyYyyyy..",
		"..yYY..YYy..",
		".y........y.",
		".....y......",
		"............",
	},
	drop_none = {
		"............",
		".GG......GG.",
		".GGG....GGG.",
		"..GGG..GGG..",
		"...GGGGGG...",
		"....GGGG....",
		"....GGGG....",
		"...GGGGGG...",
		"..GGG..GGG..",
		".GGG....GGG.",
		".GG......GG.",
		"............",
	},
	drop_wind_right = {
		"............",
		"....cccc....",
		"...c....c...",
		"...c........",
		"..cccccccc..",
		".........cc.",
		".ccccccccccc",
		".........cc.",
		"....cccccc..",
		"...C........",
		"....CCC.....",
		"............",
	},
	drop_cups_right = {
		"............",
		".......pp...",
		".......ppp..",
		"ppppppppppp.",
		"pppppppppppp",
		"ppppppppppp.",
		".......ppp..",
		".......pp...",
		"............",
		"VlV.VoV.VyV.",
		"VlV.VoV.VyV.",
		"VVV.VVV.VVV.",
	},
	-- the Toy Cannon and its fuse
	cannon = {
		"............",
		"........yy..",
		".......yooy.",
		"......vvyoy.",
		".....vVVvy..",
		"....vvVvv...",
		"...yvvvv....",
		"..yvyvv.....",
		".rrvvyrr....",
		"rYYrrrYYr...",
		"rYYr.rYYr...",
		".rr...rr....",
	},
	fuse = {
		".........y..",
		"........yoy.",
		".........y..",
		"........w...",
		"......ww....",
		"....rww.....",
		"...rrrr.....",
		"..ryrrrr....",
		"..rrrrrr....",
		"..rrrrrR....",
		"...rrRR.....",
		"............",
	},
	cart = {
		"yy.........",
		".y.........",
		".Yppppppppp",
		".ypwpwpwpwp",
		"..yppppppp.",
		"..ypwpwpwp.",
		"...yPPPPP..",
		"...yyyyyyy.",
		"....YYYYY..",
		"....gg.gg..",
		"....kk.kk..",
	},
	fists = {
		"............",
		"..ee.ee.ee..",
		".eooeooeooe.",
		".eooeooeooee",
		".eeeeeeeeeee",
		".oeeeeeeoeee",
		".eeeeeeoeeee",
		"..eeeeeeeeo.",
		"...rrrrrrr..",
		"...ryyyyyr..",
		"...rrrrrrr..",
		"............",
	},
	hammer = {
		"..rrrrrrrr..",
		".RrrrrrrrrRg",
		".RrwwrrrrrRg",
		".RrrrrrrrrRg",
		".RRRRRRRRRRg",
		".....bB.....",
		".....bB.....",
		".....bB.....",
		".....bB.....",
		".....bB.....",
		".....yy.....",
		".....yy.....",
	},
	nunchucks = {
		".yy......yy.",
		".oogGgGgGoo.",
		".oo......oo.",
		".oo......oo.",
		".yy......yy.",
		".oo......oo.",
		".oo......oo.",
		".oo......oo.",
		".yy......yy.",
		".oo......oo.",
		".oo......oo.",
	},
	bat = {
		".........cc.",
		"........cccc",
		".......ccwcc",
		"......ccwcc.",
		".....ccwcc..",
		"....CcwcC...",
		"....CccC....",
		"...CccC.....",
		"..kkC.......",
		".ppk........",
		"ppp.........",
		".p..........",
	},
	saw = {
		"....g..g....",
		"..gggggggg..",
		"..ggGGGGgg..",
		".ggGGggGGgg.",
		".ggGgrrgGgg.",
		".ggGgrrgGgg.",
		".ggGGggGGgg.",
		"..ggGGGGggg.",
		"..gggggggkk.",
		"....g..gkyyk",
		".........yyy",
		"..........yy",
	},
	dynamite = {
		".......yo...",
		"......y.....",
		"...k.k.k....",
		".rrk.rr.krr.",
		".rrwrrrrwrr.",
		".rrwrrrrwrr.",
		".kkkkkkkkkk.",
		".yyyyyyyyyy.",
		".kkkkkkkkkk.",
		".rrwrrrrwrr.",
		".rrwrrrrwrr.",
		".RRRRRRRRRR.",
	},
	zapper = {
		"......yyyyy.",
		".....yyyyy..",
		"....yyyyy...",
		"...yyyyy....",
		"..yyyyyyyy..",
		".....yyyy...",
		"....yyyy....",
		"...yyyy.....",
		"...yyy......",
		"..yy........",
		"..y.........",
	},
	rocket = {
		".....pp.....",
		"....pppp....",
		"....pppp....",
		"...wwwwww...",
		"...wccccw...",
		"...wccccw...",
		"...wwwwww...",
		"..pwwwwwwp..",
		".ppwwwwwwpp.",
		".pp.kkkk.pp.",
		".p..oyyo..p.",
		".....yy.....",
	},
	nuke = {
		"...LLLLLL...",
		"..LllllllL..",
		"..lllkkkll..",
		".llykkkyyll.",
		".llyykyyyll.",
		".llkkykkyll.",
		".llkkykkyll.",
		"..llllllll..",
		"...LLLLLL...",
		"..k.LLLL.k..",
		"..kkkkkkkk..",
		"..k..kk..k..",
	},
	drill = {
		"....rr......",
		"....rr......",
		"..llllll....",
		".llllllllgy.",
		".llwwllllggy",
		".llllllllgy.",
		"..LLLLLL....",
		"...kk.......",
		"...kk.......",
		"...kk.......",
		"..kkkk......",
	},
	blaster = {
		"....ccc.....",
		"...cpwlc....",
		"...cclpc....",
		"....ccc.....",
		".cccccccccyy",
		".cwwccccccyy",
		".cccccccccyy",
		".CCCCCCCCCyy",
		"..kk........",
		"..kk........",
		"..kkk.......",
	},
	anvil = {
		"............",
		"gggggggggg..",
		".GGGGGGGGGgg",
		".GGGGGGGGGg.",
		"....GGGG....",
		"....kkkk....",
		"....GGGG....",
		"...GGGGGG...",
		"..GGGGGGGG..",
		"..kkkkkkkk..",
		"............",
	},
	chompers = {
		"...ww..ww...",
		"...wk..kw...",
		"..pppppppp..",
		".pppppppppp.",
		".pwpwpwpwpp.",
		".kkkkkkkkkk.",
		".kkkkkkkkkk.",
		".ppwpwpwpwp.",
		".pppppppppp.",
		"..PPPPPPPP..",
		"............",
	},
	disc = {
		"............",
		"....yyyy....",
		"..yyyyyyyy..",
		".yyggggggyy.",
		"yyggccccggyy",
		"yyggcwccggyy",
		"yyggccccggyy",
		".yyggggggyy.",
		"..yyyyyyyy..",
		"....yyyy....",
		"............",
	},
	blackhole = {
		"....vvvv....",
		"..vv....vv..",
		".v..kkkk..v.",
		".v.kkkkkk...",
		"v.kkkppkkk.v",
		"v.kkpkkpkk.v",
		"v.kkkppkkk.v",
		"...kkkkkk.v.",
		".v..kkkk..v.",
		"..vv....vv..",
		"....vvvv....",
	},
	coin = {
		"...yyyyyy...",
		"..yYYYYYYy..",
		".yYYyyyyYYy.",
		".yYyyYYyyYy.",
		".yYyYYYYYYy.",
		".yYyyyyyYYy.",
		".yYYYYYyyYy.",
		".yYyyYYyyYy.",
		".yYYyyyyYYy.",
		"..yYYYYYYy..",
		"...yyyyyy...",
	},
	bag = {
		"....bb.bb...",
		"....bBBBb...",
		".....yy.....",
		"....bbbb....",
		"...bbbbbb...",
		"..bbeebbbb..",
		".bbeebbbbbb.",
		".bbebbyybbb.",
		".bbbbbyybbb.",
		".bbbbbbbbbB.",
		"..bbbbbbBB..",
		"...BBBBBB...",
	},
	claw = {
		".....gg.....",
		".....gg.....",
		"....yyyy....",
		"...yyyyyy...",
		"...YYYYYY...",
		"..gg.gg.gg..",
		".gg..gg..gg.",
		".gg..gg..gg.",
		".gg..gg..gg.",
		"..gg.gg.gg..",
		"...y.yy.y...",
		"............",
	},
	deal = {
		".....lllll..",
		"....llllkll.",
		"...llllllll.",
		"..lllyyllll.",
		".lllyyyylll.",
		"llllyllllll.",
		"lllllyylll..",
		".lllllyll...",
		"..lyyyll....",
		"...llll.....",
		"....ll......",
	},
	book = {
		".ppppppppp..",
		".pPPPPPPPpw.",
		".pPyyPPyPpw.",
		".pPyyyyyPpw.",
		".pPykykyPpw.",
		".pPyyyyyPpw.",
		".pPPyyyPPpw.",
		".pPPPPPPPpw.",
		".ppppppppPw.",
		".pwwwwwwwww.",
		".pppppppppp.",
	},
	gear = {
		"....gggg....",
		".gg.gggg.gg.",
		".gggggggggg.",
		"..ggGGGGgg..",
		"gggG....Gggg",
		"gggG....Gggg",
		"gggG....Gggg",
		"gggG....Gggg",
		"..ggGGGGgg..",
		".gggggggggg.",
		".gg.gggg.gg.",
		"....gggg....",
	},
	machine = {
		".pppppppppp.",
		".pyypyypyyp.",
		".pppppppppp.",
		".k...gg...k.",
		".k..g..g..k.",
		".k..g..g..k.",
		".k.yy..cc.k.",
		".kryyr.cc.k.",
		".pppppppppp.",
		".vvvvvvvvvv.",
		".vkkkvvrvyv.",
		".vVVVVVVVVv.",
	},
	up = {
		".....ll.....",
		"....llll....",
		"...llllll...",
		"..llllllll..",
		".llllllllll.",
		"....llll....",
		"....llll....",
		"....LLLL....",
		"............",
		"....llll....",
		"....LLLL....",
	},
	info = {
		"...cccccc...",
		".cccwwwwccc.",
		".cccwwwwccc.",
		"cccccccccccc",
		"cccwwwwwcccc",
		"ccccwwwwcccc",
		"ccccwwwwcccc",
		".cccwwwwccc.",
		".ccwwwwwwcc.",
		"...CCCCCC...",
	},
	lock = {
		"....gggg....",
		"...gg..gg...",
		"...g....g...",
		"...g....g...",
		"..YYYYYYYY..",
		"..yyyyyyyy..",
		"..yyykkyyy..",
		"..yyykkyyy..",
		"..yyyykyyy..",
		"..yyyyyyyy..",
		"..YYYYYYYY..",
	},
	-- a speech bubble, for talk prompts
	chat = {
		"..wwwwwwww..",
		".wwwwwwwwww.",
		"wwwwwwwwwwww",
		"wwkkwkkwkkww",
		"wwkkwkkwkkww",
		"wwwwwwwwwwww",
		".wwwwwwwwww.",
		"..wwwwwwww..",
		"...www......",
		"..ww........",
		".w..........",
	},
}

-- a major update's icon in the changelog, one for each of v0.1.0 to v0.10.0
local UPDATES = {
	{ "....gggg....", "..pppppppp..", ".pwwpppppPP.", ".pwkpppkpPP.", ".pppppppppP.", ".ppkkkkkppP.", ".pppppppppP.", ".PPPPPPPPPP.", "............" },
	{ ".pppppppppp.", ".pyyyyyyyyp.", ".pkkkkkkkkp.", ".pkccccccCp.", ".pkccwccccp.", ".pkkkkkkkkp.", ".vvrvvvyyvv.", ".vvvvvvvvvv.", ".vVVVVVVVVv." },
	{ ".....gg.....", "...yyyyyy...", "..gg.gg.gg..", ".gg..gg..gg.", ".g..pppp..g.", "...pwpppp...", "...pppppp...", "....pppp....", "............" },
	{ "r....y....r.", ".r...y...r..", "..rooooor...", "...oyyyyo...", "yyyyywwyyyyy", "...oyyyyo...", "..rooooor...", ".r...y...r..", "r....y....r." },
	{ "........oo..", ".......ooo..", "......ooo...", ".....ggg....", "....ggg.....", "..ppgg......", ".pppp.......", ".pppp...cc..", "..pp...cccc." },
	{ "cc..ll..yy..", "cc..ll..yy..", ".cc..ll..yy.", ".cc..ll..yy.", "..cc..ll..yy", ".cc..ll..yy.", ".cc..ll..yy.", "cc..ll..yy..", "cc..ll..yy.." },
	{ ".....ww.....", "....wwww....", "....wccw....", "....wccw....", "...pwwwwp...", "..ppwwwwpp..", "..p.oooo.p..", ".....yy.....", "............" },
	{ "............", "y....yy....y", "yy..yyyy..yy", "yyyyyyyyyyyy", "yyyryyccyyry", "yyyyyyyyyyyy", "YYYYYYYYYYYY", "............", "............" },
	{ "..cccccccc..", ".ccwwcccccc.", "cccwccccccCc", "CCCCCCCCCCCC", ".cccccccCCC.", "..ccccccCC..", "...cccCC....", "....ccC.....", ".....C......" },
	{ "..yyyyyyyy..", "yyyywyyyyyyy", "y.yywyyyyy.y", "yyyyyyyyyyyy", "...yyyyyy...", ".....YY.....", ".....YY.....", "...oooooo...", "..oooooooo.." },
}
for i, rows in UPDATES do
	ART["update_" .. i] = rows
end
-- the first build's, until the icon sheets are in
ART.star = { ".....yy.....", ".....yy.....", "....yyyy....", "yyyyyyyyyyyy", ".yyyyyyyyyy.", "..yyyyyyyy..", "...YYYYYY...", "..YYYYYYYY..", "..YYY..YYY..", ".YY......YY." }

-- the arrow cards: one arrow, turned
do
	local arrow = {
		".....aa.....",
		"....aaaa....",
		"...aaaaaa...",
		"..aaaaaaaa..",
		".aaaaaaaaaa.",
		"....aaaa....",
		"....aaaa....",
		"....aaaa....",
		"....aaaa....",
		"....bbbb....",
	}
	local function turned(rows: { string }): { string }
		local out = {}
		for x = 1, #rows[1] do
			local line = {}
			for y = #rows, 1, -1 do
				table.insert(line, string.sub(rows[y], x, x))
			end
			out[x] = table.concat(line)
		end
		return out
	end
	local hues = { up = { "c", "C" }, right = { "o", "Y" }, down = { "p", "P" }, left = { "l", "L" } }
	for _, way in { "up", "right", "down", "left" } do
		for prefix, letters in { drift_ = hues[way], gold_ = { "y", "Y" } } do
			local rows = {}
			for i, row in arrow do
				rows[i] = string.gsub(string.gsub(row, "a", letters[1]), "b", letters[2])
			end
			ART[prefix .. way] = rows
		end
		arrow = turned(arrow)
	end
	ART.drift_none = { "GG......GG", "GGG....GGG", ".GGG..GGG.", "..GGGGGG..", "...GGGG...", "...GGGG...", "..GGGGGG..", ".GGG..GGG.", "GGG....GGG", "GG......GG" }
end

Icons.Art = ART

-- what to draw for a newer icon until its sheet is uploaded
local STAND_IN = { shop = "deal", room = "machine", expand = "machine", brace = "claw" }

-- whether anything can be drawn for this name yet
function Icons.ready(name: string): boolean
	return IconPicture.ready(name) or ART[STAND_IN[name] or name] ~= nil
end

-- the picture of bag number `index` (shared/Bags); the plain bag until it has its own
function Icons.bag(index: number): string
	local own = `bag_{index}`
	return if IconPicture.ready(own) then own else "bag"
end

-- the icon in pixel art, which needs no upload; empty for a name that has none
local function pixelArt(name: string, size: number, parent: Instance?, drawn: { string }?): ViewportFrame
	local view = Instance.new("ViewportFrame")
	view.Name = "Icon_" .. name
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromOffset(size, size)
	view.Ambient = Color3.fromRGB(175, 175, 185)
	view.LightColor = Color3.fromRGB(255, 250, 240)
	view.LightDirection = Vector3.new(-0.3, -1, 0.6)

	local rows = drawn or ART[STAND_IN[name] or name]
	if rows then
		local width, height = #rows[1], #rows
		for y, row in rows do
			local x = 1
			while x <= width do
				local letter = string.sub(row, x, x)
				local run = 1
				while x + run <= width and string.sub(row, x + run, x + run) == letter do
					run += 1
				end
				local color = PALETTE[letter]
				if color then
					local part = Instance.new("Part")
					part.Anchored = true
					part.Material = Enum.Material.SmoothPlastic
					part.Color = color
					part.Size = Vector3.new(run - 0.08, 0.92, 3)
					-- x is mirrored because the camera looks along +Z
					part.CFrame = CFrame.new(width / 2 - (x - 1) - run / 2, height / 2 - y + 0.5, 0)
					part.Parent = view
				end
				x += run
			end
		end
	end

	-- a long lens far away keeps the voxels square
	local camera = Instance.new("Camera")
	camera.FieldOfView = 10
	local distance = 13.6 / (2 * math.tan(math.rad(5)))
	local eye = Vector3.new(math.sin(0.42), math.sin(0.32), -math.cos(0.42)).Unit * distance
	camera.CFrame = CFrame.lookAt(eye, Vector3.zero)
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent
	return view
end

-- what shows while an icon's sheet is loading: its pixel art, its family's, or a simple shape
local FAMILY = { bag = "bag", claw = "claw", coins = "coin" }
local SIMPLE: { [string]: { string } } = {
	star = { ".....yy.....", ".....yy.....", "....yyyy....", "yyyyyyyyyyyy", ".yyyyyyyyyy.", "..yyyyyyyy..", "...YYYYYY...",
		"..YYYYYYYY..", "..YYY..YYY..", ".YY......YY." },
	play = { "..ww........", "..wwww......", "..wwwwww....", "..wwwwwwww..", "..wwwwwwwww.", "..gggggggg..", "..gggggg....",
		"..gggg......", "..gg........" },
	check = { "..........l.", ".........lll", "........lll.", ".l.....lll..", "lll...lll...", ".lll.lll....", "..LLLLL.....",
		"...LLL......", "....L......." },
	plus = { "....wwww....", "....wwww....", "....wwww....", "wwwwwwwwwwww", "wwwwwwwwwwww", "gggggggggggg", "....wwww....",
		"....wwww....", "....gggg...." },
}
SIMPLE.unlock = ART.lock
local function standIn(name: string): (Instance) -> GuiObject
	return function(parent)
		local family = FAMILY[string.match(name, "^%a+") or ""]
		local known = if ART[STAND_IN[name] or name] then name else family
		local view = pixelArt(known or name, 0, parent, if known then nil else SIMPLE[name] or SIMPLE.star)
		view.Size = UDim2.fromScale(1, 1)
		return view
	end
end

-- a square picture of the named icon; names with no picture yet give an empty square
function Icons.new(name: string, size: number, parent: Instance?): GuiObject
	local picture = IconPicture.new(name)
	if not picture then
		return pixelArt(name, size, parent)
	end
	picture.Size = UDim2.fromOffset(size, size)
	picture.Parent = parent
	Preload.cover(picture, standIn(name))
	return picture
end

-- the card art of a trait or size ("trait_golden"), its small icon until that is loaded; nil when not uploaded
function Icons.card(name: string, size: number, parent: Instance?): ImageLabel?
	local picture = CardPicture.new(name, size, parent)
	if picture then
		Preload.cover(picture, function(label)
			local icon = Icons.new(name, size, label) :: any
			icon.Size = UDim2.fromScale(1, 1)
			return icon
		end)
	end
	return picture
end

return Icons
