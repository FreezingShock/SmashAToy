-- Lights, one set per rarity: they run along the marquee and the front posts, more of them at each
-- stage, and blink in turn. To add a custom set: add an entry;
-- `Claws.parts(rarity, stage, { lights = "id" })` uses it.
local Kit = require(script.Parent.Parent.Kit)

type Rgb = { number }
type Lamp = (k: any, x: number, y: number, z: number, i: number, phase: number) -> ()

local WHITE, GOLD = Kit.White, Kit.Gold

-- calls `lamp` for every place a light belongs at this stage
local function string_(k: any, lamp: Lamp)
	local s = k.stage
	local n = 0
	local count = 9 + s * 2
	for i = 0, count - 1 do
		n += 1
		lamp(k, -5.5 + 11 * i / (count - 1), 16.42, 3.85, n, i / 6)
	end
	if s >= 2 then
		k.sides(function(side)
			for i = 0, 5 do
				n += 1
				lamp(k, side * 6.35, 5.2 + i * 1.35, 4.0, n, i / 6)
			end
		end)
	end
	if s == 3 then
		k.sides(function(side)
			for i = 0, 3 do
				n += 1
				lamp(k, side * 6.35, 16.42, 2.2 - i * 1.7, n, (i + 2) / 6)
			end
		end)
		for i = 0, 7 do
			n += 1
			lamp(k, -5.25 + i * 1.5, 0.62, 4.35, n, i / 6)
		end
	end
end

local function bulbs(colors: { Rgb }, size: number): (any, number) -> ()
	return function(k)
		string_(k, function(_, x, y, z, i, phase)
			k.ball("Light", x, y, z, size, colors[(i - 1) % #colors + 1], { material = "Neon", anim = Kit.blink(phase, 1.2) })
		end)
	end
end

local Lights: { [string]: (any, number) -> () } = {}

Lights.common = bulbs({ WHITE, GOLD }, 0.44)
Lights.rare = bulbs({ { 170, 240, 255 }, { 90, 200, 255 }, WHITE }, 0.5) -- bubbles
Lights.legendary = bulbs({ { 255, 206, 70 }, { 255, 70, 50 } }, 0.5) -- coins and rubies

-- fireflies drift around where they hang
function Lights.uncommon(k)
	string_(k, function(_, x, y, z, i, phase)
		local color = if i % 3 == 0 then { 255, 140, 190 } else { 240, 255, 120 }
		k.ball("Light", x, y + 0.1, z + 0.1, 0.36, color, { material = "Neon", anim = Kit.bob(0.16, 2.2, phase) })
		if i % 3 == 0 then
			k.box("LightLeaf", x, y - 0.14, z, 0.4, 0.12, 0.34, { 96, 200, 72 })
		end
	end)
end

-- candles with flames
function Lights.epic(k)
	string_(k, function(_, x, y, z, i, phase)
		k.box("Candle", x, y, z, 0.3, 0.42, 0.3, { 236, 226, 206 })
		k.box("Light", x, y + 0.36, z, 0.2, 0.34, 0.2, if i % 4 == 0 then { 140, 255, 150 } else { 255, 164, 60 },
			{ material = "Neon", rot = { 0, 45, 0 }, anim = Kit.blink(phase, 2) })
	end)
end

-- gumdrops
function Lights.mythic(k)
	local colors = { { 255, 96, 160 }, { 120, 226, 255 }, { 255, 230, 110 }, { 180, 130, 255 } }
	string_(k, function(_, x, y, z, i, phase)
		k.box("Light", x, y, z, 0.46, 0.4, 0.42, colors[i % 4 + 1], { material = "Neon", anim = Kit.blink(phase, 1.4) })
	end)
end

-- small diamonds of light
function Lights.divine(k)
	string_(k, function(_, x, y, z, i, phase)
		k.box("Light", x, y + 0.05, z, 0.36, 0.36, 0.3, if i % 2 == 0 then { 255, 226, 120 } else { 190, 250, 255 },
			{ material = "Neon", rot = { 0, 0, 45 }, anim = Kit.blink(phase, 0.8) })
	end)
end

return Lights
