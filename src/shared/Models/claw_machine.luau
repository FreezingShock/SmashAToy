-- The claw machine, built from parts so it needs no mesh upload. Inside is a pit of toys laid
-- out on spots, with a real shaft cut through the floor that prizes fall into. Positions the
-- game also needs (spots, shaft, claw height) come from Config.Claw.
--
-- Groups: "Claw" moves, "Stick" and "Button" are the live controls, "Top" and "Front" are
-- hidden from the player who is playing so the camera can look down into the pit.
-- Roles ("body", "trim", "glow", "floor") are recolored per rarity from ClawThemes.
local Config = require(script.Parent.Parent.Config)
local Spec = require(script.Parent.Spec)
local Themes = require(script.Parent.ClawThemes)

local K = Config.Claw
local theme = Themes.Common
local BODY, TRIM, GLOW, FLOOR = theme.body, theme.trim, theme.glow, theme.floor
local GOLD = { 255, 194, 58 }
local DARK = { 30, 26, 56 }
local PIT = { 18, 13, 38 }
local STEEL = { 170, 182, 200 }
local WHITE = { 244, 246, 255 }
local RED = { 236, 48, 72 }
local GLASS = { 190, 230, 255 }

local spec = Spec.new()
local box, cyl, ball = spec.box, spec.cyl, spec.ball

local function with(base: { [string]: any }, more: { [string]: any }?): { [string]: any }
	local out = table.clone(base)
	for key, value in more or {} do
		out[key] = value
	end
	return out
