-- Where every prop stands (see Models/Props). Pure data, so the game, the tests and the
-- previews agree. Hall places are world studs; room places are room-local (door on +Z).
-- yaw is degrees about Y; a prop's front faces +Z at yaw 0.
--
-- Rules the tests hold this to (tests/decor.luau): the belt, the doorways, the spawn and the
-- walking lines stay clear, and nothing overlaps a shop, stall or the statue.
--
-- While Shared.Winter is on, the hall is dressed by DecorLayoutWinter instead. Ask `center()` and
-- `hallItems()` for what stands there now, never MapLayout.hallItems for a stall or the centrepiece.
local Layout = require(script.Parent.MapLayout)
local Gates = require(script.Parent.Models.Props.Gates)
local Rooms = require(script.Parent.Rooms)
local Winter = require(script.Parent.Winter)
local WinterLayout = require(script.Parent.DecorLayoutWinter)

local DecorLayout = {}

export type Place = { id: string, x: number, y: number, z: number, yaw: number }

-- the hall's centrepiece, and the toy its mallet is coming down on
DecorLayout.Tree = WinterLayout.Tree -- winter's own
DecorLayout.Center = { x = 44, z = 0, yaw = 90, toy = "cupcake_pug", toyYaw = 90 }

function DecorLayout.center(): { x: number, z: number, yaw: number, toy: string, toyYaw: number }
	return if Winter.enabled then WinterLayout.Center else DecorLayout.Center
end

-- MapLayout.hallItems as the season has them: winter puts the two stalls away and moves the centrepiece
function DecorLayout.hallItems(): { any }
	if not Winter.enabled then
		return Layout.hallItems
	end
	local out = {}
	for _, spec: any in Layout.hallItems do
		if spec.kind == "centerpiece" then
			local moved = table.clone(spec)
			moved.x, moved.z = WinterLayout.Center.x, WinterLayout.Center.z
			table.insert(out, moved)
		elseif spec.kind ~= "display" then
			table.insert(out, spec)
		end
	end
	return out
end

-- where the hall's trusses cross (Ceiling.hall); hanging things hang from these
local TRUSSES = { -198, -154, -110, -66, -22, 22, 66, 110, 154, 198 }
local TRUSS_Y = 22

local function placer(list: { Place })
	return function(id: string, x: number, z: number, yaw: number?, y: number?)
		-- floor pieces sit clear of the floor's own layers, which reach y 0.07
		if string.match(id, "^rug") or string.match(id, "^mosaic") or string.match(id, "^arrows") then
			y = (y or 0) + 0.04
		end
		table.insert(list, { id = id, x = x, y = y or 0, z = z, yaw = yaw or 0 })
	end
end

local function center(put)
	local c = DecorLayout.Center
	put("rug_plaza", c.x, c.z)
	put("centerpiece_smash", c.x, c.z, c.yaw)
	put("bench_arcade_aqua", c.x, c.z + 17.5, 180)
	put("bench_arcade_aqua", c.x, c.z - 17.8, 0)
	put("bench_cushion_sea", c.x + 17, c.z, 270)
	put("tree_blossom", c.x - 16, c.z + 17.5, 8)
	put("tree_green", c.x + 16, c.z + 17.5, 52)
	put("tree_green", c.x - 16, c.z - 18, 31)
	put("tree_blossom", c.x + 16, c.z - 18, 74)
end

