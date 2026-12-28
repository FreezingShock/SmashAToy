-- The claw itself, one per rarity, fancier at stages 2 and 3. The game needs exactly one Bridge,
-- Trolley and Cable, a Hub, and parts named Prong1 to Prong3; any other part hangs from the hub.
-- Prong tips must stay near the drawn shape, because the toy hangs between them.
-- To add a custom one: add an entry; `Claws.parts(rarity, stage, { claw = "id" })` uses it.
local Config = require(script.Parent.Parent.Parent.Parent.Config)
local Kit = require(script.Parent.Parent.Kit)

local K = Config.Claw
local H = K.Hub
local WHITE, GOLD, STEEL, DARK = Kit.White, Kit.Gold, Kit.Steel, Kit.Dark

type Rgb = { number }
type Bar = { r0: number, y0: number, r1: number, y1: number, thick: number, wide: number, color: Rgb, material: string? }

local function frame(k: any, trolley: Rgb, cable: Rgb, metal: Rgb)
	local claw = { group = "Claw", collide = false }
	local steel = Kit.with(claw, { material = "Metal" })
	k.box("Bridge", 0, 12.75, 0, 0.5, 0.26, 6.8, metal, steel)
	k.box("Trolley", 0, K.Pivot, 0, 1.5, 0.45, 1.5, trolley, claw)
	k.box("Cable", 0, (K.Pivot + H) / 2, 0, 0.16, K.Pivot - H, 0.16, cable, steel)
	k.cyl("Palm", "y", 0, H - 0.45, 0, 0.2, 0.9, metal, steel)

	local g = {}
	function g.box(x: number, y: number, z: number, w: number, h: number, d: number, color: Rgb, material: string?, rot: { number }?)
		k.box("ClawPart", x, H + y, z, w, h, d, color, Kit.with(claw, { material = material, rot = rot }))
	end
	function g.ball(x: number, y: number, z: number, size: number, color: Rgb, material: string?)
		k.ball("ClawPart", x, H + y, z, size, color, Kit.with(claw, { material = material }))
	end
	function g.disc(y: number, high: number, size: number, color: Rgb, material: string?, name: string?)
		k.cyl(name or "ClawPart", "y", 0, H + y, 0, high, size, color, Kit.with(claw, { material = material }))
	end
	-- each bar is drawn once in the plane of a prong (r out from the middle, y up), then turned to all three
	function g.prongs(bars: { Bar })
		for i = 1, 3 do
			local turn = math.rad(K.Prongs[i])
			for _, bar in bars do
				local r, y, dr, dy = (bar.r0 + bar.r1) / 2, (bar.y0 + bar.y1) / 2, bar.r1 - bar.r0, bar.y1 - bar.y0
				k.box("Prong" .. i, r * math.cos(turn), H + y, -r * math.sin(turn), math.sqrt(dr * dr + dy * dy) + bar.thick * 0.4, bar.thick, bar.wide,
					bar.color, Kit.with(claw, { material = bar.material, rot = { 0, K.Prongs[i], math.deg(math.atan2(dy, dr)) } }))
			end
		end
	end
	function g.around(count: number, radius: number, draw: (number, number, number) -> (), turn: number?)
		for i = 1, count do
			local a = (i / count + (turn or 0)) * math.pi * 2
			draw(math.cos(a) * radius, math.sin(a) * radius, -math.deg(a))
		end
	end
	return g
end

local function bar(r0: number, y0: number, r1: number, y1: number, thick: number, wide: number, color: Rgb, material: string?): Bar
	return { r0 = r0, y0 = y0, r1 = r1, y1 = y1, thick = thick, wide = wide, color = color, material = material }
end
-- the shape every prong follows: out from the hinge, down, then in to the tip
local R0, Y0 = K.Hinge.r, K.Hinge.y
local function arm(thick: number, wide: number, a: Rgb, b: Rgb, tip: Rgb, material: string?, tipMaterial: string?): { Bar }
	return {
		bar(R0, Y0, 1.3, -0.95, thick, wide, a, material),
		bar(1.3, -0.95, 1.28, -1.75, thick, wide, b, material),
		bar(1.28, -1.75, 0.78, -2.3, thick * 0.9, wide, tip, tipMaterial),
	}
end

