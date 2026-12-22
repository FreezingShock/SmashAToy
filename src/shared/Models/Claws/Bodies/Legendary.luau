-- Legendary, "Dragon Claw": a hoard with a keeper. A crown, then braziers and a pile of gold, then
-- the dragon itself, wings out, resting its head over the marquee.
local Kit = require(script.Parent.Parent.Kit)

local WHITE, DARK, GOLD = Kit.White, Kit.Dark, Kit.Gold
local RED, DEEP, SCALE = { 206, 44, 36 }, { 132, 24, 30 }, { 236, 84, 44 }
local EMBER, FLAME, RUBY = { 255, 128, 30 }, { 255, 214, 84 }, { 255, 40, 60 }
local STONE, BELLY = { 84, 62, 78 }, { 255, 208, 120 }
local METAL = { material = "Metal" }
local HOT = { material = "Neon" }

local HOARD = {
	"rrrrrrrrrrrrrrr",
	"rtrrrtrrrtrrrtr",
	"rttrttrrrttrttr",
	"rtttttrrrtttttr",
	"rtwtwtrrrtwtwtr",
	"rtttttrrrtttttr",
	"rtttttrjrtttttr",
	"rttttgggggttttr",
	"rttgggjgggggttr",
	"rgggggggggjgggr",
	"gggjggggggggggg",
}
local CROWN = {
	"#...#...#",
	"#..###..#",
	"##.###.##",
	"#########",
	"##o###o##",
	"#########",
}

local function coins(k: any, x: number, y: number, z: number, count: number)
	for i = 0, count - 1 do
		k.cyl("Coin", "y", x + (i % 3 - 1) * 0.16, y + 0.12 + i * 0.24, z + (i % 2) * 0.12, 0.22, 1, if i % 2 == 0 then GOLD else FLAME, METAL)
	end
end

local function fire(k: any, x: number, y: number, z: number, size: number)
	for i, layer in { { 1, EMBER }, { 0.7, FLAME }, { 0.4, WHITE } } do
		k.box("Fire", x, y + size * (0.3 + i * 0.32), z, size * layer[1], size * 0.8, size * layer[1], layer[2],
			{ material = "Neon", rot = { 0, 45, 0 }, anim = Kit.bob(size * 0.12, 5 + i, i / 3) })
	end
end