-- the floor between the two runs of the belt
local function middle(put)
	-- around the spawn (the pad itself is server/SpawnPad): its step, and a gate each way
	put("spawn_step", 0, 0)
	for _, gate in { { -27, "gate_shops", 90 }, { 27, "gate_smash", -90 } } do
		local x, sign, yaw = gate[1] :: number, gate[2] :: string, gate[3] :: number
		put(sign, x, 0, yaw, Gates.SIGN_Y)
		put("gate_post", x, Gates.POSTS)
		put("gate_post", x, -Gates.POSTS)
	end
	put("plant_palm", -29, 19.5, 20)
	put("plant_palm", -29, -19.5, 140)
	put("plant_topiary", 17, 22.5, 0)
	put("plant_leafy", 16, -22.5, 70)
	-- between the two shops
	put("rug_long", -41, 0)
	put("bench_cushion_berry", -37, 22.5, 180)
	put("bench_cushion_sea", -37, -22.5, 0)
	put("plant_leafy", -50, 22.5, 15)
	put("plant_cactus", -50, -22.5, -20)

	-- west lounge: the benches themselves are hallItems in MapLayout.json
	put("rug_round_pink", -167, 0)
	put("plant_palm", -172, 20, 40)
	put("plant_palm", -172, -20, 200)
	put("plant_cactus", -173, 0, 90)
	put("floor_lamp", -158, 14)
	put("floor_lamp", -158, -14)
	put("tree_green", -145, 15, 12)
	put("tree_blossom", -143, -15, 63)
	put("mosaic_star", -137, 2, 45)
	put("planter_flowers", -120, -21, 8)
	put("planter_flowers", -120, 21, -6)
	put("rug_round_aqua", -112, 0)
	put("tree_blossom", -112, 0, 24)
	put("bench_cushion_sea", -112, 11, 180)
	put("bench_cushion_berry", -112, -11, 0)
	put("plant_topiary", -95, 6) -- against the shop's end, leaving the walk past it open
	put("plant_blades", -95, -7, 90)
	put("die_red", -96, 19, 28)
	put("die_blue", -103, -19, -17)
	put("tokens", -95.5, 15)

	-- round the fizz bar and the toy showcase
	put("plant_palm", 72, 20, 80)
	put("plant_palm", 72, -20, 300)
	put("planter_flowers", 88, 21, 0)
	put("planter_flowers", 88, -21, 180)
	put("rope", 73, 7, 90)
	put("rope", 73, -7, 90)
	put("plant_leafy", 101, 16, 45)
	put("plant_topiary", 101, -15, 0)

	-- the garden
	put("rug_round_aqua", 118, 0)
	put("tree_green", 118, 0, 38)
	put("bench_cushion_sea", 118, 11, 180)
	put("bench_cushion_berry", 118, -11, 0)
	put("die_red", 108, 20, 12)
	put("die_blue", 113, 15.5, 55)
	put("tokens", 122, -18, 40)
	put("plant_cactus", 123, 19, -30)
	put("plant_blades", 108, -20, 20)
	put("mosaic_coin", 135, 0)

	-- the arcade green before the statue
	put("rug_long", 154, 0)
	put("tree_blossom", 144, 16, 18)
	put("tree_green", 144, -16, 77)
	put("bench_arcade_gold", 158, 12, 180)
	put("bench_arcade_gold", 158, -12, 0)
	put("floor_lamp", 150, 7)
	put("floor_lamp", 150, -7)
	put("planter_flowers", 170, -21, 0)
	put("plant_palm", 172, 20, 110)
	put("mosaic_blob", 171, -11, -15)

	-- the two ends, past the belt's turns
	for _, s in { -1, 1 } do
		put("plant_palm", -204, s * 22, s * 40)
		put("plant_topiary", -195, s * 9)
		put("plant_palm", 204, s * 22, s * 70)
		put("plant_topiary", 196, s * 10.5)
		put("plant_leafy", 207, s * 9, s * 30)
	end
	put("rug_round_pink", -198, 0)
end

