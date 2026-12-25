-- What every claw machine shares: the drawing helpers, and a cabinet whose pit, shaft, rails and
-- controls sit exactly where Config.Claw says. Rarity looks are drawn around it (Bodies, Slots).
--
-- Decoration is sorted into the "Top" and "Front" groups by where it stands, because the game
-- hides those two while the camera looks down into the pit.
local Config = require(script.Parent.Parent.Parent.Config)
local Intake = require(script.Parent.Parent.Intake)
local Spec = require(script.Parent.Parent.Spec)
local Themes = require(script.Parent.Parent.ClawThemes)

local K = Config.Claw
local F = K.Floor

local Kit = {}

export type Rgb = { number }

Kit.Gold, Kit.Dark, Kit.Pit = { 255, 194, 58 }, { 30, 26, 56 }, { 18, 13, 38 }
Kit.Steel, Kit.White, Kit.Red = { 170, 182, 200 }, { 244, 246, 255 }, { 236, 48, 72 }
Kit.Glass = { 190, 230, 255 }
Kit.MaxStage = 3

local NEON = { material = "Neon" }

local function with(base: { [string]: any }?, more: { [string]: any }?): { [string]: any }
	local out = {}
	for key, value in base or {} do
		out[key] = value
	end
	for key, value in more or {} do
		out[key] = value
	end
	return out
end
Kit.with = with

function Kit.mix(a: Rgb, b: Rgb, t: number): Rgb
	return { math.round(a[1] + (b[1] - a[1]) * t), math.round(a[2] + (b[2] - a[2]) * t), math.round(a[3] + (b[3] - a[3]) * t) }
end

-- movement, for the `anim` field of a part
function Kit.spin(x: number, z: number, speed: number, lift: number?): any
	return { kind = "spin", at = { x, 0, z }, speed = speed, lift = lift }
end
function Kit.roll(x: number, y: number, speed: number, lift: number?): any
	return { kind = "roll", at = { x, y, 0 }, speed = speed, lift = lift }
end
function Kit.sway(x: number, y: number, amp: number, speed: number, lift: number?, phase: number?): any
	return { kind = "sway", at = { x, y, 0 }, amp = amp, speed = speed, lift = lift, phase = phase }
end
function Kit.bob(lift: number, speed: number, phase: number?): any
	return { kind = "bob", lift = lift, speed = speed, phase = phase }
end
function Kit.blink(phase: number, speed: number?): any
	return { kind = "blink", phase = phase, speed = speed or 1 }
end

local function groupFor(x: number, y: number, z: number): string?
	if y > 12.6 then
		return "Top"
	end
	return if z > 3.6 and y > F + 0.7 and math.abs(x) < 7.2 then "Front" else nil
end