return function(k: any, s: number)
	Kit.cabinet(k)
	Kit.emblem(k, { "#..#..#", "#.###.#", "#######", "#o#o#o#", "#######" }, FLAME)
	k.pixels("Hoard", 0, 4.2, -3.82, 0.755, 0.08, HOARD, { r = DEEP, t = STONE, w = { FLAME, HOT }, g = { GOLD, METAL }, j = { RUBY, HOT } })
	-- scales down the sides
	k.sides(function(side)
		for row = 0, 2 do
			for i = 0, 3 - row % 2 do
				k.box("Scale", side * 6.04, 1.1 + row * 0.85, -2.7 + i * 1.8 + (row % 2) * 0.9, 0.2, 0.8, 1.5, if (row + i) % 2 == 0 then SCALE else GOLD)
			end
		end
	end)

	if s == 1 then
		k.box("Cushion", 0, 16.6, 0, 4.6, 0.6, 3, DEEP)
		k.pixels("Crown", 0, 16.9, 0, 0.42, 1.4, CROWN, { ["#"] = { GOLD, METAL }, o = { RUBY, HOT } }, nil, { o = 1.7 })
		return
	end

	-- battlements along the roof
	for i = -3, 3 do
		if math.abs(i) > (if s == 3 then 1 else 0) then
			k.box("Merlon", i * 1.75, 16.7, 3.3, 1.1, 0.9, 0.9, STONE)
			k.box("MerlonCap", i * 1.75, 17.2, 3.3, 1.3, 0.2, 1.1, GOLD, METAL)
		end
	end
	-- braziers either side
	k.sides(function(side)
		k.box("BrazierFoot", side * 7.3, 0.7, 2.6, 1.9, 0.8, 1.9, STONE)
		k.box("BrazierPole", side * 7.3, 3.2, 2.6, 0.7, 4.4, 0.7, GOLD, METAL)
		k.box("BrazierBowl", side * 7.3, 5.7, 2.6, 2, 0.8, 2, STONE)
		k.box("BrazierRim", side * 7.3, 6.15, 2.6, 2.2, 0.24, 2.2, GOLD, METAL)
		fire(k, side * 7.3, 6.0, 2.6, 1.5)
		coins(k, side * 4.9, 16.3, 1.2, if side < 0 then 6 else 4)
		coins(k, side * 5.1, 16.3, -0.6, 3)
	end)

	if s == 2 then
		-- a mountain of coins with a sword in it
		k.box("Pile", 0, 16.6, 0, 7.4, 0.7, 4.6, GOLD, METAL)
		k.box("Pile", 0.2, 17.3, 0, 5.4, 0.7, 3.4, FLAME, METAL)
		k.box("Pile", -0.1, 18, 0, 3.4, 0.7, 2.2, GOLD, METAL)
		for i, at in { { -2.6, 17.1, 1.8 }, { 2.4, 17.1, 1.9 }, { 1.4, 17.9, 1.4 }, { -1.2, 17.9, 1.3 } } do
			k.box("Jewel", at[1], at[2], at[3], 0.6, 0.6, 0.6, if i % 2 == 0 then RUBY else { 60, 255, 150 }, { material = "Neon", rot = { 0, 45, 0 } })
		end
		local float = Kit.spin(0, 0, 45, 0.25)
		k.box("Blade", 0, 19.4, 0, 0.7, 2, 0.24, { 226, 236, 250 }, { material = "Metal", anim = float })
		k.box("Guard2", 0, 20.5, 0, 2.2, 0.4, 0.5, GOLD, { material = "Metal", anim = float })
		k.box("Grip", 0, 21.1, 0, 0.4, 0.9, 0.4, DEEP, { anim = float })
		k.box("Pommel", 0, 21.7, 0, 0.6, 0.5, 0.6, RUBY, { material = "Neon", anim = float })
		return
	end

	-- the dragon
	local breathe = Kit.bob(0.12, 1.3)
	k.box("Body", 0, 17.4, -1.4, 6.4, 2.2, 4.2, RED)
	k.box("Back", 0, 18.6, -1.7, 4.6, 0.8, 3, SCALE)
	k.box("Neck", 0, 18.6, 0.8, 2.6, 2.6, 2.2, RED, { anim = breathe })
	k.box("NeckBelly", 0, 18.2, 2.0, 1.8, 2, 0.4, BELLY, { anim = breathe })
	k.box("DragonHead", 0, 19.9, 1.6, 4, 2.2, 3, RED, { anim = breathe })
	k.box("Brow", 0, 21.1, 1.2, 3.4, 0.4, 2, SCALE, { anim = breathe })
	k.box("Snout", 0, 19.4, 3.7, 2.8, 1.2, 1.8, SCALE, { anim = breathe })
	k.box("Jaw", 0, 18.6, 3.4, 2.5, 0.5, 2, DEEP, { anim = Kit.bob(0.22, 1.3) })
	k.sides(function(side)
		k.neon("DragonEye", side * 1.45, 20.3, 3.12, 0.8, 0.6, 0.16, FLAME, { anim = breathe })
		k.box("DragonPupil", side * 1.4, 20.3, 3.22, 0.22, 0.6, 0.1, DARK, { anim = breathe })
		k.neon("Nostril", side * 0.8, 19.7, 4.64, 0.4, 0.34, 0.1, EMBER, { anim = Kit.blink(0, 1.3) })
		k.box("Fang", side * 1.0, 18.75, 4.4, 0.32, 0.7, 0.32, WHITE, { anim = breathe })
		k.box("Horn", side * 1.8, 21.5, 0.6, 0.6, 1.4, 0.6, GOLD, { material = "Metal", rot = { -24, 0, side * -20 }, anim = breathe })
		-- wings spread over the machine
		local flap = Kit.sway(side * 3, 18, side * 6, 1.6)
		k.box("WingArm", side * 5.4, 19.8, -2, 5.4, 0.6, 0.7, RED, { rot = { 0, 0, side * 34 }, anim = flap })
		k.box("WingArm", side * 8.3, 20.4, -2, 2.6, 0.5, 0.6, RED, { rot = { 0, 0, side * -36 }, anim = flap })
		for i, w in { { 4.6, 18.4, 1.6, 1.9 }, { 6.1, 18.9, 1.5, 2.9 }, { 7.5, 19.0, 1.4, 3.3 }, { 8.7, 18.4, 1.1, 2.6 } } do
			k.box("WingSkin", side * w[1], w[2], -2.1, w[3], w[4], 0.24, if i % 2 == 0 then EMBER else { 255, 166, 60 }, { anim = flap })
		end
		-- claws gripping the marquee
		for i = -1, 1 do
			k.box("Talon", side * 4.3 + i * 0.6, 16.3, 4.1, 0.42, 1, 0.8, GOLD, METAL)
		end
		k.box("Paw", side * 4.3, 16.7, 2.9, 2, 0.9, 2.2, RED)
		-- hoard on the ground
		k.box("Pile", side * 7.9, 0.8, 0.1, 1.9, 0.8, 2.6, GOLD, METAL)
		coins(k, side * 7.8, 1.2, 0.4, 5)
		k.box("Jewel", side * 8.2, 1.5, -0.6, 0.7, 0.7, 0.7, RUBY, { material = "Neon", rot = { 0, 45, 0 } })
	end)
	for i = 0, 2 do
		k.box("Spine", 0, 19.2 - i * 0.3, -1 - i * 1.0, 0.5, 0.9, 0.6, GOLD, METAL)
	end
	-- the tail comes down the right side
	local tail = { { 4.4, 17.0, -2.6, 3.4, 1.2, 1.2 }, { 6.8, 15.6, -2.6, 1.3, 3.4, 1.2 }, { 7.0, 11.6, -2.5, 1.1, 5, 1.1 }, { 6.9, 7.4, -2.3, 0.9, 4, 0.9 } }
	for i, a in tail do
		k.box("Tail", a[1], a[2], a[3], a[4], a[5], a[6], if i % 2 == 0 then SCALE else RED)
	end
	k.box("TailTip", 7.2, 5.0, -2.2, 1.5, 1.5, 0.5, GOLD, { material = "Metal", rot = { 0, 0, 45 }, anim = Kit.sway(7, 7, 12, 1.7) })
end
