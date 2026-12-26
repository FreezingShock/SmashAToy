-- The pixel pictures on the walls, floors and banners. All original.
local Kit = require(script.Parent.Kit)

local Art = {}

local K, W, R, Y, G, B, P, A, O = Kit.INK, Kit.WHITE, Kit.RED, Kit.YELLOW, Kit.GOLD, Kit.BLUE, Kit.PINK, Kit.AQUA, Kit.WOOD
Art.colors = { k = K, w = W, r = R, y = Y, g = G, b = B, p = P, a = A, o = O }

Art.hammer = {
	"..rrrrrr..",
	".rrrrrrrr.",
	".rwrrrrrr.",
	".rrrrrrrr.",
	"..rroorr..",
	"....oo....",
	"....oo....",
	"....oo....",
	"....gg....",
}
Art.star = {
	"....yy....",
	"....yy....",
	"...yyyy...",
	"yyyywyyyyy",
	".yyywyyyy.",
	"..yyyyyy..",
	"..yyyyyy..",
	".yyy..yyy.",
	".yy....yy.",
}
Art.heart = {
	".ppp..ppp.",
	"ppppppppp.",
	"pwwpppppp.",
	"pwpppppppp",
	"pppppppppp",
	".pppppppp.",
	"..pppppp..",
	"...pppp...",
	"....pp....",
}
Art.rocket = {
	"....rr....",
	"...rrrr...",
	"...wwww...",
	"...waaw...",
	"...waaw...",
	"..rwwwwr..",
	".rrwwwwrr.",
	".r..gg..r.",
	"....yy....",
}
-- a jelly blob with a crown, one of ours
Art.blob = {
	"...y.yy.y.",
	"...yyyyyy.",
	"...aaaaaa.",
	"..aaaaaaaa",
	".aawkaawka",
	".aakkaakka",
	"aaaaaaaaaa",
	"aaaapppaaa",
	".aaaaaaaa.",
}
Art.coin = {
	"...gggg...",
	"..gyyyyg..",
	".gyywwyyg.",
	".gyyggyyg.",
	".gyyggyyg.",
	".gyyyyyyg.",
	"..gyyyyg..",
	"...gggg...",
}
Art.bolt = {
	".....yyy..",
	"....yyy...",
	"...yyy....",
	"..yyyyyy..",
	"....yyy...",
	"...yyy....",
	"..yy......",
	".y........",
}
-- a toy box bursting into cubes
Art.burst = {
	"r...yy...b",
	".p..yy..a.",
	"..........",
	".gggggggg.",
	".gwwggwwg.",
	".gggrrggg.",
	".ggrrrrgg.",
	".gggggggg.",
}

return Art