-- the drawing board of one machine. `plain` leaves out the Top and Front groups, which only suit the claw's cabinet.
function Kit.new(rarity: string, stage: number, plain: boolean?): any
	local spec = Spec.new()
	local theme = Themes[rarity]
	local k: any = { parts = spec.parts, rarity = rarity, stage = stage, theme = theme }

	-- a role lets a swapped-in asset be recolored, so parts in a theme color carry one
	local roles = { [theme.body] = "body", [theme.trim] = "trim", [theme.glow] = "glow", [theme.floor] = "floor" }
	local function ready(x: number, y: number, z: number, color: Rgb, extra: any): any
		local out = with(extra)
		out.group = out.group or (if plain then nil else groupFor(x, y, z))
		if out.group == "" then
			out.group = nil
		end
		out.role = out.role or roles[color]
		return out
	end

	function k.box(name: string, x: number, y: number, z: number, w: number, h: number, d: number, color: Rgb, extra: any?)
		return spec.box(name, x, y, z, w, h, d, color, ready(x, y, z, color, extra))
	end
	function k.ball(name: string, x: number, y: number, z: number, diameter: number, color: Rgb, extra: any?)
		return spec.ball(name, x, y, z, diameter, color, ready(x, y, z, color, extra))
	end
	function k.cyl(name: string, axis: string, x: number, y: number, z: number, length: number, diameter: number, color: Rgb, extra: any?)
		return spec.cyl(name, axis, x, y, z, length, diameter, color, ready(x, y, z, color, extra))
	end
	function k.neon(name: string, x: number, y: number, z: number, w: number, h: number, d: number, color: Rgb, extra: any?)
		return k.box(name, x, y, z, w, h, d, color, with(NEON, extra))
	end
	-- a box given by its edges
	function k.span(name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: Rgb, extra: any?)
		return k.box(name, (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0, color, extra)
	end
	-- the same thing on the left (side = -1) and the right (side = 1)
	function k.sides(draw: (number) -> ())
		draw(-1)
		draw(1)
	end

	-- Thick pixel art: `rows` from top to bottom, one character per cell, "." or " " empty.
	-- (x, y) is the middle of the bottom edge. Equal neighbours are merged into one part.
	-- A palette entry is a color, or { color, extra } to add fields; `depths` overrides the thickness.
	function k.pixels(name: string, x: number, y: number, z: number, cell: number, depth: number, rows: { string }, palette: { [string]: any }, extra: any?, depths: { [string]: number }?)
		local high, wide = #rows, #rows[1]
		local used: { [number]: boolean } = {}
		local function at(r: number, c: number): string
			if r > high or c > wide or used[r * 100 + c] then
				return "."
			end
			return string.sub(rows[r], c, c)
		end
		for r = 1, high do
			for c = 1, wide do
				local char = at(r, c)
				if char ~= "." and char ~= " " and char ~= "" then
					local right = c
					while at(r, right + 1) == char do
						right += 1
					end
					local bottom = r
					local fits = true
					while fits do
						for i = c, right do
							fits = fits and at(bottom + 1, i) == char
						end
						if fits then
							bottom += 1
						end
					end
					for row = r, bottom do
						for i = c, right do
							used[row * 100 + i] = true
						end
					end
					local ink = palette[char]
					local color, more = ink, nil
					if type(ink[1]) == "table" then
						color, more = ink[1], ink[2]
					end
					k.box(name, x + ((c + right) / 2 - (wide + 1) / 2) * cell, y + (high - (r + bottom) / 2 + 0.5) * cell, z,
						(right - c + 1) * cell, (bottom - r + 1) * cell, (depths and depths[char]) or depth, color, with(extra, more))
				end
			end
		end
	end

	return k
end

-- the parts below never change place: Config.Claw, the server and the client count on them
function Kit.cabinet(k: any, look: { [string]: any }?)
	local t, s = k.theme, k.stage
	local opts = look or {}
	local box, span, cyl, neon = k.box, k.span, k.cyl, k.neon
	local hx0, hx1 = K.Hole.x - K.Hole.w / 2, K.Hole.x + K.Hole.w / 2
	local hz0, hz1 = K.Hole.z - K.Hole.d / 2, K.Hole.z + K.Hole.d / 2
	local wall = { material = opts.wall }
	local metal = { material = "Metal" }

	-- plinth: feet, then a lit step, then a wide two-step stage. Low enough to walk onto.
	if s == 1 then
		k.sides(function(side)
			for _, z in { -3.3, 3.3 } do
				box("Foot", side * 5.3, 0.25, z, 1.4, 0.5, 1.4, Kit.Dark)
			end
		end)
	else
		local w, d = if s == 2 then 14.6 else 17.6, if s == 2 then 8.2 else 9
		box("Plinth", 0, 0.14, -4 + d / 2, w, 0.28, d, Kit.Dark)
		neon("PlinthGlow", 0, 0.2, -3.98 + d, w - 0.4, 0.12, 0.1, t.glow)
		if s == 3 then
			box("Plinth", 0, 0.4, -0.1, 14.4, 0.24, 7.8, t.trim)
			k.sides(function(side)
				neon("PlinthGlow", side * 7.25, 0.4, -0.1, 0.1, 0.12, 7.4, t.glow)
			end)
		end
		box("Under", 0, 0.38, 0, 11, 0.24, 7.4, Kit.Dark)
	end

	-- hollow where the shaft goes down
	span("Base", hx1, 6, 0.5, F - 0.5, -4, 4, t.body, wall)
	span("Base", -6, hx1, 0.5, F - 0.5, -4, hz0, t.body, wall)
	span("Base", -6, hx0, 0.5, F - 0.5, hz0, 4, t.body, wall)
	span("Base", hx0, hx1, 0.5, F - 0.5, hz1, 4, t.body, wall)
	span("Floor", hx1, 5.7, F - 0.5, F, -3.7, 3.7, t.floor)
	span("Floor", -5.7, hx1, F - 0.5, F, -3.7, hz0, t.floor)
	span("Floor", -5.7, hx0, F - 0.5, F, hz0, 3.7, t.floor)
	span("Floor", hx0, hx1, F - 0.5, F, hz1, 3.7, t.floor)
	span("Lip", -6.2, 6.2, F - 0.5, F + 0.15, 3.7, 4.2, t.trim)
	span("Lip", -6.2, 6.2, F - 0.5, F + 0.15, -4.2, -3.7, t.trim)
	k.sides(function(side)
		box("Lip", side * 5.95, F - 0.175, 0, 0.5, 0.65, 7.4, t.trim)
	end)

	-- a display spot under every toy
	for _, cell in K.Cells do
		cyl("SpotRing", "y", cell[1], F + 0.02, cell[2], 0.06, 2.12, t.glow, { material = "Neon", collide = false })
		cyl("Spot", "y", cell[1], F + 0.04, cell[2], 0.06, 1.94, Kit.Dark, { collide = false })
	end

	-- the shaft: dark walls, rings of light going down, a bright rim
	span("ShaftBottom", hx0, hx1, 0.05, 0.15, hz0, hz1, Kit.Pit)
	for _, x in { hx0, hx1 } do
		span("ShaftWall", x - 0.04, x + 0.04, 0.1, F, hz0, hz1, Kit.Pit)
	end
	for _, z in { hz0, hz1 } do
		span("ShaftWall", hx0, hx1, 0.1, F, z - 0.04, z + 0.04, Kit.Pit)
	end
	local function ring(name: string, y: number, thick: number, inset: number, extra: any?)
		span(name, hx0 - inset, hx0 - inset + thick, y, y + thick, hz0 - inset, hz1 + inset, t.glow, with(NEON, extra))
		span(name, hx1 + inset - thick, hx1 + inset, y, y + thick, hz0 - inset, hz1 + inset, t.glow, with(NEON, extra))
		span(name, hx0 - inset, hx1 + inset, y, y + thick, hz0 - inset, hz0 - inset + thick, t.glow, with(NEON, extra))
		span(name, hx0 - inset, hx1 + inset, y, y + thick, hz1 + inset - thick, hz1 + inset, t.glow, with(NEON, extra))
	end
	ring("HoleRim", F - 0.06, 0.2, 0.12)
	for i, y in { 2.9, 1.9, 0.9 } do
		ring("ShaftRing", y, 0.1, -0.06, { transparency = 0.1 + i * 0.2 })
	end
	local guard = { material = "Glass", transparency = 0.7, collide = false }
	span("Guard", hx1 + 0.14, hx1 + 0.22, F, F + 0.7, hz0 - 0.2, hz1 + 0.1, Kit.Glass, guard)
	span("Guard", hx0, hx1 + 0.22, F, F + 0.7, hz0 - 0.22, hz0 - 0.14, Kit.Glass, guard)

	-- the prize door and the front panel
	box("DoorFrame", K.Hole.x, 1.95, 4.06, 3.7, 2.5, 0.16, if s == 1 then t.trim else Kit.Gold, if s == 1 then nil else metal)
	box("Door", K.Hole.x, 1.95, 4.16, 3.1, 1.9, 0.1, Kit.Pit, { text = "PRIZE", textColor = t.glow })
	for i = 0, 3 do
		neon("BaseLight", -0.6 + i * 1.75, 0.95, 4.06, 1.25, 0.28, 0.12, t.glow, { anim = Kit.blink(i / 4) })
	end

	-- control deck
	span("DeckLeg", 0.2, 5.4, 0.5, 3.1, 4, 4.7, t.body, wall)
	span("Deck", -5.6, 5.6, F - 0.75, F - 0.1, 4.2, 6.3, t.body, wall)
	span("DeckTop", -5.4, 5.4, F - 0.1, F, 4.4, 6.1, Kit.Dark)
	neon("DeckEdge", 0, F - 0.45, 6.33, 11.4, 0.3, 0.15, t.glow)
	if s >= 2 then
		k.sides(function(side)
			box("DeckCorner", side * 5.6, F - 0.42, 5.9, 0.5, 0.9, 1, t.trim)
		end)
		neon("DeckLine", 0, F + 0.01, 4.6, 10.2, 0.04, 0.12, t.glow)
	end
	if s == 3 then
		neon("DeckLine", 0, F + 0.01, 5.94, 10.2, 0.04, 0.12, t.trim)
		k.sides(function(side)
			box("DeckHorn", side * 5.75, F - 0.2, 5.2, 0.5, 1.4, 2.2, Kit.Gold, metal)
		end)
	end
	cyl("StickBase", "y", K.Stick.x, F + 0.08, K.Stick.z, 0.2, 1.7, t.trim)
	cyl("StickBoot", "y", K.Stick.x, F + 0.2, K.Stick.z, 0.2, 1.1, Kit.Dark)
	cyl("ButtonBase", "y", K.Button.x, F + 0.08, K.Button.z, 0.2, 1.75, if s == 1 then Kit.Steel else Kit.Gold, metal)
	cyl("DropButton", "y", K.Button.x, F + 0.3, K.Button.z, 0.4, 1.35, opts.button or Kit.Red, { group = "Button", material = "Neon", collide = false })
	if s == 3 then
		cyl("ButtonStar", "y", K.Button.x, F + 0.52, K.Button.z, 0.06, 0.7, Kit.White, { group = "Button", material = "Neon", collide = false })
	end
	box("CoinPlate", 4.3, F + 0.1, 5.2, 1.2, 0.2, 1.2, Kit.Gold, metal)
	box("CoinSlot", 4.3, F + 0.22, 5.2, 0.16, 0.06, 0.8, Kit.Pit)
	Kit.reader(k)
	for i = 0, s do
		cyl("Lamp", "y", -4.6 + i * 0.62, F + 0.06, 5.2, 0.16, 0.42, t.glow, { material = "Neon", anim = Kit.blink(i / (s + 1)) })
	end

	-- glass box; the posts get heavier with each stage
	local thick = 0.4 + s * 0.12
	-- not the Glass material: Roblox leaves out labels and particles seen through that
	local pane = { material = "SmoothPlastic", transparency = 0.86 }
	k.sides(function(side)
		box("Post", side * 5.85, 8.6, -3.85, thick, 9, thick, t.trim)
		neon("PostGlow", side * 5.56, 8.6, -3.6, 0.14, 8.8, 0.14, t.glow)
		box("Post", side * 5.85, 8.6, 3.85, thick, 9, thick, t.trim, { group = "Front" })
		neon("PostGlow", side * 5.85, 8.6, 3.88 + thick / 2, 0.16, 8.8, 0.1, t.glow, { group = "Front" })
		box("GlassSide", side * 5.85, 8.6, 0, 0.1, 9, 7.2, Kit.Glass, pane)
	end)
	box("GlassFront", 0, 8.6, 3.85, 11.2, 9, 0.1, Kit.Glass, with(pane, { group = "Front" }))
	-- light sliding over the glass, and stars on the wall behind the toys
	for i, wide in { 0.5, 0.18 } do
		box("GlassShine", 3 + i * 0.62, 9.2, 3.92, wide, 5.6, 0.04, Kit.White, { transparency = 0.86, collide = false, group = "Front", rot = { 0, 0, -28 } })
	end
	box("Back", 0, 8.6, -3.95, 11.4, 9, 0.2, opts.back or Kit.Dark)
	for i = 0, 8 do
		neon("BackStar", ((i * 37) % 23) / 2.4 - 4.7, 7 + ((i * 53) % 17) / 3, -3.83, 0.16, 0.16, 0.06, t.glow,
			{ transparency = 0.35, collide = false, anim = Kit.blink(i / 7, 0.4) })
	end

	box("Roof", 0, 13.35, 0, 12.4, 0.6, 8.4, t.trim)
	for _, z in { -3.3, 3.3 } do
		box("Rail", 0, 12.95, z, 11.2, 0.22, 0.22, Kit.Steel, metal)
	end
	neon("InsideLight", 0, 13.0, 1.6, 9, 0.1, 0.4, Kit.White, { light = 14 })
	box("PromptPoint", 0, 3, 6, 1, 1, 1, Kit.Dark, { transparency = 1, collide = false })
end

-- the ticket reader on the front of the desk: a gold frame around a dark slot, a lit lip that says where
function Kit.reader(k: any)
	local t, at = k.theme, Intake.Reader
	local metal = { material = "Metal" }
	local back = at.Z - 0.45
	k.box("Reader", at.X, at.Y - 0.32, back + 0.14, 2.3, 1.66, 0.28, t.trim)
	k.box("ReaderSlot", at.X, at.Y, back + 0.3, 1.6, 0.44, 0.08, Kit.Pit)
	for side = -1, 1, 2 do
		k.box("ReaderRim", at.X, at.Y + side * 0.31, back + 0.35, 2, 0.18, 0.2, Kit.Gold, metal)
		k.box("ReaderRim", at.X + side * 0.9, at.Y, back + 0.35, 0.2, 0.44, 0.2, Kit.Gold, metal)
	end
	k.neon("ReaderLip", at.X, at.Y - 0.24, back + 0.4, 1.5, 0.06, 0.16, t.glow)
	k.box("ReaderPlate", at.X, at.Y - 0.76, back + 0.32, 1.9, 0.44, 0.1, Kit.Dark, { text = "TICKET", textColor = t.glow, font = "heading" })
end

-- the front panel: a picture of the theme, with one lit pip per stage reached
function Kit.emblem(k: any, rows: { string }, color: Rgb)
	local t = k.theme
	k.box("Emblem", 1.75, 1.85, 4.76, 2.5, 2.3, 0.16, t.trim)
	k.box("Emblem", 1.75, 1.85, 4.82, 2.2, 2, 0.16, Kit.Dark)
	local cell = math.min(1.9 / #rows[1], 1.7 / #rows)
	k.pixels("EmblemPicture", 1.75, 1.85 - #rows * cell / 2, 4.96, cell, 0.16, rows, { ["#"] = { color, NEON }, o = { Kit.White, NEON } })
	for i = 1, Kit.MaxStage do
		local lit = i <= k.stage
		k.box("StagePip", 3.05 + i * 0.68 - 0.1, 1.85, 4.76, 0.5, 0.5, 0.2, if lit then t.glow else Kit.Dark,
			{ rot = { 0, 0, 45 }, material = if lit then "Neon" else nil, anim = if lit then Kit.blink(i / 3, 0.7) else nil })
	end
end

return Kit
