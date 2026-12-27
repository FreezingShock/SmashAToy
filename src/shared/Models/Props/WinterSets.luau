-- The winter furniture and scenes: benches, lamp posts, candy canes, the cocoa cart, the skating pond,
-- snowmen, a sled of presents and the snow ring round the spawn pad.
local Frost = require(script.Parent.Frost)
local Kit = require(script.Parent.Kit)
local Winter = require(script.Parent.Parent.Parent.Winter)

local WinterSets = {}

local SNOWY = { material = "Snow" }
local ORANGE = { 255, 138, 44 }

-- a candy-striped post from y0 up, `n` stripes of height h
local function stripes(s: any, x: number, z: number, y0: number, n: number, h: number, w: number)
	for i = 0, n - 1 do
		s.box("Stripe", x, y0 + (i + 0.5) * h, z, w + i % 2 * 0.04, h, w + i % 2 * 0.04, if i % 2 == 0 then Winter.RED else Winter.WHITE, { collide = w > 0.7 })
	end
end

local function flake(s: any, x: number, y: number, z: number, p: number, depth: number)
	local rows = { "..#.#.#..", "...###...", "#...#...#", ".#..#..#.", "#########", ".#..#..#.", "#...#...#", "...###...", "..#.#.#.." }
	Kit.pixels(s, rows, { ["#"] = Winter.CYAN }, p, x, y - 4.5 * p, z, depth, Kit.NEON)
end

local function snowman(s: any, ox: number, oz: number, k: number, look: { hat: string, scarf: { number }, turn: number }, fine: boolean)
	local t = math.rad(look.turn)
	local function p(name: string, u: number, y: number, v: number, w: number, h: number, d: number, color: { number }, extra: any?, rz: number?)
		local props = table.clone(extra or Kit.SOFT)
		props.rot = { 0, look.turn, rz or 0 }
		s.box(name, ox + (u * math.cos(t) + v * math.sin(t)) * k, y * k, oz + (-u * math.sin(t) + v * math.cos(t)) * k, w * k, h * k, d * k, color, props)
	end
	-- each ball is three crossed slabs, so it reads round
	local function ball(y: number, size: number, color: { number }, solid: boolean)
		local look_ = { material = "Snow", collide = solid }
		if fine then -- or, for the mesh, a proper voxel ball in nine layers
			for layer = -4, 4 do
				local wide = size * math.sqrt(1 - (layer / 4.9) ^ 2)
				for _, cut in { { 1, 0.5 }, { 0.86, 0.72 }, { 0.72, 0.86 }, { 0.5, 1 } } do
					p("Snowball", 0, y + layer * size * 0.104, 0, wide * cut[1], size * 0.106, wide * cut[2], color, Frost.SNOWY)
				end
			end
			return
		end
		p("Snowball", 0, y, 0, size, size * 0.62, size * 0.74, color, look_)
		p("Snowball", 0, y, 0, size * 0.74, size * 0.63, size, color, look_)
		p("Snowball", 0, y, 0, size * 0.76, size * 0.88, size * 0.76, color, { material = "Snow", collide = false })
	end
	ball(1.4, 3.5, Winter.SNOW[2], true)
	ball(3.7, 2.7, Winter.SNOW[1], true)
	ball(5.6, 2.1, Winter.SNOW[1], false)
	p("Skirt", 0, 0.16, 0, 4.1, 0.36, 4.1, Winter.SNOW[1], Frost.SNOWY)
	p("Scarf", 0, 4.72, 0, 2.05, 0.46, 2.05, look.scarf, Kit.CLOTH)
	p("ScarfEnd", 0.62, 3.9, 1.3, 0.52, 1.5, 0.24, look.scarf, Kit.CLOTH, 7)
	p("ScarfTip", 0.72, 3.22, 1.31, 0.56, 0.2, 0.28, Winter.WHITE, Kit.CLOTH, 7)
	for _, u in { -0.42, 0.42 } do
		p("Eye", u, 5.95, 1.06, 0.3, 0.34, 0.16, Frost.COAL)
	end
	for i, m in { { -0.5, 5.32 }, { -0.25, 5.2 }, { 0, 5.16 }, { 0.25, 5.2 }, { 0.5, 5.32 } } do
		if fine or i % 2 == 1 then
			p("Smile", m[1], m[2], 1.05, 0.16, 0.16, 0.14, Frost.COAL)
		end
	end
	p("Nose", 0, 5.62, 1.4, 0.32, 0.32, 0.7, ORANGE)
	p("NoseTip", 0, 5.62, 1.88, 0.19, 0.19, 0.4, ORANGE)
	for _, y in { 3.35, 4.05 } do
		p("Button", 0, y, 1.38, 0.28, 0.28, 0.16, Frost.COAL)
	end
	for _, side in { -1, 1 } do
		p("Arm", side * 1.95, 4.1, 0, 1.6, 0.2, 0.2, Frost.BARK, nil, side * 28)
		p("Finger", side * 2.66, 4.62, 0, 0.5, 0.13, 0.13, Frost.BARK, nil, side * 74)
		p("Finger", side * 2.82, 4.4, 0, 0.46, 0.13, 0.13, Frost.BARK, nil, side * -6)
	end
	if look.hat == "top" then
		p("Brim", 0, 6.62, 0, 2.5, 0.24, 2.5, Frost.COAL)
		p("Hat", 0, 7.35, 0, 1.6, 1.4, 1.6, Frost.COAL)
		p("HatBand", 0, 6.96, 0, 1.68, 0.34, 1.68, Winter.RED, Kit.CLOTH)
		p("HatSnow", 0, 8.12, 0, 1.36, 0.24, 1.4, Winter.SNOW[1], Frost.SNOWY)
	elseif look.hat == "beanie" then
		p("Cuff", 0, 6.56, 0, 1.9, 0.44, 1.9, Winter.WHITE, Kit.CLOTH)
		p("Beanie", 0, 7, 0, 1.7, 0.6, 1.7, look.scarf, Kit.CLOTH)
		p("Beanie", 0, 7.44, 0, 1.2, 0.36, 1.2, look.scarf, Kit.CLOTH)
		p("Pompom", 0, 7.86, 0, 0.62, 0.62, 0.62, Winter.WHITE, Kit.CLOTH)
	else -- a bucket, put on crooked
		p("Bucket", 0.1, 7, 0, 1.6, 1.1, 1.6, Kit.BLUE, { material = "Metal", collide = false }, 9)
		p("BucketRim", 0.02, 6.5, 0, 1.85, 0.2, 1.85, Kit.STEEL, { material = "Metal", collide = false }, 9)
	end
