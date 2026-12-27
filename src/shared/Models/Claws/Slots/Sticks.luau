-- Joysticks, one per rarity, each fancier at stages 2 and 3. A stick stands on the control deck
-- and tilts about its foot as the player steers, so every part goes in the "Stick" group.
-- To add a custom one: add an entry; `Claws.parts(rarity, stage, { stick = "id" })` uses it.
local Config = require(script.Parent.Parent.Parent.Parent.Config)
local Kit = require(script.Parent.Parent.Kit)

local K = Config.Claw
local X, Z, F = K.Stick.x, K.Stick.z, K.Floor
local NEON, METAL = "Neon", "Metal"
local WHITE, GOLD, STEEL, DARK = Kit.White, Kit.Gold, Kit.Steel, Kit.Dark

type Rgb = { number }

-- drawing in the stick's own space: x and z from its middle, y from the deck
local function hand(k: any)
	local h = {}
	local function extra(material: string?, more: any?)
		return Kit.with({ group = "Stick", collide = false, material = material }, more)
	end
	function h.box(x: number, y: number, z: number, w: number, high: number, d: number, color: Rgb, material: string?, rot: { number }?)
		k.box("StickPart", X + x, F + y, Z + z, w, high, d, color, extra(material, { rot = rot }))
	end
	function h.ball(x: number, y: number, z: number, size: number, color: Rgb, material: string?)
		k.ball("StickPart", X + x, F + y, Z + z, size, color, extra(material))
	end
	function h.disc(x: number, y: number, z: number, high: number, size: number, color: Rgb, material: string?)
		k.cyl("StickPart", "y", X + x, F + y, Z + z, high, size, color, extra(material))
	end
	function h.around(count: number, radius: number, draw: (number, number, number) -> (), turn: number?)
		for i = 1, count do
			local a = (i / count + (turn or 0)) * math.pi * 2
			draw(math.cos(a) * radius, math.sin(a) * radius, -math.deg(a))
		end
	end
	return h
end

local Sticks: { [string]: (any, number) -> () } = {}

-- a red arcade ball, then a ringed one, then a star
function Sticks.common(k, s)
	local h, t = hand(k), k.theme
	h.disc(0, 0.8, 0, 1.3, 0.3, STEEL, METAL)
	if s < 3 then
		h.ball(0, 1.55, 0, 0.95, Kit.Red)
		h.ball(-0.18, 1.86, 0.18, 0.26, WHITE, NEON)
	end
	if s >= 2 then
		h.disc(0, 0.6, 0, 0.16, 0.62, t.glow, NEON)
	end
	if s == 2 then
		h.disc(0, 1.5, 0, 0.18, 1.12, GOLD, METAL)
	elseif s == 3 then
		h.disc(0, 1.0, 0, 0.16, 0.7, t.trim, NEON)
		h.box(0, 1.6, 0, 0.75, 0.5, 0.75, GOLD, NEON)
		h.around(4, 0.55, function(x, z, turn)
			h.box(x, 1.6, z, 0.5, 0.36, 0.36, GOLD, nil, { 0, turn, 0 })
		end)
		h.box(0, 1.95, 0, 0.36, 0.3, 0.36, WHITE, NEON)
	end
end

