-- The four hired workers: stubby voxel helper bots sharing one body, each with its own colour,
-- headgear and tool. About 6 studs tall, front +Z, origin between the feet. The groups LegL,
-- LegR, ArmL and ArmR are what WorkerView swings; each limb turns about its part named "Joint".
local Spec = require(script.Parent.Spec)

local INK = { 34, 30, 52 }
local STEEL = { 165, 176, 198 }
local WOOD = { 160, 110, 70 }
local WHITE = { 244, 246, 255 }
local GOLD = { 255, 204, 60 }
local NEON = { material = "Neon", collide = false }

local function extend(base: { [string]: any }, extra: { [string]: any }): { [string]: any }
	local out = table.clone(base)
	for key, value in extra do
		out[key] = value
	end
	return out
end

-- body in `main` with `trim` accents and `eyes` glowing on a dark face screen
local function body(main: { number }, trim: { number }, eyes: { number })
	local spec = Spec.new()
	for _, side in { -1, 1 } do
		local leg = { group = if side < 0 then "LegL" else "LegR" }
		spec.box("Joint", side * 0.6, 1.5, 0, 0.5, 0.4, 0.5, STEEL, leg)
		spec.box("Shin", side * 0.6, 0.9, 0, 0.6, 0.9, 0.6, STEEL, leg)
		spec.box("Boot", side * 0.6, 0.25, 0.2, 0.9, 0.5, 1.3, INK, leg)
	end
	spec.box("Hips", 0, 1.65, 0, 1.9, 0.4, 1.3, INK)
	spec.box("Torso", 0, 2.6, 0, 2.2, 1.5, 1.5, main)
	spec.box("Belt", 0, 1.95, 0, 2.3, 0.25, 1.6, trim)
	spec.box("Chest", 0, 2.75, 0.77, 1.1, 0.7, 0.1, trim)
	spec.box("Light", 0, 2.75, 0.84, 0.35, 0.35, 0.08, eyes, NEON)
	spec.box("Neck", 0, 3.5, 0, 0.6, 0.3, 0.6, STEEL)
	spec.box("Head", 0, 4.45, 0, 2.3, 1.7, 1.8, main)
	spec.box("Screen", 0, 4.4, 0.93, 1.8, 1.1, 0.1, INK)
	for _, side in { -1, 1 } do
		spec.box("Eye", side * 0.42, 4.55, 1, 0.38, 0.45, 0.08, eyes, NEON)
		spec.box("Ear", side * 1.27, 4.45, 0, 0.25, 0.7, 0.7, trim)
	end
	spec.box("Mouth", 0, 4.08, 1, 0.55, 0.14, 0.08, eyes, NEON)
	for _, side in { -1, 1 } do
		local arm = { group = if side < 0 then "ArmL" else "ArmR" }
		spec.box("Joint", side * 1.35, 3.05, 0, 0.55, 0.55, 0.7, trim, arm)
		spec.box("Arm", side * 1.45, 2.35, 0, 0.45, 1, 0.5, STEEL, arm)
		spec.box("Hand", side * 1.45, 1.7, 0.05, 0.65, 0.5, 0.7, main, arm)
	end
	return spec
end

local arm = { group = "ArmR", collide = false }
local Bots = {}

do -- Dusty the Sweeper: cap, parts basket on the back, broom
	local teal, dark = { 70, 205, 210 }, { 30, 120, 150 }
	local spec = body(teal, dark, { 120, 255, 240 })
	spec.box("Cap", 0, 5.45, 0, 2.4, 0.35, 1.9, GOLD)
	spec.box("Peak", 0, 5.35, 1.15, 1.6, 0.18, 0.6, GOLD)
	spec.box("Basket", 0, 2.7, -1.25, 1.9, 1.5, 0.9, WOOD, { material = "WoodPlanks" })
	spec.box("Rim", 0, 3.5, -1.25, 2.1, 0.22, 1.1, INK)
	for i, c in { { 255, 100, 150 }, { 255, 204, 60 }, { 110, 230, 110 } } do
		spec.box("Scrap", (i - 2) * 0.55, 3.75 - (i % 2) * 0.1, -1.25, 0.45, 0.45, 0.45, c, { collide = false })
	end
	spec.box("Handle", 1.45, 1.9, 0.7, 0.25, 3.2, 0.25, WOOD, extend(arm, { rot = { -20, 0, 0 } }))
	spec.box("Head", 1.45, 0.45, 1.25, 1.5, 0.35, 0.55, dark, arm)
	spec.box("Bristles", 1.45, 0.15, 1.25, 1.5, 0.3, 0.5, GOLD, arm)
	Bots.sweeper = spec.parts