end
-- a box given by its edges
local function span(name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: { number }, extra: { [string]: any }?)
	box(name, (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0, color, extra)
end

local metal = { material = "Metal" }
local body = { role = "body" }
local trim = { role = "trim" }
local floor = { role = "floor" }
local glow = { role = "glow", material = "Neon" }
local top = { group = "Top" }
local front = { group = "Front" }

-- the shaft edges
local hx0, hx1 = K.Hole.x - K.Hole.w / 2, K.Hole.x + K.Hole.w / 2
local hz0, hz1 = K.Hole.z - K.Hole.d / 2, K.Hole.z + K.Hole.d / 2
local F = K.Floor

-- cabinet, hollow where the shaft goes down ------------------------------------
for _, x in { -5.3, 5.3 } do
	for _, z in { -3.3, 3.3 } do
		box("Foot", x, 0.25, z, 1.4, 0.5, 1.4, DARK)
	end
end
span("Base", hx1, 6, 0.5, F - 0.5, -4, 4, BODY, body)
span("Base", -6, hx1, 0.5, F - 0.5, -4, hz0, BODY, body)
span("Base", -6, hx0, 0.5, F - 0.5, hz0, 4, BODY, body)
span("Base", hx0, hx1, 0.5, F - 0.5, hz1, 4, BODY, body)
span("Floor", hx1, 5.7, F - 0.5, F, -3.7, 3.7, FLOOR, floor)
span("Floor", -5.7, hx1, F - 0.5, F, -3.7, hz0, FLOOR, floor)
span("Floor", -5.7, hx0, F - 0.5, F, hz0, 3.7, FLOOR, floor)
span("Floor", hx0, hx1, F - 0.5, F, hz1, 3.7, FLOOR, floor)
span("Lip", -6.2, 6.2, F - 0.5, F + 0.15, 3.7, 4.2, TRIM, trim)
span("Lip", -6.2, 6.2, F - 0.5, F + 0.15, -4.2, -3.7, TRIM, trim)
span("Lip", -6.2, -5.7, F - 0.5, F + 0.15, -3.7, 3.7, TRIM, trim)
span("Lip", 5.7, 6.2, F - 0.5, F + 0.15, -3.7, 3.7, TRIM, trim)

-- a display spot under every toy
for _, cell in K.Cells do
	cyl("SpotRing", "y", cell[1], F + 0.02, cell[2], 0.06, 2.12, GLOW, with(glow, { collide = false }))
	cyl("Spot", "y", cell[1], F + 0.04, cell[2], 0.06, 1.94, DARK, { collide = false })
end

-- the shaft: dark walls, rings of light going down, a bright rim
span("ShaftBottom", hx0, hx1, 0.05, 0.15, hz0, hz1, PIT)
span("ShaftWall", hx0 - 0.02, hx0 + 0.06, 0.1, F, hz0, hz1, PIT)
span("ShaftWall", hx1 - 0.06, hx1 + 0.02, 0.1, F, hz0, hz1, PIT)
span("ShaftWall", hx0, hx1, 0.1, F, hz0 - 0.02, hz0 + 0.06, PIT)
span("ShaftWall", hx0, hx1, 0.1, F, hz1 - 0.06, hz1 + 0.02, PIT)
local function ring(name: string, y: number, thick: number, inset: number, extra: { [string]: any })
	span(name, hx0 - inset, hx0 - inset + thick, y, y + thick, hz0 - inset, hz1 + inset, GLOW, extra)
	span(name, hx1 + inset - thick, hx1 + inset, y, y + thick, hz0 - inset, hz1 + inset, GLOW, extra)
	span(name, hx0 - inset, hx1 + inset, y, y + thick, hz0 - inset, hz0 - inset + thick, GLOW, extra)
	span(name, hx0 - inset, hx1 + inset, y, y + thick, hz1 + inset - thick, hz1 + inset, GLOW, extra)
end
ring("HoleRim", F - 0.06, 0.2, 0.12, glow)
for i, y in { 2.9, 1.9, 0.9 } do
	ring("ShaftRing", y, 0.1, -0.06, with(glow, { transparency = 0.1 + i * 0.2 }))
end
-- a low clear guard between the shaft and the toys
local guard = { material = "Glass", transparency = 0.7, collide = false }
span("Guard", hx1 + 0.14, hx1 + 0.22, F, F + 0.7, hz0 - 0.2, hz1 + 0.1, GLASS, guard)
span("Guard", hx0, hx1 + 0.22, F, F + 0.7, hz0 - 0.22, hz0 - 0.14, GLASS, guard)

-- the prize door on the front of the cabinet
box("DoorFrame", K.Hole.x, 1.85, 4.06, 3.7, 2.5, 0.16, GOLD, metal)
box("Door", K.Hole.x, 1.85, 4.16, 3.1, 1.9, 0.1, PIT, { text = "PRIZE", textColor = GLOW })
for i = 0, 3 do
	box("BaseLight", -0.6 + i * 1.75, 0.95, 4.06, 1.25, 0.28, 0.12, GLOW, glow)
end

-- control deck -------------------------------------------------------------------
span("DeckLeg", 0.2, 5.4, 0.5, 3.1, 4, 4.7, BODY, body)
span("Deck", -5.6, 5.6, F - 0.75, F - 0.1, 4.2, 6.3, BODY, body)
span("DeckTop", -5.4, 5.4, F - 0.1, F, 4.4, 6.1, DARK)
span("DeckEdge", -5.7, 5.7, F - 0.6, F - 0.3, 6.25, 6.4, GLOW, glow)
cyl("StickBase", "y", K.Stick.x, F + 0.08, K.Stick.z, 0.2, 1.7, TRIM, trim)
cyl("StickBoot", "y", K.Stick.x, F + 0.2, K.Stick.z, 0.2, 1.1, DARK)
local stick = { group = "Stick", collide = false }
cyl("Shaft", "y", K.Stick.x, F + 0.8, K.Stick.z, 1.3, 0.3, STEEL, with(stick, metal))
ball("Knob", K.Stick.x, F + 1.55, K.Stick.z, 0.95, RED, stick)
ball("Shine", K.Stick.x - 0.18, F + 1.86, K.Stick.z + 0.18, 0.26, WHITE, with(stick, { material = "Neon" }))
cyl("ButtonBase", "y", K.Button.x, F + 0.08, K.Button.z, 0.2, 1.75, STEEL, metal)
cyl("DropButton", "y", K.Button.x, F + 0.3, K.Button.z, 0.4, 1.35, RED, { group = "Button", material = "Neon", collide = false })
box("CoinPlate", 4.3, F + 0.1, 5.2, 1.2, 0.2, 1.2, GOLD, metal)
box("CoinSlot", 4.3, F + 0.22, 5.2, 0.16, 0.06, 0.8, PIT)
for _, x in { -3.3, -2.55 } do
	cyl("Lamp", "y", x, F + 0.06, 5.2, 0.16, 0.45, GLOW, glow)
end

-- glass box ----------------------------------------------------------------------
local pane = { material = "Glass", transparency = 0.86 }
for _, x in { -5.85, 5.85 } do
	box("Post", x, 8.6, -3.85, 0.5, 9, 0.5, TRIM, trim)
	box("PostGlow", x * 0.955, 8.6, -3.6, 0.14, 8.8, 0.14, GLOW, glow)
	box("Post", x, 8.6, 3.85, 0.5, 9, 0.5, TRIM, with(front, trim))
	box("PostGlow", x, 8.6, 4.12, 0.16, 8.8, 0.1, GLOW, with(front, glow))
	box("GlassSide", x, 8.6, 0, 0.1, 9, 7.2, GLASS, pane)
end
box("GlassFront", 0, 8.6, 3.85, 11.2, 9, 0.1, GLASS, with(front, pane))
box("Back", 0, 8.6, -3.95, 11.4, 9, 0.2, DARK)
-- sunrise stripes on the back wall
for i = -4, 4 do
	local h = 7.6 - math.abs(i) * 0.75
	box("BackStripe", i * 1.24, F + 0.2 + h / 2, -3.82, 0.92, h, 0.08, if i % 2 == 0 then BODY else TRIM, if i % 2 == 0 then body else trim)
	ball("BackBulb", i * 1.24, F + 0.7 + h, -3.75, 0.34, WHITE, { material = "Neon", collide = false })
end

-- roof, marquee and topper --------------------------------------------------------
box("Roof", 0, 13.35, 0, 12.4, 0.6, 8.4, TRIM, with(top, trim))
for _, z in { -3.3, 3.3 } do
	box("Rail", 0, 12.95, z, 11.2, 0.22, 0.22, STEEL, with(top, metal))
end
box("InsideLight", 0, 13.0, 1.6, 9, 0.1, 0.4, WHITE, with(top, { material = "Neon", light = 14 }))
box("MarqueeBox", 0, 14.8, 0, 11.6, 2.3, 7.6, BODY, with(top, body))
box("Marquee", 0, 14.8, 3.9, 10, 1.7, 0.2, DARK, with(top, { text = "TOY CLAW", textColor = GLOW }))
for _, y in { 13.8, 15.8 } do
	box("MarqueeGlow", 0, y, 3.9, 10.4, 0.14, 0.24, GLOW, with(top, glow))
end
box("Cap", 0, 16.1, 0, 12.2, 0.35, 8.2, TRIM, with(top, trim))
for i = -5, 5 do
	ball("Bulb", i * 1.1, 16.4, 3.9, 0.42, if i % 2 == 0 then WHITE else GOLD, with(top, { material = "Neon" }))
end
-- a chunky star
for i, row in { { 0.5, 0 }, { 1.2, 0 }, { 3.4, 0 }, { 2.4, 0 }, { 1.9, 0 } } do
	box("Star", row[2], 18.0 - i * 0.34, 0, row[1], 0.36, 0.9, GOLD, with(top, { material = "Neon" }))
end

-- the claw: a bridge and trolley on the rails, a cable, a hub and three prongs -------
local claw = { group = "Claw", material = "Metal", collide = false }
local H = K.Hub
box("Bridge", 0, 12.75, 0, 0.5, 0.26, 6.8, STEEL, claw)
box("Trolley", 0, K.Pivot, 0, 1.5, 0.45, 1.5, TRIM, with(claw, { material = "SmoothPlastic", role = "trim" }))
box("Cable", 0, (K.Pivot + H) / 2, 0, 0.16, K.Pivot - H, 0.16, DARK, claw)
cyl("Hub", "y", 0, H, 0, 0.75, 1.5, BODY, with(claw, { material = "SmoothPlastic", role = "body" }))
cyl("HubGlow", "y", 0, H - 0.1, 0, 0.16, 1.58, GLOW, with(claw, { material = "Neon", role = "glow" }))
cyl("HubCap", "y", 0, H + 0.45, 0, 0.3, 0.8, STEEL, claw)
cyl("Palm", "y", 0, H - 0.45, 0, 0.2, 0.9, STEEL, claw)
for i = 1, 3 do
	-- a prong is drawn in the X/Y plane, then turned around the hub
	local turn = math.rad(K.Prongs[i])
	local function bar(r0: number, y0: number, r1: number, y1: number, thick: number, color: { number }, material: string)
		local r, y, dr, dy = (r0 + r1) / 2, (y0 + y1) / 2, r1 - r0, y1 - y0
		box("Prong" .. i, r * math.cos(turn), H + y, -r * math.sin(turn), math.sqrt(dr * dr + dy * dy) + thick * 0.4, thick, 0.34, color,
			with(claw, { material = material, rot = { 0, K.Prongs[i], math.deg(math.atan2(dy, dr)) } }))
	end
	bar(K.Hinge.r, K.Hinge.y, 1.3, -0.95, 0.24, STEEL, "Metal")
	bar(1.3, -0.95, 1.28, -1.75, 0.24, STEEL, "Metal")
	bar(1.28, -1.75, 0.78, -2.3, 0.22, GOLD, "SmoothPlastic")
end

box("PromptPoint", 0, 3, 6, 1, 1, 1, DARK, { transparency = 1, collide = false })

return spec.parts
