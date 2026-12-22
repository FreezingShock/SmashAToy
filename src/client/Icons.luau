-- Icons by name. The full set (docs/reference/icons.md) comes from uploaded sheets.
-- Until a sheet has an id in IconIds, the names in ART below are drawn in a ViewportFrame.
-- ART is pixel art from art/ui/vox.py; each letter is a color, '.' is empty.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local IconIds = require(Shared:WaitForChild("IconIds"))
local IconSheet = require(Shared:WaitForChild("IconSheet"))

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
}

Icons.Art = ART

-- the uploaded picture, or nil while its sheet has no id
local function fromSheet(name: string, size: number, parent: Instance?): ImageLabel?
	local cell = IconSheet.Icons[name]
	local id = if cell then IconIds[cell[1]] else nil
	if not id or id == 0 then
		return nil
	end
	local label = Instance.new("ImageLabel")
	label.Name = "Icon_" .. name
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromOffset(size, size)
	label.Image = "rbxassetid://" .. id
	label.ImageRectSize = Vector2.new(IconSheet.Cell, IconSheet.Cell)
	label.ImageRectOffset = Vector2.new(cell[2] * IconSheet.Cell, cell[3] * IconSheet.Cell)
	label.Parent = parent
	return label
end

-- a square picture of the named icon; names with no picture yet give an empty square
function Icons.new(name: string, size: number, parent: Instance?): GuiObject
	local label = fromSheet(name, size, parent)
	if label then
		return label
	end
	local view = Instance.new("ViewportFrame")
	view.Name = "Icon_" .. name
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromOffset(size, size)
	view.Ambient = Color3.fromRGB(175, 175, 185)
	view.LightColor = Color3.fromRGB(255, 250, 240)
	view.LightDirection = Vector3.new(-0.3, -1, 0.6)

	local rows = ART[name]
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

return Icons
