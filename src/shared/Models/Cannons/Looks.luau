-- What makes each rarity's Toy Cannon its own. The names on the marquee are new; the picture and the
-- colors are the ones Toy Drop wears at that rarity, so the machines of one rarity look like a set.
-- Room for ornaments: on the cap of the marquee (y 17.4) from 2.4 out, on top of the side walls, and on the
-- posts at the front corners.
local Kit = require(script.Parent.Parent.Claws.Kit)
local DropLooks = require(script.Parent.Parent.Drops.Looks)

local NEON, METAL = { material = "Neon" }, { material = "Metal" }
local CAP, SIDE = 17.4, 6.5

local Looks: { [string]: any } = {}

local function look(rarity: string, name: string, extra: (any, number, any) -> ())
	Looks[rarity] = Kit.with(DropLooks[rarity], { name = name, extra = extra })
end

-- a dragon's fort: battlements, horns, fire bowls
look("Legendary", "DRAGON CANNON", function(k: any, s: number, booth: any)
	local z = booth.Back + 1
	k.sides(function(side)
		for i, at in { { 11.2, -6.3 }, { 11.2, -4.9 }, { 11.2, -3.5 }, { 8.6, -2.1 }, { 8.6, -0.7 }, { 8.6, 0.7 } } do
			k.box("Battlement", side * SIDE, at[1] + 0.44, at[2], 0.74, 0.64, 0.8, if i % 2 == 0 then Kit.Gold else k.theme.trim, if i % 2 == 0 then METAL else { material = "Brick" })
		end
		for i = 0, 1 + s do
			k.box("Horn", side * (2.6 + i * 0.7), CAP + 0.34 + i * i * 0.13, z, 0.84, 0.84 - i * 0.12, 0.84 - i * 0.12, if i % 2 == 0 then { 255, 240, 210 } else { 238, 206, 150 }, { rot = { 0, 0, side * (12 + i * 13) } })
		end
		if s >= 2 then
			k.cyl("Bowl", "y", side * 6, CAP + 0.25, z, 0.5, 1.2, Kit.Gold, METAL)
			k.box("Fire", side * 6, CAP + 0.85, z, 0.55, 0.8, 0.55, { 255, 150, 40 }, { material = "Neon", collide = false, rot = { 0, 45, 0 }, anim = Kit.blink(0, 3) })
			for i = 0, 3 do
				k.box("Scale", side * 6.86, 4.2, -5.4 + i * 1.9, 0.16, 0.8, 0.8, if i % 2 == 0 then Kit.Gold else { 232, 120, 30 }, { material = "Metal", rot = { 45, 0, 0 } })
			end
		end
		if s >= 3 then
			k.box("Fire", side * 6, CAP + 1.4, z, 0.3, 0.6, 0.3, { 255, 226, 110 }, { material = "Neon", collide = false, anim = Kit.blink(0.5, 3) })
			-- a claw round each front lamp
			for i = -1, 1 do
				k.box("Talon", side * SIDE + i * 0.32, 6.0, 7.12, 0.2, 0.9, 0.2, { 255, 240, 210 }, { rot = { 18, 0, i * 10 } })
			end
		end
	end)
end)

-- a candy castle: striped poles, puffs of cloud, hearts
look("Mythic", "DREAM CANNON", function(k: any, s: number, booth: any)
	local z = booth.Back + 1
	local HEART = { ".#.#.", "#####", "#####", ".###.", "..#.." }
	k.sides(function(side)
		for i, at in { { 11.2, -6.2, 1.1 }, { 11.2, -5, 0.8 }, { 11.2, -3.6, 1 }, { 8.6, -1.9, 0.9 }, { 8.6, -0.6, 1.1 }, { 8.6, 0.7, 0.8 } } do
			k.ball("Puff", side * SIDE, at[1] + 0.3, at[2], at[3], if i % 2 == 0 then Kit.White else { 255, 214, 240 })
		end
		for i = 0, 4 do
			k.box("Candy", side * SIDE, 3.3 + i * 0.52, 7.18, 0.94, 0.24, 0.12, if i % 2 == 0 then Kit.White else { 255, 120, 200 }, { rot = { 0, 0, side * 20 } })
		end
		for i, puff in { { 3.0, 1.1 }, { 4.0, 1.5 }, { 5.0, 1.3 }, { 5.9, 0.9 } } do
			if i <= s + 1 then
				k.ball("Cloud", side * puff[1], CAP + puff[2] * 0.3, z, puff[2], { 255, 236, 250 })
			end
		end
		if s >= 2 then
			k.pixels("Heart", side * 4.6, CAP + 1.5, z, 0.2, 0.3, HEART, { ["#"] = { { 255, 90, 160 }, NEON } }, { anim = Kit.bob(0.2, 2, side) })
		end
		if s >= 3 then
			k.ball("DreamStar", side * 6.5, 12.9, -4.4, 0.55, { 255, 240, 150 }, { material = "Neon", collide = false, anim = Kit.bob(0.35, 1.4, side) })
			k.ball("DreamStar", side * 6.5, 10.2, -1, 0.45, { 170, 240, 255 }, { material = "Neon", collide = false, anim = Kit.bob(0.35, 1.8, side + 1) })
		end
	end)
end)

-- a temple in the clouds: gold bands, wings of light, floating stars
look("Divine", "SKY CANNON", function(k: any, s: number, booth: any)
	local z = booth.Back + 1
	k.sides(function(side)
		for i, at in { { 11.2, -4.9, 3.6 }, { 8.6, -0.7, 3.6 }, { 5.6, 4, 4 } } do
			k.box("Band", side * SIDE, at[1] - 0.45, at[2], 0.74, 0.3, at[3], Kit.Gold, METAL)
			if i < 3 then
				k.ball("Finial", side * SIDE, at[1] + 0.5, at[2] + at[3] / 2 - 0.1, 0.7, Kit.Gold, METAL)
			end
		end
		for i = 0, 2 + s do
			k.box("Feather", side * (2.7 + i * 0.6), CAP + 0.8 + i * 0.19, z - i * 0.02, 0.48, 1.3 + i * 0.26, 0.34, if i % 2 == 0 then Kit.White else { 190, 232, 255 }, { rot = { 0, 0, -side * (8 + i * 7) } })
		end
		if s >= 2 then
			for i = 0, 2 do
				k.ball("Cloud", side * (5.5 + i * 0.55), 0.7 + (i % 2) * 0.2, 7.1, 0.95 - i * 0.12, Kit.White)
			end
		end
		if s >= 3 then
			for i = 0, 2 do
				k.box("SkyStar", side * 6.5, 12.9 - i * 2.7, -4.6 + i * 3.6, 0.38, 0.38, 0.38, { 255, 246, 190 }, { material = "Neon", collide = false, rot = { 45, 0, 45 }, anim = Kit.bob(0.3, 1.3, i * 2 + side) })
			end
		end
	end)
end)

return Looks