local Grabbers: { [string]: (any, number) -> () } = {}

-- the classic: steel prongs, then gold bolts, then neon joints
function Grabbers.common(k, s)
	local t = k.theme
	local g = frame(k, t.trim, DARK, STEEL)
	g.disc(0, 0.75, 1.5, t.body, nil, "Hub")
	g.disc(-0.1, 0.16, 1.58, t.glow, "Neon")
	g.disc(0.45, 0.3, 0.8, STEEL, "Metal")
	local bars = arm(0.24, 0.34 + s * 0.04, STEEL, STEEL, GOLD, "Metal")
	if s >= 2 then
		g.around(6, 0.78, function(x, z)
			g.ball(x, 0.18, z, 0.26, GOLD, "Metal")
		end)
		table.insert(bars, bar(1.2, -0.95, 1.42, -0.95, 0.4, 0.46, t.trim))
	end
	if s == 3 then
		table.insert(bars, bar(1.42, -1.0, 1.42, -1.7, 0.12, 0.3, t.glow, "Neon"))
		table.insert(bars, bar(0.85, -2.2, 0.72, -2.35, 0.3, 0.5, t.trim, "Neon"))
		g.disc(0.32, 0.12, 1.36, t.trim, "Neon")
		g.around(3, 0.62, function(x, z, turn)
			g.box(x, 0.5, z, 0.5, 0.2, 0.3, GOLD, "Metal", { 0, turn, 0 })
		end)
	end
	g.prongs(bars)
end

-- a flower bud on a vine; leaves, then petals and thorns
function Grabbers.uncommon(k, s)
	local vine, leaf, petal = { 48, 140, 58 }, { 140, 232, 84 }, { 255, 122, 176 }
	local g = frame(k, { 122, 78, 44 }, vine, { 150, 106, 66 })
	g.disc(0, 0.7, 1.35, vine, nil, "Hub")
	g.disc(0.4, 0.24, 0.9, leaf)
	local bars = arm(0.26, 0.34, vine, vine, leaf)
	table.insert(bars, bar(0.95, -1.98, 0.76, -2.32, 0.16, 0.62, leaf))
	g.around(6, 0.72, function(x, z, turn)
		g.box(x, -0.05, z, 0.62, 0.14, 0.42, if s >= 2 then petal else leaf, nil, { 0, turn, -24 })
	end)
	if s >= 2 then
		g.disc(-0.32, 0.16, 1.05, { 255, 224, 80 }, "Neon")
		table.insert(bars, bar(1.3, -1.1, 1.72, -0.9, 0.14, 0.44, leaf))
	end
	if s == 3 then
		g.around(6, 0.86, function(x, z, turn)
			g.box(x, 0.22, z, 0.66, 0.14, 0.4, { 255, 176, 214 }, nil, { 0, turn, 12 })
		end, 1 / 12)
		table.insert(bars, bar(1.32, -1.5, 1.66, -1.36, 0.14, 0.4, leaf))
		table.insert(bars, bar(0.8, -2.22, 0.7, -2.36, 0.22, 0.3, { 255, 236, 90 }, "Neon"))
		g.ball(0.3, 0.62, 0.3, 0.3, { 255, 255, 170 }, "Neon")
		g.ball(-0.34, 0.6, -0.16, 0.24, { 255, 255, 170 }, "Neon")
	end
	g.prongs(bars)
end