-- a sprout, then a daisy, then a sunflower with a ladybug on it
function Sticks.uncommon(k, s)
	local h = hand(k)
	local green, leaf = { 60, 160, 66 }, { 130, 226, 84 }
	h.disc(0, 0.8, 0, 1.3, 0.26, green)
	for _, side in { -1, 1 } do
		h.box(side * 0.36, 0.85 + side * 0.12, 0, 0.6, 0.14, 0.36, leaf, nil, { 0, 0, side * 28 })
	end
	if s == 1 then
		h.ball(0, 1.45, 0, 0.6, leaf)
		h.box(-0.36, 1.7, 0, 0.7, 0.16, 0.5, leaf, nil, { 0, 0, -30 })
		h.box(0.36, 1.7, 0, 0.7, 0.16, 0.5, green, nil, { 0, 0, 30 })
	else
		local petal, count = if s == 2 then WHITE else { 255, 206, 48 }, if s == 2 then 6 else 8
		h.around(count, 0.62, function(x, z, turn)
			h.box(x, 1.5, z, 0.62, 0.16, 0.42, petal, nil, { 0, turn, 0 })
		end)
		if s == 3 then
			h.around(8, 0.5, function(x, z, turn)
				h.box(x, 1.62, z, 0.5, 0.14, 0.3, { 255, 150, 40 }, nil, { 0, turn, 0 })
			end, 1 / 16)
		end
		h.disc(0, 1.64, 0, 0.3, 0.72, if s == 2 then { 255, 214, 60 } else { 110, 62, 34 })
		if s == 3 then
			h.ball(0.1, 1.86, 0.05, 0.38, Kit.Red)
			h.box(0.1, 1.92, 0.24, 0.2, 0.2, 0.16, DARK)
		end
	end
end

-- a pearl, then a pearl in a shell, then a trident
function Sticks.rare(k, s)
	local h, t = hand(k), k.theme
	local pearl, sea = { 236, 246, 255 }, { 54, 206, 220 }
	h.disc(0, 0.75, 0, 1.2, 0.28, if s == 3 then GOLD else sea, if s == 3 then METAL else nil)
	if s < 3 then
		h.ball(0, 1.6, 0, 0.8, pearl)
		h.ball(-0.16, 1.86, 0.14, 0.22, WHITE, NEON)
	end
	if s == 2 then
		h.around(7, 0.5, function(x, z, turn)
			h.box(x, 1.36, z, 0.5, 0.2, 0.34, { 255, 128, 150 }, nil, { 0, turn, 18 })
		end)
	elseif s == 3 then
		h.box(0, 1.32, 0, 1.4, 0.24, 0.3, GOLD, METAL)
		for x = -1, 1 do
			h.box(x * 0.58, 1.75, 0, 0.24, 0.8, 0.26, GOLD, METAL)
			h.box(x * 0.58, 2.2, 0, 0.34, 0.24, 0.34, t.glow, NEON)
		end
		h.ball(0, 1.3, 0.16, 0.5, sea, NEON)
	end
end

-- a candle, then a bubbling potion, then a crystal staff
function Sticks.epic(k, s)
	local h, t = hand(k), k.theme
	if s == 1 then
		h.disc(0, 0.85, 0, 1.4, 0.62, { 240, 232, 210 })
		h.box(0.28, 1.2, 0.1, 0.16, 0.5, 0.2, { 255, 250, 232 })
		h.box(0, 1.72, 0, 0.32, 0.4, 0.32, { 255, 150, 40 }, NEON, { 0, 45, 0 })
		h.box(0, 1.98, 0, 0.18, 0.3, 0.18, { 255, 236, 130 }, NEON, { 0, 45, 0 })
	elseif s == 2 then
		h.disc(0, 0.6, 0, 0.9, 0.3, DARK)
		h.ball(0, 1.35, 0, 1.12, { 120, 255, 140 }, NEON)
		h.disc(0, 1.35, 0, 0.2, 1.2, t.trim)
		h.disc(0, 1.95, 0, 0.3, 0.46, { 206, 190, 240 })
		h.disc(0, 2.14, 0, 0.18, 0.36, { 150, 96, 50 })
	else
		h.disc(0, 0.8, 0, 1.3, 0.3, { 58, 30, 86 })
		h.disc(0, 1.28, 0, 0.18, 0.7, GOLD, METAL)
		h.box(0, 1.8, 0, 0.6, 0.9, 0.6, t.trim, NEON, { 0, 45, 0 })
		h.box(0, 2.3, 0, 0.34, 0.3, 0.34, WHITE, NEON, { 0, 45, 0 })
		h.around(4, 0.48, function(x, z, turn)
			h.box(x, 1.6, z, 0.2, 0.62, 0.2, GOLD, METAL, { 0, turn, -14 })
		end)
	end
end

