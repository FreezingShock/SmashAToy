-- The way into a player's Arcade, on the hall side of the door wall: cabinet-side pillars,
-- painted wings with pixel posters, a marquee with the owner's name and an arcade machine on top,
-- all in the Arcade's colour. Everything stays within 22 studs of the door centre.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Fonts = require(Shared.Fonts)
local FloorArrow = require(Shared.FloorArrow)
local Layout = require(Shared.MapLayout)
local Rooms = require(Shared.Rooms)
local Build = require(script.Parent.Build)
local Lights = require(script.Parent.Lights)
local WinterEntrance = require(script.Parent.WinterEntrance)

local Entrance = {}

local HEIGHT, THICK = Layout.wall.height, Layout.wall.thickness
local DOOR = Layout.door
local HALF = Layout.roomSize / 2
local LOT_W, LOT_D = Rooms.size(Rooms.MAX)

local DARK = Color3.fromRGB(34, 36, 52)
local BLACK = Color3.fromRGB(14, 13, 24)
local PLUM = Color3.fromRGB(66, 36, 78)
local STEEL = Color3.fromRGB(154, 167, 184)
local GOLD = Color3.fromRGB(255, 200, 60)
local WHITE = Color3.fromRGB(250, 250, 255)

-- pixel pictures, top row first: "#" in the Arcade's colour, "o" white, "g" gold, "." nothing
local PICTURES = {
	-- the machine's screen: a grinning toy cube being smashed to bits
	screen = {
		"g...####...g",
		".o.######.o.",
		"...#o##o#...",
		"o..######..o",
		"...#oooo#...",
		".o.######.o.",
		"g...#..#...g",
	},
	-- the lettering on top of the machine
	play = {
		"###.#...###.#.#",
		"#.#.#...#.#.#.#",
		"###.#...###..#.",
		"#...#...#.#..#.",
		"#...###.#.#..#.",
	},
	-- left poster: a hammer
	hammer = {
		".ooooo..",
		"ooooooo.",
		"ooooooo.",
		".oo#oo..",
		"...#....",
		"...#..g.",
		"...#.ggg",
		"...#..g.",
	},
	-- right poster: a claw reaching for a prize
	claw = {
		"...oo...",
		"...oo...",
		".oooooo.",
		"oo....oo",
		"o.####.o",
		"..#gg#..",
		"..#gg#..",
		"..####..",
	},
}