-- the two walkways outside the belt, and their walls (inner faces at |z| = 51). Their floor
-- already has inlays (Surfaces), and a rug or mosaic over one leaves loose-looking points.
local function walkways(put)
	-- pictures sit between the pilasters and clear of the Arcade doors
	local bays = { -186, -165.5, -98.5, -78, -54, -33.5, 33.5, 54, 78, 98.5, 165.5, 186 }
	local art = {
		{ "art_hammer", "art_star", "art_blob", "neon_smash", "wall_prizes", "art_rocket",
			"art_heart", "neon_play", "wall_clock", "art_coin", "art_burst", "art_bolt" },
		{ "art_coin", "art_burst", "art_heart", "wall_prizes", "neon_win", "art_hammer",
			"art_blob", "wall_clock", "neon_lucky", "art_rocket", "art_star", "art_bolt" },
	}
	local under = { "planter_flowers", "bench_arcade_pink", "bench_cushion_sea", "bench_arcade_aqua", "planter_flowers", "bench_arcade_gold" }
	local heights = { wall_prizes = 4.4, wall_clock = 5.5 }
	for side, s in { -1, 1 } do
		local face = if s > 0 then 180 else 0
		for i, x in bays do
			local id = art[side][i]
			put(id, x, s * 51, face, heights[id] or (if string.match(id, "^neon") then 5.8 else 4.3))
			local seat = under[(i + side * 2) % #under + 1]
			put(seat, x, s * 48.6, face)
		end
		-- plants between the seats, in turn
		local greens = { "plant_palm", "plant_leafy", "plant_topiary", "plant_blades", "plant_cactus" }
		for i, x in { -175.75, -158, -106.8, -88, -66, -44, -25, 25, 44, 66, 88, 106.8, 158, 175.75 } do
			put(greens[(i + side * 2) % #greens + 1], x, s * 45.8, (i * 67) % 360)
		end
		put("bin", -60, s * 36.5, face)
		put("bin", 60, s * 36.5, face)
		put("floor_lamp", -104, s * 36.5)
		put("floor_lamp", 104, s * 36.5)
		put("tree_green", -170, s * 39)
		put("tree_blossom", 170, s * 39)
		-- past the belt's turns, against the walls
		for _, sx in { -1, 1 } do
			put("plant_leafy", sx * 206, s * 48, sx * 33)
			put("die_red", sx * 199, s * 47, sx * 21)
		end
	end
end

-- the entrance wall to the west and the leaderboard wall to the east
local function ends(put)
	-- one to a bay, in the middle between the pilasters (27 and 45 from the middle)
	for i, z in { -36, 36 } do
		put(({ "art_star", "art_hammer" })[i], -212, z, 90, 4.3)
		put(({ "art_burst", "art_coin" })[i], 212, z, 270, 4.3)
	end
end

local function overhead(put)
	local banners = { "banner_hammer", "banner_star", "banner_heart", "banner_blob" }
	for i, x in TRUSSES do
		-- pennants from wall to wall, under each truss
		local flags = if i % 2 == 0 then "bunting_cool" else "bunting_candy"
		for _, s in { -1, 1 } do
			-- the shops' own roofs and signs are under the truss at -66
			if x ~= -66 then
				put(flags, x, s * 21, 0, TRUSS_Y - 2.15)
			end
			put(banners[(i + (s + 1) // 2) % #banners + 1], x, s * 46, 90, TRUSS_Y - 8.8)
			put("plant_hanging", x, s * 34, (i * 41) % 90, TRUSS_Y - 8)
		end
	end
	for _, at in { { -154, 12 }, { -110, -12 }, { 66, 0 }, { 110, 12 }, { 154, -12 } } do
		put("mobile_cubes", at[1], at[2], 0, TRUSS_Y - 8)
	end
	-- the two at the ends hang beside the entrance sign and the leaderboard, never in front of them
	for _, at in { { -198, -25 }, { -154, -14 }, { -110, 14 }, { -22, -14 }, { -22, 14 }, { 110, -13 }, { 154, 13 }, { 198, 25 } } do
		put("mobile_star", at[1], at[2], 0, TRUSS_Y - 6)
	end
end

function DecorLayout.hall(): { Place }
	local list: { Place } = {}
	local put = placer(list)
	if Winter.enabled then
		WinterLayout.fill(put)
		return list
	end
	center(put)
	middle(put)
	walkways(put)
	ends(put)
	overhead(put)
	return list
end

-- One player room's dressing at an expansion level. Everything keeps to the walls and corners:
-- the side walls stay open to walk along, and the pad, belt and stations keep their room.
-- The strip along the back wall (x -34 to 38, 11 deep) stays empty: it belongs to the workers. The
-- Toy Cannon fills the back left corner until the room grows behind it.
function DecorLayout.room(level: number): { Place }
	local list: { Place } = {}
	local put = placer(list)
	local edge, back = Rooms.bounds(level)
	local front = Layout.roomSize / 2

	local corner = level > 0 -- room for anything behind the Toy Cannon
	if corner then
		put("plant_palm", -edge + 10, back + 6, 25)
		put("die_blue", -edge + 6, back + 12, 24)
		put("art_hammer", -38.5, back, 0, 4.3)
		put("mobile_star", -edge + 10, back + 10, 0, Layout.wall.height - 6)
	end
	-- the right wall, between the charm cabinet and the trophies
	put("plant_cactus", edge - 3.4, back + 21.2, 270)

	put("art_burst", 36, back, 0, 4.3)

	put("mosaic_star", -edge + 11, back + 9)
	put("mosaic_hammer", edge - 14, back + 16)

	for _, x in { -1, 1 } do
		put("mobile_star", x * (edge - 10), front - 10, 0, Layout.wall.height - 6)
	end
	put("mobile_star", edge - 10, back + 10, 0, Layout.wall.height - 6)
	return list
end

return DecorLayout