-- a gold knob, then a sword hilt, then a crowned ruby
function Sticks.legendary(k, s)
	local h = hand(k)
	local ruby = { 255, 40, 60 }
	if s == 2 then
		h.box(0, 0.62, 0, 0.42, 0.9, 0.18, STEEL, METAL)
		h.box(0, 1.1, 0, 1.4, 0.26, 0.4, GOLD, METAL)
		h.disc(0, 1.5, 0, 0.7, 0.34, { 130, 40, 30 })
		h.ball(0, 1.95, 0, 0.56, ruby, NEON)
	else
		h.disc(0, 0.8, 0, 1.3, 0.32, GOLD, METAL)
		if s == 1 then
			h.ball(0, 1.55, 0, 0.95, GOLD, METAL)
			h.disc(0, 1.55, 0, 0.16, 1.02, ruby)
		else
			h.disc(0, 1.3, 0, 0.34, 1.2, GOLD, METAL)
			h.around(5, 0.52, function(x, z, turn)
				h.box(x, 1.65, z, 0.2, 0.5, 0.3, GOLD, METAL, { 0, turn, 0 })
				h.ball(x, 1.98, z, 0.24, { 255, 240, 170 }, NEON)
			end)
			h.box(0, 1.62, 0, 0.62, 0.62, 0.62, ruby, NEON, { 0, 45, 0 })
		end
	end
end

-- a lollipop, then a heart wand, then a unicorn horn
function Sticks.mythic(k, s)
	local h, t = hand(k), k.theme
	h.disc(0, 0.75, 0, 1.2, 0.22, WHITE)
	if s == 1 then
		h.ball(0, 1.55, 0, 0.95, { 255, 84, 160 })
		h.disc(0, 1.55, 0, 0.16, 1.02, WHITE)
		h.box(0, 1.55, 0, 0.16, 1, 0.3, WHITE)
	elseif s == 2 then
		h.box(0, 1.4, 0, 0.6, 0.6, 0.4, { 255, 60, 130 }, NEON, { 0, 0, 45 })
		h.ball(-0.24, 1.66, 0, 0.6, { 255, 60, 130 }, NEON)
		h.ball(0.24, 1.66, 0, 0.6, { 255, 60, 130 }, NEON)
		h.disc(0, 0.95, 0, 0.14, 0.6, GOLD, METAL)
	else
		for i, size in { 0.92, 0.74, 0.56, 0.38, 0.2 } do
			h.box(0, 0.95 + i * 0.27, 0, size, 0.28, size, if i % 2 == 1 then WHITE else t.trim, if i % 2 == 1 then nil else NEON, { 0, i * 22, 0 })
		end
		h.around(6, 0.56, function(x, z)
			h.ball(x, 1.02, z, 0.36, { 160, 226, 255 })
		end)
	end
end

-- a little cloud, then a halo, then a winged sun
function Sticks.divine(k, s)
	local h, t = hand(k), k.theme
	h.disc(0, 0.75, 0, 1.2, 0.26, if s == 1 then WHITE else GOLD, if s == 1 then nil else METAL)
	if s == 1 then
		h.ball(0, 1.5, 0, 0.8, WHITE)
		h.ball(-0.42, 1.4, 0.08, 0.6, WHITE)
		h.ball(0.42, 1.4, -0.05, 0.6, { 222, 240, 255 })
	else
		h.ball(0, 1.5, 0, 0.72, if s == 2 then t.glow else { 255, 226, 110 }, NEON)
		h.around(8, 0.66, function(x, z, turn)
			h.box(x, 1.5, z, 0.18, 0.16, 0.56, GOLD, METAL, { 0, turn, 0 })
		end)
		if s == 3 then
			for _, side in { -1, 1 } do
				for i = 1, 3 do
					h.box(side * (0.75 + i * 0.12), 1.42 + i * 0.2, 0.1, 0.8 - i * 0.12, 0.16, 0.34, WHITE, nil, { 0, 0, side * (14 + i * 10) })
				end
			end
			h.box(0, 1.92, 0, 0.3, 0.3, 0.3, WHITE, NEON, { 0, 45, 0 })
		end
	end
end

return Sticks