function Entrance.build(front: Instance, origin: CFrame, accent: Color3): TextLabel
	local deep = accent:Lerp(Color3.new(0, 0, 0), 0.72)
	local paint = accent:Lerp(Color3.new(0, 0, 0), 0.42)
	local face = HALF + THICK -- the wall's hall side
	local neon = Enum.Material.Neon

	-- `z` is how far the middle of the part stands out from the wall
	local function part(name: string, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, material: Enum.Material?): Part
		return Build.part(front, {
			Name = name,
			Size = Vector3.new(w, h, d),
			CFrame = origin * CFrame.new(x, y, face + z),
			Color = color,
			Material = material or Enum.Material.SmoothPlastic,
			CastShadow = math.max(w, h) >= 4 and material ~= neon,
		})
	end
	local function ball(name: string, size: number, x: number, y: number, z: number, color: Color3): Part
		local p = part(name, size, size, size, x, y, z, color, neon)
		p.Shape = Enum.PartType.Ball
		return p
	end
	local function picture(rows: { string }, x: number, y: number, z: number, pixel: number)
		for r, row in rows do
			for c = 1, #row do
				local mark = string.sub(row, c, c)
				if mark ~= "." then
					local color = if mark == "#" then accent elseif mark == "g" then GOLD else WHITE
					local p = part("Pixel", pixel, pixel, 0.12, x + (c - (#row + 1) / 2) * pixel, y + ((#rows + 1) / 2 - r) * pixel, z, color, neon)
					p.CanCollide = false
				end
			end
		end
	end
	local function surfaceLight(p: Part, lightFace: Enum.NormalId, range: number, brightness: number)
		local light = Instance.new("SurfaceLight")
		light.Face = lightFace
		light.Angle = 130
		light.Range = range
		light.Brightness = brightness * Lights.LAMPS
		light.Color = p.Color
		light.Shadows = false
		light.Parent = p
	end

	-- the door wall itself, as wide as the whole lot
	local side = LOT_W / 2 + THICK - DOOR.width / 2
	for _, sx in { -1, 1 } do
		part("FrontWall", side, HEIGHT, THICK, sx * (DOOR.width / 2 + side / 2), HEIGHT / 2, -THICK / 2, PLUM, Enum.Material.Brick)
		-- 0.1 proud of the wall's end and 1.1 round the corner, so no brick shows beside the door
		part("Jamb", 1.2, DOOR.height, 1.9, sx * (DOOR.width / 2 + 0.5), DOOR.height / 2, -THICK / 2, accent, neon)
	end
	part("Lintel", DOOR.width, HEIGHT - DOOR.height, THICK, 0, (HEIGHT + DOOR.height) / 2, -THICK / 2, PLUM, Enum.Material.Brick)
	part("LintelGlow", DOOR.width + 2.3, 0.6, 2, 0, DOOR.height, -THICK / 2, accent, neon)
	-- the ground behind the walls, seen only from above until the room grows over it
	Build.part(front, {
		Name = "Lot",
		Size = Vector3.new(LOT_W + 2 * THICK, 0.8, LOT_D),
		CFrame = origin * CFrame.new(0, -0.65, HALF - LOT_D / 2),
		Color = DARK,
	})

	-- pillars shaped like the sides of a giant cabinet
	for _, sx in { -1, 1 } do
		local x = sx * (DOOR.width / 2 + 1.9)
		part("Pillar", 2.8, DOOR.height, 2.6, x, DOOR.height / 2, 1.3, deep)
		part("PillarBase", 3.4, 1, 3, x, 0.5, 1.5, BLACK, Enum.Material.Metal)
		part("PillarBand", 3.1, 0.5, 2.8, x, 3, 1.4, STEEL, Enum.Material.Metal)
		for _, dx in { -0.85, 0.85 } do
			part("PillarTube", 0.3, 7.6, 0.2, x + dx, 7.4, 2.68, accent, neon)
		end
		for i, y in { 5.2, 6.6, 8 } do
			ball("PillarLamp", 0.75, x, y, 2.7, if i == 2 then WHITE else accent)
		end

		-- painted wing with racing steps and a lit pixel poster
		local wx = sx * 15.6
		part("Wing", 9, DOOR.height - 0.8, 0.4, wx, DOOR.height / 2 + 0.2, 0.2, paint)
		part("WingSkirt", 9, 1.2, 0.8, wx, 0.6, 0.4, BLACK, Enum.Material.Metal)
		for i = 0, 2 do
			local run = 7.6 - i * 2
			part("Stripe", run, 0.45, 0.2, sx * (11.6 + run / 2), 2 + i * 0.75, 0.45, if i == 1 then WHITE else accent)
		end
		part("PosterFrame", 6.4, 6.4, 0.4, wx, 8, 0.55, STEEL, Enum.Material.Metal)
		part("Poster", 5.8, 5.8, 0.2, wx, 8, 0.8, BLACK)
		picture(if sx < 0 then PICTURES.hammer else PICTURES.claw, wx, 8, 0.96, 0.6)

		part("EdgeTube", 0.6, HEIGHT - 2.4, 0.8, sx * 20.6, (HEIGHT - 2.4) / 2 + 0.6, 0.4, accent, neon)
		ball("EdgeCap", 1.3, sx * 20.6, HEIGHT - 1.4, 0.6, WHITE)
	end

	-- the marquee over the door
	local low, high = DOOR.height + 0.2, DOOR.height + 4.8
	local mid = (low + high) / 2
	part("Marquee", 36, high - low, 2.2, 0, mid, 1.1, deep)
	-- the trims stick out 0.05 past the marquee's top and bottom, so their faces are never level
	for _, y in { low + 0.15, high - 0.15 } do
		part("MarqueeTrim", 36.4, 0.4, 2.6, 0, y, 1.3, accent, neon)
	end
	for _, x in { -18, 18 } do
		part("MarqueeEnd", 1.2, high - low + 0.6, 2.8, x, mid, 1.4, accent)
	end
	local board = part("Sign", 30, high - low - 1, 0.3, 0, mid, 2.35, BLACK)
	-- running bulbs round the name; client/Marquee chases them
	local step = 0
	local function bulb(x: number, y: number)
		local b = ball("Bulb", 0.55, x, y, 2.5, if step % 3 == 0 then WHITE else accent)
		b.CanCollide = false
		b:SetAttribute("Step", step % 3)
		b:SetAttribute("Accent", accent)
		b:AddTag("MarqueeBulb")
		step += 1
	end
	for i = 0, 20 do
		bulb(-16 + i * 1.6, high - 0.75)
	end
	for i = 20, 0, -1 do
		bulb(-16 + i * 1.6, low + 0.75)
	end
	for _, x in { -16.6, 16.6 } do
		bulb(x, mid)
	end
	-- pillar to pillar and back to the wall, so no brick shows under the marquee
	local under = part("MarqueeLamp", DOOR.width + 1, 0.3, 2.15, 0, low - 0.1, 1.075, accent, neon)
	surfaceLight(under, Enum.NormalId.Bottom, 18, 2.2)

	-- the arcade machine that stands on the marquee
	local base, WIDE, OUT = high, 1.35, 1
	local function cab(name: string, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, material: Enum.Material?): Part
		local p = part(name, w * WIDE, h, d, x * WIDE, base + y, z + OUT, color, material)
		p.CanCollide = false
		return p
	end
	for _, sx in { -1, 1 } do
		cab("LogoSide", 0.6, 4.4, 2.4, sx * 2.7, 2.2, 1.2, accent)
		cab("LogoSideTop", 0.6, 2.6, 1.8, sx * 2.7, 5.5, 0.9, accent)
		cab("LogoEdge", 0.2, 4.4, 0.2, sx * 2.7, 2.2, 2.5, WHITE, neon)
		-- speed lines bursting out on both sides
		for i, long in { 3.4, 5, 3.4 } do
			cab("Burst", long, 0.35, 0.2, sx * (4.4 + long / 2), 1.6 + i * 1.25, 0.15, accent, neon)
		end
		ball("BurstStar", 0.7, sx * 10.4, base + 5.9, 0.4, WHITE)
	end
	cab("LogoBody", 4.8, 6.6, 1.2, 0, 3.3, 0.6, deep)
	cab("LogoKick", 4.8, 1.2, 1.8, 0, 0.6, 0.9, BLACK)
	cab("CoinDoor", 1.6, 0.9, 0.15, 0, 0.6, 1.88, STEEL, Enum.Material.Metal)
	for _, x in { -0.35, 0.35 } do
		cab("CoinSlot", 0.18, 0.55, 0.1, x, 0.6, 2, GOLD, neon)
	end
	cab("Deck", 5, 0.45, 2.6, 0, 1.45, 1.3, STEEL, Enum.Material.Metal)
	cab("Stick", 0.22, 0.8, 0.22, -1.3, 2.05, 2.1, BLACK)
	ball("StickBall", 0.8, -1.3 * WIDE, base + 2.6, 2.1 + OUT, accent)
	ball("Button", 0.6, 0.7 * WIDE, base + 1.85, 2.2 + OUT, WHITE)
	ball("Button", 0.6, 1.5 * WIDE, base + 1.85, 2.2 + OUT, GOLD)
	cab("ScreenBezel", 4.4, 2.9, 0.3, 0, 3.6, 1.35, BLACK)
	cab("Screen", 3.9, 2.6, 0.15, 0, 3.6, 1.55, Color3.fromRGB(24, 28, 74))
	picture(PICTURES.screen, 0, base + 3.6, 1.66 + OUT, 0.37)
	local marquee = cab("LogoMarquee", 4.8, 1.3, 2, 0, 5.65, 1, accent, neon)
	surfaceLight(marquee, Enum.NormalId.Back, 8, 0.6)
	for r, row in PICTURES.play do
		for c = 1, #row do
			if string.sub(row, c, c) == "#" then
				part("LogoLetter", 0.26, 0.2, 0.1, (c - (#row + 1) / 2) * 0.26, base + 5.65 + (3 - r) * 0.2, 2.04 + OUT, BLACK).CanCollide = false
			end
		end
	end
	cab("LogoCap", 5.4, 0.3, 2.2, 0, 6.45, 1.1, BLACK)

	-- one solid arrow pointing in, on the runner that Surfaces lays from the door to the belt
	local function mat(name: string, w: number, d: number, x: number, z: number, y: number, color: Color3, material: Enum.Material?): Part
		local p = part(name, w, 0.04, d, x, y, z, color, material)
		p.CanCollide = false
		p.CanQuery = false
		return p
	end
	for _, piece in FloorArrow.pieces(1.5, 3.2, 2.1, 2.6, 0.04) do
		-- the shared arrow points +Z; turned about, it points in through the door
		local x, z, size = -piece.pos[1], 3.6 - piece.pos[3], piece.size
		local arrow = mat("Arrow", size[1], size[3], x, z, 0.09, accent, neon)
		arrow.Size = Vector3.new(size[1], size[2], size[3])
		if piece.shape then
			arrow.Shape = Enum.PartType.Wedge
		end
		arrow.CFrame *= CFrame.Angles(0, math.pi, 0)
			* CFrame.Angles(math.rad(piece.rot[1]), math.rad(piece.rot[2]), math.rad(piece.rot[3]))
	end

	local sign = Build.label(board, "OPEN ARCADE", accent:Lerp(Color3.new(1, 1, 1), 0.55))
	sign.FontFace = Fonts.heading
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = deep
	stroke.Parent = sign
	WinterEntrance.build(front, origin)
	return sign
end

return Entrance