-- a small octopus: tentacle prongs with suckers, then a crown
function Grabbers.rare(k, s)
	local skin, light = { 255, 104, 92 }, { 255, 186, 160 }
	if s >= 2 then
		skin, light = { 236, 72, 120 }, { 255, 170, 190 }
	end
	local g = frame(k, { 58, 196, 220 }, { 30, 60, 150 }, STEEL)
	g.disc(-0.12, 0.6, 1.5, skin, nil, "Hub")
	g.ball(0, 0.2, 0, 1.45, skin)
	for _, side in { -1, 1 } do
		g.ball(side * 0.34, 0.24, 0.62, 0.42, WHITE)
		g.ball(side * 0.34, 0.24, 0.8, 0.2, DARK)
	end
	local bars = arm(0.34, 0.4, skin, skin, skin)
	for _, y in { -1.05, -1.4, -1.72 } do
		table.insert(bars, bar(1.08, y, 1.16, y, 0.16, 0.24, light))
	end
	table.insert(bars, bar(0.8, -2.28, 0.62, -2.12, 0.22, 0.3, light))
	if s >= 2 then
		table.insert(bars, bar(1.42, -1.0, 1.5, -1.3, 0.16, 0.3, { 90, 226, 255 }, "Neon"))
		g.disc(-0.36, 0.14, 1.62, { 90, 226, 255 }, "Neon")
	end
	if s == 3 then
		g.disc(0.72, 0.18, 0.9, GOLD, "Metal")
		g.around(5, 0.36, function(x, z)
			g.box(x, 0.9, z, 0.18, 0.3, 0.18, GOLD, "Metal")
		end)
		table.insert(bars, bar(1.3, -1.72, 1.52, -1.92, 0.18, 0.3, { 90, 226, 255 }, "Neon"))
	end
	g.prongs(bars)
end

-- a watching eye with bone talons, then bat wings
function Grabbers.epic(k, s)
	local t = k.theme
	local bone, night = { 226, 216, 240 }, { 48, 24, 78 }
	local g = frame(k, night, { 90, 50, 140 }, { 120, 96, 160 })
	g.disc(0, 0.6, 1.4, night, nil, "Hub")
	g.disc(0.38, 0.2, 1.0, GOLD, "Metal")
	g.ball(0, 0, 0.4, 0.95, { 240, 236, 250 })
	g.ball(0, 0, 0.72, 0.5, if s == 3 then { 120, 255, 140 } else t.trim, "Neon")
	g.box(0, 0, 0.95, 0.12, 0.34, 0.1, DARK)
	local bars = arm(0.22, 0.28, bone, bone, t.trim, nil, "Neon")
	table.insert(bars, bar(1.2, -0.95, 1.42, -0.95, 0.36, 0.38, bone))
	table.insert(bars, bar(1.18, -1.75, 1.4, -1.75, 0.34, 0.38, bone))
	if s >= 2 then
		for _, side in { -1, 1 } do
			g.box(side * 1.05, 0.3, -0.1, 0.9, 0.5, 0.12, night, nil, { 0, 0, side * 22 })
			g.box(side * 1.3, 0.05, -0.1, 0.3, 0.4, 0.1, t.trim, nil, { 0, 0, side * 22 })
		end
	end
	if s == 3 then
		table.insert(bars, bar(1.36, -1.0, 1.72, -0.7, 0.2, 0.2, t.trim, "Neon"))
		for _, side in { -1, 1 } do
			g.box(side * 0.42, 0.62, 0, 0.24, 0.6, 0.24, bone, nil, { 0, 0, side * -20 })
		end
		g.disc(-0.32, 0.12, 1.5, { 120, 255, 140 }, "Neon")
	end
	g.prongs(bars)
end

-- dragon talons in gold, then ruby knuckles, then flames
function Grabbers.legendary(k, s)
	local red, ember = { 200, 40, 34 }, { 255, 128, 30 }
	local g = frame(k, red, { 120, 84, 30 }, GOLD)
	g.disc(0, 0.75, 1.5, red, nil, "Hub")
	g.disc(-0.24, 0.2, 1.62, GOLD, "Metal")
	g.disc(0.42, 0.2, 1.1, GOLD, "Metal")
	local bars = arm(0.3, 0.4, if s == 1 then GOLD else red, if s == 1 then GOLD else red, GOLD, if s == 1 then "Metal" else nil, "Metal")
	table.insert(bars, bar(0.84, -2.2, 0.66, -2.36, 0.16, 0.24, { 255, 240, 190 }))
	if s >= 2 then
		g.around(4, 0.78, function(x, z)
			g.ball(x, 0.08, z, 0.32, { 255, 40, 60 }, "Neon")
		end)
		table.insert(bars, bar(1.25, -0.95, 1.5, -0.72, 0.26, 0.3, GOLD, "Metal"))
		table.insert(bars, bar(1.34, -1.6, 1.58, -1.4, 0.22, 0.26, GOLD, "Metal"))
	end
	if s == 3 then
		g.around(5, 0.44, function(x, z)
			g.box(x, 0.68, z, 0.2, 0.42, 0.2, GOLD, "Metal")
		end)
		g.ball(0, 0.62, 0, 0.5, ember, "Neon")
		table.insert(bars, bar(1.4, -1.05, 1.4, -1.55, 0.12, 0.44, ember, "Neon"))
		table.insert(bars, bar(1.36, -1.85, 1.05, -2.2, 0.12, 0.44, ember, "Neon"))
	end
	g.prongs(bars)