end

do -- Penny the Cashier: visor, bow tie, a big coin
	local green, dark = { 110, 215, 110 }, { 40, 120, 80 }
	local spec = body(green, dark, { 255, 236, 120 })
	spec.box("Band", 0, 5.2, 0, 2.4, 0.25, 1.9, INK)
	spec.box("Visor", 0, 5.2, 1.25, 2.2, 0.14, 0.75, { 80, 255, 170 }, { transparency = 0.3, collide = false })
	for _, side in { -1, 1 } do
		spec.box("Bow", side * 0.32, 3.3, 0.85, 0.45, 0.4, 0.18, { 255, 90, 140 }, { collide = false })
	end
	spec.box("Knot", 0, 3.3, 0.88, 0.22, 0.22, 0.2, GOLD, { collide = false })
	spec.cyl("Coin", "z", 1.45, 1.75, 0.55, 0.22, 1.2, GOLD, arm)
	spec.cyl("Stamp", "z", 1.45, 1.75, 0.68, 0.08, 0.7, { 255, 236, 140 }, arm)
	spec.box("Pouch", -1.2, 1.75, 0.6, 0.7, 0.75, 0.5, WOOD, { material = "Fabric", collide = false })
	Bots.cashier = spec.parts
end

do -- Bonk the Basher: hard hat, shoulder pads, mallet
	local red, dark = { 240, 85, 90 }, { 150, 40, 60 }
	local spec = body(red, dark, { 255, 210, 90 })
	spec.box("Brim", 0, 5.4, 0, 2.7, 0.2, 2.2, GOLD)
	spec.box("Hat", 0, 5.75, 0, 2, 0.55, 1.6, GOLD)
	spec.box("Lamp", 0, 5.75, 0.85, 0.45, 0.35, 0.15, WHITE, NEON)
	for _, side in { -1, 1 } do
		spec.box("Pad", side * 1.45, 3.45, 0, 0.9, 0.35, 1.1, INK)
		spec.box("Stud", side * 1.45, 3.75, 0, 0.3, 0.25, 0.3, STEEL, { collide = false })
	end
	spec.box("Grip", 1.45, 2, 0.75, 0.3, 0.3, 1.9, WOOD, arm)
	spec.box("Mallet", 1.45, 2, 2.1, 1.5, 1.2, 1.1, STEEL, extend(arm, { material = "Metal" }))
	spec.box("Stripe", 1.45, 2, 2.1, 0.35, 1.3, 1.2, GOLD, arm)
	Bots.basher = spec.parts
end

do -- Hooks the Stocker: antenna, claw hand, a crate on the back
	local violet, dark = { 160, 110, 240 }, { 90, 60, 170 }
	local spec = body(violet, dark, { 255, 130, 240 })
	spec.box("Mast", 0, 5.65, 0, 0.2, 0.7, 0.2, STEEL)
	spec.ball("Bulb", 0, 6.15, 0, 0.55, { 255, 110, 220 }, NEON)
	spec.box("Crate", 0, 2.8, -1.3, 1.7, 1.7, 1, { 255, 150, 70 })
	spec.box("Tape", 0, 2.8, -1.82, 0.35, 1.72, 0.05, GOLD, { collide = false })
	spec.box("Wrist", 1.45, 1.35, 0.1, 0.8, 0.25, 0.8, STEEL, arm)
	for _, side in { -1, 1 } do
		spec.box("Prong", 1.45 + side * 0.34, 0.95, 0.1, 0.16, 0.65, 0.3, STEEL, arm)
		spec.box("Tip", 1.45 + side * 0.22, 0.6, 0.1, 0.34, 0.16, 0.3, GOLD, arm)
	end
	Bots.stocker = spec.parts
end

return Bots
