-- Where every winter prop stands in the hall while Shared.Winter is on; DecorLayout.hall hands this
-- out in place of its own list. The same rules hold (tests/decor, tests/winter_decor).
--
-- What each kind is for: lit pines mark the plaza's corners, lantern posts the ways between them,
-- candy canes the crossing to each Arcade, benches face something worth looking at, and holly and
-- ferns fill the foot of the walls and the corners of the shops.
local Gates = require(script.Parent.Models.Props.Gates)
local Layout = require(script.Parent.MapLayout)

local DecorLayoutWinter = {}

type Put = (id: string, x: number, z: number, yaw: number?, y: number?) -> ()

DecorLayoutWinter.Tree = { x = 46, z = 0 }
-- The Big Smash behind it, and the toy under its mallet
DecorLayoutWinter.Center = { x = 92, z = 0, yaw = 90, toy = "cupcake_pug", toyYaw = 90 }
DecorLayoutWinter.Pond = { x = 132, z = 0 }

local function plaza(put: Put)
	-- the pad's step, and a gate each way: the shops and the tree
	put("winter_spawn_step", 0, 0)
	for _, gate in { { -27, "winter_gate_shops", 90 }, { 27, "winter_gate_tree", -90 } } do
		local x, sign, yaw = gate[1] :: number, gate[2] :: string, gate[3] :: number
		put(sign, x, 0, yaw, Gates.SIGN_Y)
		put("winter_gate_post", x, Gates.POSTS)
		put("winter_gate_post", x, -Gates.POSTS)
	end
	for _, s in { -1, 1 } do
		-- past the shops (the path to their fronts runs between the gate and here)
		put("winter_fern_pot_blue", -95.6, s * 22.4, s * 40)
	end
	-- the Great Tree, benches facing it from both sides
	local tree = DecorLayoutWinter.Tree
	put("winter_great_tree", tree.x, tree.z, -90)
	for _, s in { -1, 1 } do
		put("winter_bench_blue", tree.x, s * 19, if s > 0 then 180 else 0)
		put("winter_fern_pot", tree.x - 7.4, s * 19.4, s * 30)
		put("winter_fern_pot", tree.x + 7.4, s * 19.4, s * 75)
		put("winter_lamp_lit", tree.x + 15.5, s * 11.5)
	end
end

local function smash(put: Put)
	local c = DecorLayoutWinter.Center
	put("centerpiece_smash_winter", c.x, c.z, c.yaw)
	put("winter_bench_red", c.x, 19.4, 180)
	put("winter_holly", c.x, -21.4)
	for _, s in { -1, 1 } do
		put("winter_pine_planter", 74.5, s * 20.4, s * 35)
	end
end

local function pond(put: Put)
	local p = DecorLayoutWinter.Pond
	put("winter_pond", p.x, p.z)
	-- a family of snowmen at one end, watching the ice
	put("winter_snowman", 114, 7.6, 112)
	put("winter_snowman_small", 116.4, 12.2, 128)
	put("winter_snowman_bucket", 150.4, -8.4, -68)
	put("winter_skates", 120.6, -11.8, 30)
	put("winter_bench_blue", 118.6, -16.6, 24)
	put("winter_bench_red", 145.6, 16.6, 204)
	put("winter_lamp_lit", 112.6, -10.6)
	put("winter_lamp_lit", 151.8, 9.8)
end

local function east(put: Put)
	put("winter_sled", 160, -9, 24)
	put("winter_flake_post", 163, 2)
	for _, s in { -1, 1 } do
		put("winter_pine_planter", 158, s * 20.2, s * 12)
		put("winter_holly", 169.6, s * 22.8, if s > 0 then 180 else 0)
		put("winter_sapling", 196, s * 10.5, s * 30)
		put("winter_pine_tall", 204, s * 21, s * 20)
	end
end

local function west(put: Put)
	-- a wreath on each leaf of the main doors, against the glass (server/World.entryDoors)
	for _, s in { -1, 1 } do
		put("winter_wreath_red", 0.52 - Layout.hall.maxX, s * 7, 90, 3.5)
	end
	for _, s in { -1, 1 } do
		put("winter_pine_tall", -204, s * 21, s * 20)
		put("winter_sapling", -195, s * 9, s * 30)
		put("winter_pine_planter", -172, s * 20, s * 40)
		put("winter_lamp", -158, s * 11.4)
		put("winter_bench_blue", -112, s * 9.4, if s > 0 then 180 else 0)
		put("winter_holly", -113, s * 23, if s > 0 then 180 else 0)
		put("winter_lamp", -99, s * 9.6)
	end
	-- the cocoa cart and a bench to drink it on
	put("winter_cocoa_cart", -147, -17)
	put("winter_bench_red", -147, 16.6, 180)
	put("winter_snowman_small", -156, -19.4, 40)
	put("winter_fern_pot", -139.4, 9, 40)
	put("winter_presents", -139, -6.4, -20)
	-- a lit pine in the middle of the way, presents at its foot
	put("winter_pine_planter", -112, 0, 24)
	put("winter_presents", -106.6, 3.4, 30)
	put("winter_sled", -122.6, -13.4, -28)
end

local function walkways(put: Put)
	local bays = { -186, -165.5, -98.5, -78, -54, -33.5, 33.5, 54, 78, 98.5, 165.5, 186 }
	-- what stays from the rest of the year is lit or tells the time; a bay left empty here holds one of
	-- the snowflake lanterns of server/WinterShell
	local walls = {
		{ "winter_wreath_red", "", "winter_wreath_gold", "neon_smash", "", "winter_wreath_red", "", "neon_play", "wall_clock", "winter_wreath_gold", "", "winter_wreath_red" },
		{ "winter_wreath_gold", "", "winter_wreath_red", "", "neon_win", "winter_wreath_gold", "", "wall_clock", "neon_lucky", "winter_wreath_red", "", "winter_wreath_gold" },
	}
	local under = { "winter_holly", "winter_bench_red", "winter_holly", "winter_bench_blue" }
	local heights = { wall_clock = 5.5, neon_smash = 5.8, neon_play = 5.8, neon_win = 5.8, neon_lucky = 5.8 }
	for side, s in { -1, 1 } do
		local face = if s > 0 then 180 else 0
		for i, x in bays do
			local id = walls[side][i]
			if id ~= "" then
				put(id, x, s * 51, face, heights[id] or 5.6)
			end
			put(under[(i + side) % #under + 1], x, s * 48.4, face)
		end
		local greens = { "winter_sapling", "winter_fern_pot", "winter_holly_pot", "winter_sapling", "winter_fern" }
		for i, x in { -175.75, -158, -106.8, -88, -66, -44, 44, 66, 88, 106.8, 158, 175.75 } do
			put(greens[(i + side * 2) % #greens + 1], x, s * 46.4, (i * 67) % 360)
		end
		for _, x in { -104, -60, 60, 104 } do
			put("winter_lamp", x, s * 37)
		end
		-- a pair of canes where each Arcade's path leaves the belt
		for _, x in { -132, 0, 132 } do
			put("winter_cane", x - 11, s * 37.4, face)
			put("winter_cane", x + 11, s * 37.4, face + 180)
		end
		-- the corners past the belt's turns
		for _, sx in { -1, 1 } do
			put("winter_pine_planter", sx * 203, s * 44, sx * 33)
			put("winter_presents", sx * 196.4, s * 47, sx * 21)
		end
	end
end

function DecorLayoutWinter.fill(put: Put)
	plaza(put)
	smash(put)
	pond(put)
	east(put)
	west(put)
	walkways(put)
end

return DecorLayoutWinter
