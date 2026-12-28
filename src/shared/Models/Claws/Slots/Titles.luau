-- The marquee with the machine's name, one per rarity, bigger at each stage.
-- To add a custom one: add an entry; `Claws.parts(rarity, stage, { title = "id" })` uses it.
local Kit = require(script.Parent.Parent.Kit)

type Rgb = { number }
type Look = { text: string, ink: Rgb, plate: Rgb, frame: Rgb, metal: boolean?, wing: (any, number, number) -> () }

local WHITE, GOLD, DARK = Kit.White, Kit.Gold, Kit.Dark

local function marquee(look: Look): (any, number) -> ()
	return function(k, s)
		local t = k.theme
		local material = if look.metal then { material = "Metal" } else nil
		k.box("MarqueeBox", 0, 14.8, 0, 11.6, 2.3, 7.6, t.body)
		k.box("Cap", 0, 16.1, 0, 12.2, 0.35, 8.2, t.trim)
		local w, h = 9 + s * 1.1, 1.5 + s * 0.35
		local z = 3.9 + s * 0.12
		k.box("MarqueeFrame", 0, 14.8, z, w + 0.7, h + 0.6, 0.3, look.frame, material)
		k.box("Marquee", 0, 14.8, z + 0.14, w, h, 0.2, look.plate, { text = look.text, textColor = look.ink })
		for _, side in { -1, 1 } do
			k.neon("MarqueeGlow", 0, 14.8 + side * (h / 2 + 0.06), z + 0.2, w, 0.12, 0.16, t.glow)
			if s >= 2 then
				k.neon("MarqueeGlow", side * (w / 2 + 0.02), 14.8, z + 0.2, 0.12, h, 0.16, t.glow)
			end
			if s == 3 then
				look.wing(k, side, w / 2 + 0.35)
			end
		end
	end
end

local Titles: { [string]: (any, number) -> () } = {}

Titles.common = marquee({ text = "TOY CLAW", ink = { 255, 232, 90 }, plate = DARK, frame = { 255, 79, 176 }, wing = function(k, side, x)
	k.box("MarqueeWing", side * (x + 0.4), 14.8, 4.1, 0.9, 1.7, 0.5, { 53, 242, 208 })
	k.box("MarqueeWing", side * (x + 1.1), 14.8, 4.1, 0.6, 0.9, 0.5, GOLD)
end })
Titles.uncommon = marquee({ text = "SPROUT CLAW", ink = { 190, 255, 110 }, plate = { 70, 42, 24 }, frame = { 146, 94, 50 }, wing = function(k, side, x)
	for i = 0, 2 do
		k.box("MarqueeWing", side * (x + 0.45), 14.1 + i * 0.7, 4.1, 1.3 - i * 0.2, 0.36, 0.5, if i == 1 then { 150, 236, 70 } else { 60, 170, 70 },
			{ rot = { 0, 0, side * 32 } })
	end
end })
Titles.rare = marquee({ text = "TIDE CLAW", ink = { 180, 246, 255 }, plate = { 12, 34, 96 }, frame = { 70, 196, 255 }, wing = function(k, side, x)
	k.box("MarqueeWing", side * (x + 0.4), 14.3, 4.1, 1, 1, 0.5, { 70, 196, 255 })
	k.box("MarqueeWing", side * (x + 0.9), 15.1, 4.1, 0.9, 0.8, 0.5, { 170, 236, 255 })
	k.box("MarqueeWing", side * (x + 0.5), 15.7, 4.1, 0.6, 0.5, 0.5, WHITE)
end })
Titles.epic = marquee({ text = "HEX CLAW", ink = { 140, 255, 150 }, plate = { 28, 12, 50 }, frame = { 60, 30, 100 }, wing = function(k, side, x)
	for i = 0, 2 do
		k.box("MarqueeWing", side * (x + 0.35 + i * 0.6), 15.2 + i * 0.25, 4.1, 0.65, 1.5 - i * 0.4, 0.3, { 74, 36, 126 })
	end
	k.neon("MarqueeWing", side * (x + 0.3), 14.2, 4.1, 0.5, 0.5, 0.4, { 140, 255, 150 }, { rot = { 0, 0, 45 } })
end })
Titles.legendary = marquee({ text = "DRAGON CLAW", ink = { 255, 214, 84 }, plate = { 74, 14, 18 }, frame = GOLD, metal = true, wing = function(k, side, x)
	k.box("MarqueeWing", side * (x + 0.35), 14.8, 4.1, 0.8, 2.6, 0.6, GOLD, { material = "Metal" })
	k.box("MarqueeWing", side * (x + 0.35), 14.8, 4.45, 0.6, 0.6, 0.3, { 255, 40, 60 }, { material = "Neon", rot = { 0, 0, 45 } })
	k.box("MarqueeWing", side * (x + 1.0), 15.4, 4.1, 0.6, 1, 0.5, { 200, 40, 34 })
end })
Titles.mythic = marquee({ text = "DREAM CLAW", ink = { 226, 30, 140 }, plate = WHITE, frame = { 255, 110, 190 }, wing = function(k, side, x)
	k.ball("MarqueeWing", side * (x + 0.3), 14.5, 4.1, 1.5, WHITE)
	k.ball("MarqueeWing", side * (x + 1.0), 14.3, 4.1, 1.1, { 214, 240, 255 })
	k.ball("MarqueeWing", side * (x + 0.5), 15.4, 4.1, 1.1, { 255, 220, 240 })
end })
Titles.divine = marquee({ text = "SKY CLAW", ink = { 40, 130, 230 }, plate = { 246, 250, 255 }, frame = GOLD, metal = true, wing = function(k, side, x)
	for i = 0, 3 do
		k.box("MarqueeWing", side * (x + 0.8 - i * 0.12), 14.1 + i * 0.52, 4.1, 1.8 + i * 0.35, 0.42, 0.36, if i % 2 == 0 then WHITE else { 206, 232, 255 },
			{ rot = { 0, 0, side * (8 + i * 8) } })
	end
end })

return Titles