end

-- a cupcake with candy cane prongs, then sprinkles and a cherry, then hearts
function Grabbers.mythic(k, s)
	local t = k.theme
	local frosting, cane = { 255, 176, 220 }, { 255, 60, 110 }
	local g = frame(k, frosting, WHITE, { 236, 200, 226 })
	g.disc(-0.14, 0.5, 1.3, { 206, 140, 86 }, nil, "Hub")
	g.disc(0.18, 0.3, 1.55, frosting)
	g.disc(0.42, 0.24, 1.1, WHITE)
	local bars = {
		bar(R0, Y0, 0.92, -0.62, 0.26, 0.36, WHITE), bar(0.92, -0.62, 1.3, -0.95, 0.27, 0.37, cane),
		bar(1.3, -0.95, 1.29, -1.35, 0.26, 0.36, WHITE), bar(1.29, -1.35, 1.28, -1.75, 0.27, 0.37, cane),
		bar(1.28, -1.75, 1.03, -2.02, 0.25, 0.36, WHITE), bar(1.03, -2.02, 0.78, -2.3, 0.25, 0.37, cane),
	}
	if s >= 2 then
		local sprinkles = { { 120, 230, 255 }, { 255, 236, 110 }, { 170, 255, 150 }, { 200, 150, 255 } }
		g.around(8, 0.66, function(x, z, turn)
			g.box(x, 0.36, z, 0.22, 0.1, 0.1, sprinkles[math.round(math.abs(turn) / 45) % 4 + 1], "Neon", { 0, turn * 1.7, 0 })
		end)
		g.ball(0, 0.68, 0.2, 0.38, { 255, 44, 80 })
	end
	if s == 3 then
		g.around(3, 0.92, function(x, z)
			g.ball(x, -0.02, z, 0.42, t.glow, "Neon")
		end, 1 / 12)
		table.insert(bars, bar(0.9, -2.18, 0.68, -2.36, 0.3, 0.46, t.glow, "Neon"))
		table.insert(bars, bar(1.44, -0.96, 1.5, -0.96, 0.4, 0.4, { 255, 236, 110 }, "Neon"))
	end
	g.prongs(bars)
end

-- marble and feathers, then a halo, then a sun
function Grabbers.divine(k, s)
	local t = k.theme
	local feather, shade = WHITE, { 206, 228, 255 }
	local g = frame(k, WHITE, GOLD, GOLD)
	g.disc(0, 0.7, 1.35, WHITE, "Marble", "Hub")
	g.disc(-0.26, 0.16, 1.5, GOLD, "Metal")
	g.disc(0.38, 0.16, 1.5, GOLD, "Metal")
	local bars = arm(0.22, 0.42, feather, feather, GOLD, nil, "Metal")
	table.insert(bars, bar(1.42, -0.85, 1.48, -1.7, 0.14, 0.32, shade))
	if s >= 2 then
		table.insert(bars, bar(1.3, -0.7, 1.72, -1.2, 0.12, 0.3, feather))
		table.insert(bars, bar(1.4, -1.3, 1.62, -1.8, 0.12, 0.26, feather))
		g.around(10, 0.98, function(x, z, turn)
			g.box(x, 0.56, z, 0.14, 0.12, 0.66, t.glow, "Neon", { 0, turn, 0 })
		end)
	end
	if s == 3 then
		g.around(8, 0.84, function(x, z, turn)
			g.box(x, 0.04, z, 0.4, 0.2, 0.16, { 255, 226, 110 }, "Neon", { 0, turn, 0 })
		end)
		table.insert(bars, bar(0.86, -2.2, 0.7, -2.36, 0.26, 0.46, t.glow, "Neon"))
		table.insert(bars, bar(1.5, -0.62, 1.95, -0.95, 0.1, 0.26, shade))
	end
	g.prongs(bars)
end

return Grabbers