end

function WinterSets.props(add: (string, string, { any }) -> (), fine: boolean)
	-- a park bench on candy cane legs, snow on its back and one end of the seat
	for n, bench in { { "winter_bench_red", Winter.RED, Winter.GOLD }, { "winter_bench_blue", Winter.CYAN, Winter.CYAN } } do
		local s = Kit.new()
		for i = -1, 1 do
			s.box("Slat", 0, 1.75, i * 0.86 + 0.15, 8.4, 0.34, 0.72, Kit.WOOD, Kit.WOODEN)
		end
		for i = 0, 1 do
			s.box("Back", 0, 2.75 + i * 0.95, -1.45 - i * 0.18, 8.4, 0.7, 0.3, Kit.WOOD, { material = "WoodPlanks", rot = { -11, 0, 0 } })
		end
		s.box("Beam", 0, 1.36, 0.2, 8.4, 0.3, 0.5, Frost.NIGHT)
		for _, side in { -1, 1 } do
			for _, z in { -1.3, 1.35 } do
				for i = 0, 1 do
					s.box("Leg", side * 4.45, 0.6 + i * 1.2, z, 0.62 + i % 2 * 0.03, 1.2, 0.62 + i % 2 * 0.03, if i % 2 == 0 then Winter.WHITE else Winter.RED)
				end
			end
			s.box("EndBack", side * 4.45, 3.15, -1.5, 0.6, 1.6, 0.56, Winter.WHITE)
			s.box("Arm", side * 4.45, 2.52, 0.02, 0.8, 0.26, 3.4, Frost.NIGHT)
			s.box("ArmSnow", side * 4.45, 2.74, 0.1 + side * 0.2, 0.7, 0.24, 2.3, Winter.SNOW[1], Frost.SNOWY)
		end
		s.box("Underglow", 0, 0.16, 0, 8.2, 0.14, 2.2, bench[3] :: { number }, Kit.NEON)
		s.box("BackSnow", 0, 4.16, -1.72, 8.7, 0.32, 0.62, Winter.SNOW[1], Frost.SNOWY)
		local roll = Frost.dice(60 + n)
		for i = 1, if fine then 9 else 2 do
			s.box("SnowLump", roll(-3.9, 3.9), 4.36 + i * 0.012, -1.72, roll(0.7, 1.7), roll(0.2, 0.34), roll(0.4, 0.58), Winter.SNOW[i % 2 + 1], Frost.SNOWY)
		end
		s.box("SeatSnow", if n == 1 then 2.9 else -2.9, 2.03, -0.1, 2.3, 0.26, 2.2, Winter.SNOW[2], Frost.SNOWY)
		s.box("SeatSnow", if n == 1 then 3.4 else -3.4, 2.2, -0.3, 1.2, 0.26, 1.5, Winter.SNOW[1], Frost.SNOWY)
		-- a blanket over the back, left for whoever is cold
		local at = if n == 1 then -2 else 2
		s.box("Blanket", at, 3.34, -1.36, 2, 1.5, 0.12, bench[2] :: { number }, { material = "Fabric", collide = false, rot = { -11, 0, 0 } })
		s.box("BlanketStripe", at, 3.0, -1.27, 2.03, 0.24, 0.13, Winter.WHITE, { material = "Fabric", collide = false, rot = { -11, 0, 0 } })
		s.box("BlanketStripe", at, 3.55, -1.38, 2.03, 0.24, 0.13, Winter.WHITE, { material = "Fabric", collide = false, rot = { -11, 0, 0 } })
		Frost.icicles(s, -4, 1.18, 4, 1.18, 1.58, if fine then 13 else 4, 0.55, 70 + n)
		add(bench[1] :: string, "Snowy bench", s.parts)
	end

	-- A lamp post with a lantern, a bow and lights wound up it. Only the plaza's own cast light: a
	-- phone can carry a dozen more lights in the hall, not twenty.
	for id, reach in { winter_lamp = 0, winter_lamp_lit = 15 } do
		local s = Kit.new()
		s.box("Foot", 0, 0.3, 0, 1.7, 0.6, 1.7, Frost.NIGHT)
		s.box("FootSnow", 0, 0.5, 0, 2.2, 0.34, 2.1, Winter.SNOW[1], { material = "Snow", collide = false, rot = { 0, 24, 0 } })
		s.box("Pole", 0, 4.3, 0, 0.44, 7.6, 0.44, Frost.NIGHT, Kit.METAL)
		s.box("Collar", 0, 7.95, 0, 1.2, 0.28, 1.2, Frost.NIGHT, Kit.METAL)
		s.box("Lantern", 0, 8.85, 0, 1.4, 1.55, 1.4, { 255, 222, 158 }, { material = "Neon", collide = false, light = if reach > 0 then reach else nil })
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				s.box("Rib", x * 0.72, 8.85, z * 0.72, 0.2, 1.6, 0.2, Frost.NIGHT, Kit.SOFT)
			end
		end
		s.box("Roof", 0, 9.72, 0, 1.9, 0.24, 1.9, Frost.NIGHT, Kit.SOFT)
		Frost.cap(s, 0, 9.83, 0, 1.8, 1.8, 81, 2, 0.34)
		Frost.icicles(s, -0.85, 0.94, 0.85, 0.94, 9.62, if fine then 3 else 2, 0.6, 82)
		Frost.icicles(s, -0.85, -0.94, 0.85, -0.94, 9.62, if fine then 3 else 2, 0.6, 83)
		for i = 0, 5 do
			Frost.bulb(s, math.cos(i * 1.7) * 0.36, 1.3 + i * 1.02, math.sin(i * 1.7) * 0.36, 0.3, i)
		end
		-- a sprig and a bow at the top of the pole
		for _, side in { -1, 1 } do
			s.box("Sprig", side * 0.5, 7.2, 0.32, 0.95, 0.34, 0.3, Winter.PINE[2], { collide = false, rot = { 0, 0, side * 24 } })
			s.box("Bow", side * 0.3, 7.02, 0.5, 0.5, 0.38, 0.2, Winter.RED, { collide = false, rot = { 0, 0, side * 20 } })
			s.box("BowTail", side * 0.18, 6.6, 0.46, 0.2, 0.62, 0.12, Winter.RED, { collide = false, rot = { 0, 0, side * 12 } })
		end
		add(id, "Lantern post", s.parts)
	end

	do -- a candy cane as tall as a door, a bow on it, standing in snow
		local s = Kit.new()
		stripes(s, 0, 0, 0.1, 8, 0.86, 0.8)
		local bend = { { 0.28, 7.32, 42 }, { 0.98, 7.86, 8 }, { 1.76, 7.7, -34 }, { 2.16, 7.02, -80 } }
		for i, b in bend do
			s.box("Crook", b[1], b[2], 0, 0.95, 0.8, 0.8 + i % 2 * 0.04, if i % 2 == 1 then Winter.RED else Winter.WHITE, { collide = false, rot = { 0, 0, b[3] } })
		end
		s.box("CaneSnow", 1.05, 8.32, 0, 1.3, 0.24, 0.66, Winter.SNOW[1], Frost.SNOWY)
		s.box("Mound", 0, 0.2, 0, 2.3, 0.46, 2.1, Winter.SNOW[1], { material = "Snow", collide = false, rot = { 0, 18, 0 } })
		s.box("Mound", 0.1, 0.42, 0, 1.5, 0.4, 1.4, Winter.SNOW[2], { material = "Snow", collide = false, rot = { 0, 50, 0 } })
		for _, side in { -1, 1 } do
			s.box("Bow", side * 0.42, 4.9, 0.56, 0.7, 0.56, 0.24, Winter.GOLD, { collide = false, rot = { 0, 0, side * 22 } })
			s.box("BowTail", side * 0.24, 4.28, 0.5, 0.26, 0.86, 0.14, Winter.GOLD, { collide = false, rot = { 0, 0, side * 14 } })
		end
		s.box("BowKnot", 0, 4.86, 0.6, 0.32, 0.36, 0.3, Winter.GOLD, Kit.SOFT)
		add("winter_cane", "Candy cane", s.parts)
	end

	do -- three snowmen: the tall one is showing the small ones the pond
		for _, one in { { "winter_snowman", "top", Winter.RED, 1 }, { "winter_snowman_small", "beanie", Winter.CYAN, 0.72 }, { "winter_snowman_bucket", "bucket", Kit.GREEN, 0.84 } } do
			local s = Kit.new()
			snowman(s, 0, 0, one[4] :: number, { hat = one[2] :: string, scarf = one[3] :: { number }, turn = 0 }, fine)
			add(one[1] :: string, "Snowman", s.parts)
		end
	end

	do -- the skating pond: an oval of ice 28 by 18, cracks, skate tracks and a frozen flake in the middle
		local s = Kit.new()
		local rows = { { 17, 28 * 0.52, 1 }, { 13.4, 28 * 0.78, 2 }, { 8.6, 28 * 0.94, 3 }, { 4, 28, 4 } }
		for _, r in rows do
			s.box("Ice", 0, 0.085 + r[3] * 0.006, 0, r[2], 0.1, r[1], { 150, 210, 246 }, { material = "Ice", collide = false })
		end
		for _, c in { { -7, 2, 6, 24 }, { -4.6, 3.6, 3, -38 }, { 6, -3, 7, -18 }, { 8.6, -1.4, 3, 44 }, { 2, 5.6, 4, 8 } } do
			s.box("Crack", c[1], 0.17, c[2], c[3], 0.03, 0.12, Winter.WHITE, { collide = false, rot = { 0, c[4], 0 } })
		end
		-- a figure eight cut by a skater
		local lx, lz
		local steps = if fine then 44 else 26
		for i = 0, steps do
			local t = i / steps * math.pi * 2
			local x, z = math.sin(t) * 9.6, math.sin(2 * t) * 4.3
			if lx then
				local dx, dz = x - lx, z - lz
				s.box("Track", (x + lx) / 2, 0.165 + i % 2 * 0.004, (z + lz) / 2, math.sqrt(dx * dx + dz * dz) + 0.05, 0.03, 0.14, { 226, 244, 255 },
					{ collide = false, rot = { 0, math.deg(math.atan2(-dz, dx)), 0 } })
			end
			lx, lz = x, z
		end
		add("winter_pond", "Skating pond", s.parts)
	end

	do -- skates left at the edge
		local s = Kit.new()
		for i, at in { { -0.5, 0, 14 }, { 0.55, 0.25, -22 } } do
			local rot = { 0, at[3], 0 }
			s.box("Boot", at[1], 0.62, at[2], 0.55, 0.42, 1.35, Winter.WHITE, { collide = false, rot = rot })
			s.box("Ankle", at[1], 1.16, at[2] - 0.36, 0.55, 0.8, 0.62, Winter.WHITE, { collide = false, rot = rot })
			s.box("Cuff", at[1], 1.56, at[2] - 0.36, 0.62, 0.16, 0.7, if i == 1 then Winter.RED else Winter.CYAN, { collide = false, rot = rot })
			s.box("Blade", at[1], 0.26, at[2], 0.12, 0.32, 1.7, Kit.STEEL, { material = "Metal", collide = false, rot = rot })
		end
		add("winter_skates", "Ice skates", s.parts)
	end

	do -- the cocoa cart: striped awning, two urns, a row of mugs with marshmallows
		local s = Kit.new()
		s.box("Counter", 0, 1.75, 0, 9, 2.5, 3.2, Kit.WOOD_DARK, Kit.WOODEN)
		s.box("Panel", 0, 1.75, 1.64, 8.2, 1.8, 0.14, Winter.RED, Kit.SOFT)
		s.box("CounterTop", 0, 3.12, 0, 9.6, 0.3, 3.8, Kit.WOOD, Kit.WOODEN)
		s.box("CounterGlow", 0, 0.66, 0, 9.14, 0.14, 3.34, Winter.GOLD, Kit.NEON)
		for _, x in { -1, 1 } do
			for _, z in { -1.72, 1.72 } do
				s.cyl("Wheel", "z", x * 3.7, 0.72, z, 0.34, 1.44, Frost.NIGHT, Kit.SOFT)
				s.cyl("Hub", "z", x * 3.7, 0.72, z * 1.06, 0.36, 0.56, Winter.GOLD, Kit.SOFT)
			end
			for _, z in { -1.55, 1.55 } do
				s.box("Post", x * 4.4, 5.9, z, 0.3, 5.3, 0.3, Winter.WHITE, { collide = false })
			end
		end
		-- a mug painted on the front, steam and all
		Kit.pixels(s, { "..W.W...", ".W.W....", "WWWWWW..", "WMMMWWWW", "WMMMWW.W", "WMMMWWWW", "WWWWWW..", ".WWWW..." },
			{ W = Winter.WHITE, M = { 124, 74, 48 } }, 0.2, -2.55, 0.98, 1.74, 0.1)
		s.box("Words", 0.95, 1.84, 1.76, 4.6, 1.1, 0.16, Frost.NIGHT, { collide = false, text = "HOT COCOA", textColor = Winter.GOLD })
		-- the awning slopes to the front and back, red and white
		for i = 0, 8 do
			local color = if i % 2 == 0 then Winter.RED else Winter.WHITE
			for _, side in { -1, 1 } do
				s.box("Awning", -4.8 + i * 1.2, 8.75, side * 1.34, 1.2, 0.24, 2.95, color, { material = "Fabric", collide = false, rot = { side * 22, 0, 0 } })
				s.box("Scallop", -4.8 + i * 1.2, 7.9 - i % 2 * 0.06, side * 2.72, 1.12, 0.62, 0.14, color, Kit.CLOTH)
			end
		end
		s.box("Ridge", 0, 9.32, 0, 11, 0.3, 0.5, Frost.NIGHT, Kit.SOFT)
		s.box("RidgeSnow", 0, 9.56, 0, 11.3, 0.42, 1.5, Winter.SNOW[1], Frost.SNOWY)
		local roll = Frost.dice(90)
		for i = 1, if fine then 16 else 6 do
			local side = if i % 2 == 0 then 1 else -1
			local z = roll(0.7, 1.7)
			s.box("AwningSnow", roll(-4.6, 4.6), 9.34 - z * 0.4, side * z, roll(1.4, 2.8), 0.34 + i * 0.01, roll(1, 1.7), Winter.SNOW[i % 3 + 1],
				{ material = "Snow", collide = false, rot = { side * 22, 0, 0 } })
		end
		for _, z in { -2.74, 2.74 } do
			Frost.icicles(s, -5, z, 5, z, 7.62, if fine then 18 else 7, 0.7, 91 + math.floor(z))
		end
		for i = 0, 10 do
			Frost.bulb(s, -5 + i, 8.1 - math.sin(i / 10 * math.pi * 2.5) ^ 2 * 0.24, 2.9, 0.3, i)
		end
		-- on the counter
		for i, x in { -3.4, -1.9 } do
			s.cyl("Urn", "y", x, 4.2, -0.3, 1.8, 1.2, Kit.GOLD, { material = "Metal", collide = false })
			s.cyl("UrnLid", "y", x, 5.2, -0.3, 0.22, 1.34, Winter.RED, Kit.SOFT)
			s.ball("UrnKnob", x, 5.44, -0.3, 0.32, Winter.GOLD, Kit.SOFT)
			s.box("Tap", x, 3.72, 0.44, 0.18, 0.18, 0.5, Kit.STEEL, Kit.SOFT)
			s.box("Steam", x + 0.1, 6 + i * 0.2, -0.3, 0.34, 0.34, 0.34, Winter.WHITE, { collide = false, transparency = 0.55, anim = { kind = "bob", speed = 1.3, lift = 0.3, phase = i * 0.4 } })
			s.box("Steam", x - 0.12, 6.6 + i * 0.2, -0.3, 0.24, 0.24, 0.24, Winter.WHITE, { collide = false, transparency = 0.7, anim = { kind = "bob", speed = 1.1, lift = 0.35, phase = i * 0.4 + 0.3 } })
		end
		for i = 0, 3 do
			local x, z = 0.1 + i * 1.12, 0.9 - i % 2 * 0.7
			local mug = ({ Winter.RED, Winter.WHITE, Winter.CYAN, Kit.GREEN })[i + 1]
			s.cyl("Mug", "y", x, 3.65, z, 0.78, 0.74, mug, Kit.SOFT)
			s.box("MugHandle", x + 0.46, 3.65, z, 0.3, 0.4, 0.14, mug, Kit.SOFT)
			s.cyl("Cocoa", "y", x, 4.03, z, 0.06, 0.6, { 112, 66, 44 }, Kit.SOFT)
			s.box("Marshmallow", x - 0.1, 4.12, z + 0.05, 0.24, 0.18, 0.24, Winter.WHITE, { collide = false, rot = { 0, 30, 0 } })
			s.box("Marshmallow", x + 0.14, 4.11, z - 0.1, 0.2, 0.17, 0.2, { 255, 206, 222 }, { collide = false, rot = { 0, 12, 0 } })
		end
		s.cyl("Jar", "y", 4.1, 3.95, -0.6, 1.36, 1, { 200, 236, 255 }, { material = "Glass", transparency = 0.5, collide = false })
		for i = 0, 5 do
			s.box("Marshmallow", 4.1 + math.cos(i * 1.7) * 0.2, 3.46 + i * 0.14, -0.6 + math.sin(i * 1.7) * 0.2, 0.26, 0.22, 0.26, if i % 2 == 0 then Winter.WHITE else { 255, 206, 222 }, { collide = false, rot = { 0, i * 31, 0 } })
		end
		s.box("CartLamp", 0, 7.7, 0, 1.4, 0.3, 1.4, { 255, 214, 150 }, { material = "Neon", collide = false, light = 14 })
		add("winter_cocoa_cart", "Cocoa cart", s.parts)
	end

	do -- a sled piled with presents
		local s = Kit.new()
		for _, z in { -1.1, 1.1 } do
			s.box("Runner", 0, 0.28, z, 5.8, 0.22, 0.26, Winter.RED, Kit.METAL)
			s.box("Curl", 3.05, 0.62, z, 0.9, 0.22, 0.26, Winter.RED, { material = "Metal", collide = false, rot = { 0, 0, 56 } })
			s.box("Curl", 3.12, 1.08, z, 0.6, 0.22, 0.25, Winter.RED, { material = "Metal", collide = false, rot = { 0, 0, 125 } })
			for _, x in { -1.9, 1.7 } do
				s.box("Strut", x, 0.62, z, 0.24, 0.6, 0.22, Frost.NIGHT, Kit.SOFT)
			end
		end
		for i = -1, 1 do
			s.box("Deck", -0.1, 1, i * 0.86, 5.3, 0.24, 0.76, Kit.WOOD, Kit.WOODEN)
		end
		Frost.present(s, -1.5, 1.1, 0.1, 2, 1.7, 8, Kit.PLUM, Winter.GOLD)
		Frost.present(s, 0.75, 1.1, -0.35, 1.7, 1.25, -14, Winter.CYAN, Winter.RED)
		Frost.present(s, 0.9, 1.1, 0.95, 1, 0.8, 30, Winter.GOLD, Winter.RED)
		Frost.present(s, -1.4, 2.78, 0.05, 1.15, 0.95, 35, Winter.RED, Winter.WHITE)
		s.box("DeckSnow", 2.2, 1.18, 0, 0.8, 0.22, 2.3, Winter.SNOW[1], Frost.SNOWY)
		s.box("SledDrift", -0.4, 0.14, 0, 5, 0.3, 3.3, Winter.SNOW[2], { material = "Snow", collide = false, rot = { 0, 5, 0 } })
		add("winter_sled", "Sled of presents", s.parts)
	end

	do -- a small heap of presents for a corner
		local s = Kit.new()
		Frost.present(s, 0, 0.02, 0, 2.2, 1.9, 12, Winter.RED, Winter.GOLD)
		Frost.present(s, 1.9, 0.02, 0.5, 1.5, 1.5, -20, Winter.CYAN, Winter.WHITE)
		Frost.present(s, -1.5, 0.02, 1, 1.2, 0.9, 40, Kit.PLUM, Winter.GOLD)
		Frost.present(s, 0.1, 1.9, -0.05, 1.3, 1, 50, Kit.GREEN, Winter.RED)
		add("winter_presents", "Presents", s.parts)
	end

	do -- Snow banked round the spawn pad in the pad's own voxels, open to the four sides and low enough
		-- to step over. The corners carry crystals and a few lights.
		local s = Kit.new()
		local cell = 1.4
		local roll = Frost.dice(101)
		local n = 9
		for i = -n, n do
			local j = -n
			while j <= n do
				-- one run of like cells at a time
				local function height(jj: number): number
					local r = math.sqrt(i * i + jj * jj)
					if r < 7.1 or r > 9.2 or math.abs(i) < 3.4 or math.abs(jj) < 3.4 then
						return 0
					end
					return if r > 7.6 and r < 8.7 then 2 else 1
				end
				local h = height(j)
				local k = j
				while k < n and height(k + 1) == h do
					k += 1
				end
				if h > 0 then
					s.box("Ring", i * cell, h * 0.17 + 0.03, (j + k) / 2 * cell, cell, h * 0.34 + roll(0, 0.07), (k - j + 1) * cell, Winter.SNOW[(i + h) % 3 + 1], Frost.SNOWY)
				end
				j = k + 1
			end
		end
		for q = 0, 3 do
			local a = math.rad(45 + q * 90)
			local x, z = math.cos(a) * 11.2, math.sin(a) * 11.2
			for c, shard in { { 0, 0, 2, 0.7, 10 }, { 0.9, 0.5, 1.3, 0.5, -20 }, { -0.7, 0.8, 1, 0.45, 24 } } do
				s.box("Crystal", x + shard[1], shard[3] / 2 + 0.2, z + shard[2], shard[4], shard[3], shard[4], if c == 1 then Winter.CYAN else Winter.ICE[2],
					{ material = if c == 1 then "Neon" else "Ice", collide = false, rot = { shard[5] * 0.6, q * 40 + c * 20, shard[5] } })
			end
		end
		add("winter_spawn_ring", "Spawn snow ring", s.parts)
	end

	do -- a signpost the snow has got to, pointing at the pond and the cocoa
		local s = Kit.new()
		stripes(s, 0, 0, 0, 9, 0.7, 0.5)
		s.box("PostSnow", 0, 6.42, 0, 0.8, 0.26, 0.8, Winter.SNOW[1], Frost.SNOWY)
		s.box("Mound", 0, 0.18, 0, 2, 0.42, 1.8, Winter.SNOW[1], { material = "Snow", collide = false, rot = { 0, 25, 0 } })
		flake(s, 0, 7.7, 0, 0.24, 0.24)
		add("winter_flake_post", "Snowflake post", s.parts)
	end
end

return WinterSets
