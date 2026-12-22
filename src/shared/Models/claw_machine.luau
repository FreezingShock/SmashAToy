-- The claw machine, rebuilt from the finished art (art/source/scenes.py) as parts, so it
-- needs no mesh upload. Sizes keep the game's claw travel: prize floor at y 4, claw at 11.8.
-- Parts in the "Claw" group move when it is played.
local Spec = require(script.Parent.Spec)

local PURPLE = { 123, 75, 224 }
local PINK = { 255, 79, 176 }
local GOLD = { 255, 194, 58 }
local CREAM = { 255, 233, 194 }
local DARK = { 43, 49, 66 }
local STEEL = { 154, 167, 184 }
local TEAL = { 53, 242, 208 }
local WHITE = { 244, 246, 255 }
local RED = { 226, 61, 78 }

local spec = Spec.new()
local box, cyl, ball = spec.box, spec.cyl, spec.ball
local metal = { material = "Metal" }

for _, x in { -5.3, 5.3 } do
	for _, z in { -3.3, 3.3 } do
		box("Foot", x, 0.25, z, 1.4, 0.5, 1.4, DARK)
	end
end
box("Base", 0, 2.0, 0, 12, 3, 8, PURPLE)
box("Lip", 0, 3.75, 0, 12.4, 0.5, 8.4, PINK)
box("PrizeFloor", 0, 3.97, 0, 11, 0.1, 7, CREAM)
box("ChuteFrame", -3.5, 2.0, 4.08, 3.6, 2.4, 0.16, GOLD, metal)
box("Chute", -3.5, 1.9, 4.2, 3, 1.9, 0.1, DARK)
box("ChuteWallBack", -3.5, 4.5, 1.2, 3.4, 1, 0.25, PINK)
box("ChuteWallSide", -1.8, 4.5, 2.4, 0.25, 1, 2.6, PINK)
box("Panel", 2, 3.3, 4.7, 5.6, 0.5, 1.5, DARK, { rot = { 14, 0, 0 } })
cyl("Stick", "y", 0.4, 4.0, 4.8, 1.1, 0.3, STEEL, metal)
ball("Knob", 0.4, 4.7, 4.8, 0.85, RED)
cyl("Button", "y", 2.4, 3.65, 4.9, 0.35, 0.9, TEAL, { material = "Neon" })
cyl("Button", "y", 3.8, 3.65, 4.9, 0.35, 0.9, GOLD, { material = "Neon" })
for i = 0, 4 do
	box("BaseLight", -4.4 + i * 2.2, 0.75, 4.06, 1.1, 0.3, 0.12, if i % 2 == 0 then GOLD else TEAL, { material = "Neon" })
end

for _, x in { -5.8, 5.8 } do
	for _, z in { -3.8, 3.8 } do
		box("Post", x, 8.5, z, 0.4, 9, 0.4, STEEL, metal)
	end
end
local glass = { material = "Glass", transparency = 0.82 }
box("GlassFront", 0, 8.5, 3.8, 11.2, 9, 0.1, { 190, 230, 255 }, glass)
box("GlassLeft", -5.8, 8.5, 0, 0.1, 9, 7.2, { 190, 230, 255 }, glass)
box("GlassRight", 5.8, 8.5, 0, 0.1, 9, 7.2, { 190, 230, 255 }, glass)
box("Back", 0, 8.5, -3.9, 11.2, 9, 0.2, { 60, 52, 96 })
box("Roof", 0, 13.35, 0, 12.4, 0.7, 8.4, PINK)
for _, z in { -0.9, 0.9 } do
	box("Rail", 0, 12.85, z, 11.2, 0.2, 0.2, STEEL, metal)
end
box("InsideLight", 0, 12.95, 2.8, 9, 0.1, 0.4, WHITE, { material = "Neon", light = 12 })

box("MarqueeBox", 0, 14.85, 0, 11.6, 2.3, 8, PURPLE)
box("Marquee", 0, 14.85, 4.05, 10, 1.7, 0.2, DARK, { text = "TOY CLAW", textColor = TEAL })
box("Cap", 0, 16.18, 0, 12.2, 0.35, 8.6, PINK)
for i = -5, 5 do
	ball("Bulb", i * 1.1, 16.15, 4.35, 0.45, if i % 2 == 0 then WHITE else GOLD, { material = "Neon" })
end

-- the claw: a trolley on the rails, a cable and three prongs
local claw = { group = "Claw", material = "Metal", collide = false }
local function with(more: { [string]: any }): { [string]: any }
	local out = table.clone(claw)
	for key, value in more do
		out[key] = value
	end
	return out
end
box("Trolley", 0, 12.6, 0, 1.6, 0.4, 2.2, PINK, with({ material = "SmoothPlastic" }))
box("Cable", 0, 12.3, 0, 0.2, 1, 0.2, DARK, claw)
box("Hub", 0, 11.8, 0, 1.3, 0.8, 1.3, GOLD, claw)
box("Collar", 0, 11.3, 0, 0.7, 0.3, 0.7, STEEL, claw)
for _, side in { -1, 1 } do
	local name = if side < 0 then "FingerL" else "FingerR"
	spec.bar(name, side * 0.4, 11.35, side * 1.2, 10.7, 0, 0.26, STEEL, claw)
	spec.bar(name, side * 1.2, 10.7, side * 0.75, 9.9, 0, 0.26, STEEL, claw)
	spec.bar(name, side * 0.75, 9.9, side * 0.45, 9.65, 0, 0.2, GOLD, claw)
end
box("FingerB", 0, 10.7, -0.75, 0.26, 1.5, 0.26, STEEL, with({ rot = { 20, 0, 0 } }))

box("PromptPoint", 0, 3, 4.8, 1, 1, 1, DARK, { transparency = 1, collide = false })

return spec.parts
